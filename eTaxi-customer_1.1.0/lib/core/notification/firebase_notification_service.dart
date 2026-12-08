import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:rxdart/rxdart.dart';
import 'package:e_taxi/features/wallet/controller/wallet_controller.dart';
import 'package:e_taxi/firebase_options.dart';
import 'package:e_taxi/core/api/api_params.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/core/routes/routes.dart';

// Tracks recently-shown notification dedup keys so the same push isn't shown
// twice (e.g. FCM can deliver both a data message and, on some platforms, an
// auto-displayed notification for the same event). Entries expire after 15s,
// which is comfortably longer than any duplicate-delivery window we've seen.
final Set<String> _recentNotificationKeys = {};

// The `ApiParams.notificationType` value identifying a chat message push.
// Not on ApiParams itself since that class holds field/key names, not the
// values compared against them (see its doc comment).
const String _kChatNotificationType = 'chat';

// Shared channel/notification-details constants. Previously each show()
// call site (background handler + 3 instance methods) redefined these
// identically; keeping one definition means Android channel id/importance
// can't drift out of sync between call sites.
const String _kNotificationChannelId = 'high_importance_channel';
const String _kNotificationChannelName = 'High Importance Notifications';
const String _kNotificationChannelDescription =
    'This channel is used for important notifications.';

const AndroidNotificationChannel _kHighImportanceChannel =
    AndroidNotificationChannel(
      _kNotificationChannelId,
      _kNotificationChannelName,
      description: _kNotificationChannelDescription,
      importance: Importance.high,
    );

const NotificationDetails _kNotificationDetails = NotificationDetails(
  android: AndroidNotificationDetails(
    _kNotificationChannelId,
    _kNotificationChannelName,
    channelDescription: _kNotificationChannelDescription,
    importance: Importance.max,
    priority: Priority.high,
    ticker: 'ticker',
    icon: 'notification',
  ),
  iOS: DarwinNotificationDetails(),
);

const InitializationSettings _kLocalNotificationInitSettings =
    InitializationSettings(
      android: AndroidInitializationSettings('notification'),
      iOS: DarwinInitializationSettings(),
    );

String _localizedNotificationTitle({required bool isChat}) {
  final key = isChat ? AppString.newMessage : AppString.notification;
  try {
    final translated = key.tr;
    if (translated.isEmpty || translated == key) {
      return isChat ? 'New Message' : 'Notification';
    }
    return translated;
  } catch (_) {
    return isChat ? 'New Message' : 'Notification';
  }
}

bool _isChatPayload(Map<String, dynamic> data) =>
    data.containsKey(ApiParams.chatId) ||
    data[ApiParams.notificationType]?.toString() == _kChatNotificationType;

/// Title and body to show for [message], or null when both are empty.
/// Chat pushes always show a generic "New Message" title rather than the
/// sender-supplied one, so message content never leaks onto a lock screen.
({String title, String body})? _notificationText(RemoteMessage message) {
  final data = message.data;
  final notification = message.notification;
  final title = _isChatPayload(data)
      ? _localizedNotificationTitle(isChat: true)
      : (notification?.title ??
            data[ApiParams.title]?.toString() ??
            _localizedNotificationTitle(isChat: false));
  final body =
      notification?.body ??
      data[ApiParams.body]?.toString() ??
      data[ApiParams.message]?.toString() ??
      '';
  if (title.isEmpty && body.isEmpty) return null;
  return (title: title, body: body);
}

// Falls back to a composite key when messageId is unavailable (e.g. a
// locally-constructed payload from showGeneralNotification/showChatNotification
// that never came through FCM).
String _notificationDedupKey({
  String? messageId,
  Map<String, dynamic>? data,
  String? title,
  String? body,
}) {
  if (messageId != null && messageId.isNotEmpty) return messageId;

  final bookingId = data?[ApiParams.bookingId]?.toString() ?? '';
  final type =
      data?[ApiParams.notificationType]?.toString() ??
      data?[ApiParams.notificationTypeFallback]?.toString() ??
      '';
  final status = data?[ApiParams.status]?.toString() ?? '';
  return '$bookingId|$type|$status|$title|$body';
}

bool _registerNotificationDisplay(String key) {
  if (key.isEmpty) return true;
  if (_recentNotificationKeys.contains(key)) return false;

  _recentNotificationKeys.add(key);
  Future.delayed(const Duration(seconds: 15), () {
    _recentNotificationKeys.remove(key);
  });
  return true;
}

// Runs in a separate background isolate (hence top-level, and the
// vm:entry-point pragma so the release-mode tree-shaker keeps it reachable).
// Firebase isn't auto-initialized in that isolate, so it's done manually here.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  // A non-null `notification` payload is already auto-displayed by the OS
  // when the app is backgrounded/terminated, so showing it again here would
  // duplicate it. Only data-only messages need to be shown manually.
  if (message.notification != null) return;

  final text = _notificationText(message);
  if (text == null) return;
  final (:title, :body) = text;

  final dedupKey = _notificationDedupKey(
    messageId: message.messageId,
    data: message.data,
    title: title,
    body: body,
  );
  if (!_registerNotificationDisplay(dedupKey)) return;

  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(settings: _kLocalNotificationInitSettings);

  if (Platform.isAndroid) {
    await plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_kHighImportanceChannel);
  }

  await plugin.show(
    id: dedupKey.hashCode,
    title: title,
    body: body,
    notificationDetails: _kNotificationDetails,
    payload: jsonEncode(message.data),
  );
}

class FireBaseNotification {
  static final FireBaseNotification _fireBaseNotification =
      FireBaseNotification._();

  factory FireBaseNotification() {
    return _fireBaseNotification;
  }

  FireBaseNotification._();

  late FirebaseMessaging firebaseMessaging;
  final AndroidNotificationChannel channel = _kHighImportanceChannel;
  static BehaviorSubject<Map<String, dynamic>> selectNotificationSubject =
      BehaviorSubject<Map<String, dynamic>>();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  String fcmToken = "";
  static bool _permissionRequested = false;

  /// [fcmToken], fetched first when it's still empty. Empty when Firebase
  /// can't provide one.
  Future<String> ensureToken() async {
    if (fcmToken.isEmpty) {
      try {
        fcmToken = (await FirebaseMessaging.instance.getToken()) ?? "";
      } catch (e) {
        LogUtils.printAction("Firebase token not get::$e");
      }
    }
    return fcmToken;
  }

  /// Set true on login/register so home can ask AFTER location permission.
  static bool askAfterLogin = false;

  // Used on notification tap to decide navigation target: a generic
  // admin/broadcast push routes to the notifications list screen, while
  // anything tied to a booking/chat/wallet event routes to that feature
  // directly instead (handled by the tap listener's own type checks).
  static bool isAdminGeneralNotification(Map<String, dynamic> data) {
    final chatId = data[ApiParams.chatId]?.toString().trim() ?? '';
    if (chatId.isNotEmpty ||
        data[ApiParams.notificationType]?.toString() ==
            _kChatNotificationType) {
      return false;
    }
    if (WalletController.isWalletRefreshNotification(data)) {
      return false;
    }

    final bookingId = data[ApiParams.bookingId]?.toString().trim() ?? '';
    if (bookingId.isNotEmpty) return false;

    final type =
        (data[ApiParams.notificationType] ??
                data[ApiParams.notificationTypeFallback] ??
                '')
            .toString()
            .trim()
            .toLowerCase();

    const blocked = [
      'chat',
      'booking',
      'ride',
      'driver',
      'trip',
      'payment',
      'cancel',
      'accept',
      'arrived',
      'started',
      'completed',
      'expired',
      'wallet',
      'refund',
    ];
    if (blocked.any((key) => type.contains(key))) return false;

    const allowed = [
      'notification',
      'admin',
      'general',
      'announcement',
      'promo',
      'promotional',
      'broadcast',
    ];
    if (allowed.any((key) => type.contains(key))) return true;

    return type.isEmpty;
  }

  // Replaces the stream with a fresh one (rather than closing it) since
  // `FireBaseNotification()` is a singleton whose subject must stay usable
  // after the listening screen is gone. `BehaviorSubject` replays its last
  // value to new listeners, so swapping it out on dispose (e.g. dashboard
  // screen teardown) stops a stale cached event from firing again the next
  // time the screen subscribes.
  void removeListner() {
    selectNotificationSubject = BehaviorSubject<Map<String, dynamic>>();
  }

  Future<void> firebaseCloudMessagingLSetup() async {
    firebaseMessaging = FirebaseMessaging.instance;
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);

    // iOS suppresses notification banners in the foreground by default;
    // opting in here means APNs auto-displays `notification`-payload
    // messages itself, so `onMessage` below skips those on iOS to avoid
    // showing them a second time via a local notification.
    if (Platform.isIOS) {
      await firebaseMessaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    }

    try {
      await firebaseMessaging.getToken().then((token) async {
        if (token != null) {
          fcmToken = token;
        }
        log('FCM TOKEN to be Registered: $token');
        LogUtils.printAction('FCM TOKEN to be Registered: $token');
      });
    } catch (e) {
      LogUtils.printAction("ERROR ON TOKEN NOTIFICATION FILE $e");
    }
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // App was launched by tapping a notification while fully terminated
    // (as opposed to backgrounded, which fires onMessageOpenedApp instead).
    var initialMessage = await firebaseMessaging.getInitialMessage();
    if (initialMessage != null) {
      log(">>>>>IT S init>>>>>>>>>>>>notification> ");
      selectNotification(jsonEncode(initialMessage.data));
    }

    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      final isChatNotification = message.data.containsKey(ApiParams.chatId);
      final isOnChatScreen =
          Get.currentRoute.startsWith(Routes.chatScreen) ||
          Get.currentRoute.startsWith(Routes.chatSupportScreen);

      // Don't pop a notification for a chat the user is already viewing.
      if (isChatNotification && isOnChatScreen) {
        return;
      }

      // See the setForegroundNotificationPresentationOptions comment above:
      // APNs already displays this one on its own.
      if (Platform.isIOS && message.notification != null) {
        return;
      }

      await _showLocalNotification(message);
      if (WalletController.isWalletRefreshNotification(message.data)) {
        WalletController.refreshIfRegistered();
      }
      log(
        "onMessage notification---->> onMessage data::${message.data}  notification::${message.notification?.title}",
      );
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      log(">>>>>IT S background >>>>>>>>>>>>notification> ");

      selectNotification(jsonEncode(message.data));
    });
  }

  Future<void> setUpLocalNotification() async {
    await flutterLocalNotificationsPlugin.initialize(
      settings: _kLocalNotificationInitSettings,
      onDidReceiveNotificationResponse: (payload) {
        LogUtils.printAction("Notification tap");

        var data = jsonDecode(payload.payload ?? "");
        if (data != null) {
          selectNotificationSubject.add(data);
        }
      },
    );
    LogUtils.printAction("flutterLocalNotificationsPlugin Complete");
  }

  Future selectNotification(String? payload) async {
    LogUtils.printAction("NOTIFICATION TAP????????>>>>>>>>>>>>");
    if (payload != null && payload.isNotEmpty) {
      LogUtils.printAction('selectNotificationSubject: $payload');
      Map<String, dynamic> data = jsonDecode(payload);
      selectNotificationSubject.add(data);
    }
  }

  // Guarded by a static flag rather than a plugin/OS check because the
  // permission prompt should surface at most once per app run (callers may
  // invoke this from multiple entry points, e.g. after login and again from
  // the home screen).
  Future<void> notificationPermission() async {
    if (_permissionRequested) return;
    _permissionRequested = true;

    try {
      if (Platform.isIOS) {
        await flutterLocalNotificationsPlugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true);
        await iOSPermission();
      } else if (Platform.isAndroid) {
        await flutterLocalNotificationsPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
      }

      final token = await firebaseMessaging.getToken();
      if (token != null) {
        fcmToken = token;
      }
    } catch (e) {
      LogUtils.printAction("ERROR refreshing FCM token after permission: $e");
    }
  }

  Future<void> iOSPermission() async {
    await firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  Future<void> showGeneralNotification({
    required String title,
    required String body,
    required Map<String, dynamic> payload,
    int notificationId = 0,
  }) async {
    if (body.isEmpty) return;

    final dedupKey = _notificationDedupKey(
      data: payload,
      title: title,
      body: body,
    );
    if (!_registerNotificationDisplay(dedupKey)) return;

    // Falls back to a dedupKey-derived id when the caller doesn't supply one,
    // so unrelated general notifications don't collide on id 0 and overwrite
    // each other in the tray.
    await flutterLocalNotificationsPlugin.show(
      id: notificationId == 0 ? dedupKey.hashCode : notificationId,
      title: title,
      body: body,
      notificationDetails: _kNotificationDetails,
      payload: jsonEncode(payload),
    );
  }

  Future<void> showChatNotification({
    required String title,
    required String body,
    required String bookingId,
    String? chatId,
  }) async {
    if (body.isEmpty) return;

    final payload = {
      ApiParams.bookingId: bookingId,
      ApiParams.chatId: chatId ?? '',
      ApiParams.notificationType: _kChatNotificationType,
    };
    final dedupKey = _notificationDedupKey(
      data: payload,
      title: title,
      body: body,
    );
    if (!_registerNotificationDisplay(dedupKey)) return;

    // Id is keyed on the conversation (chat/booking), not the dedup key, so
    // successive messages in the same chat replace the previous notification
    // in the tray instead of stacking one per message.
    await flutterLocalNotificationsPlugin.show(
      id: chatId?.hashCode ?? bookingId.hashCode,
      title: title,
      body: body,
      notificationDetails: _kNotificationDetails,
      payload: jsonEncode(payload),
    );
  }

  Future<void> _showLocalNotification(RemoteMessage message) async {
    final text = _notificationText(message);
    if (text == null) return;
    final (:title, :body) = text;

    final dedupKey = _notificationDedupKey(
      messageId: message.messageId,
      data: message.data,
      title: title,
      body: body,
    );
    if (!_registerNotificationDisplay(dedupKey)) return;

    await flutterLocalNotificationsPlugin.show(
      id: dedupKey.hashCode,
      title: title,
      body: body,
      notificationDetails: _kNotificationDetails,
      payload: jsonEncode(message.data),
    );
  }
}
