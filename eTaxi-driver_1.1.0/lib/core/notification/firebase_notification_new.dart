import 'dart:convert';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:rxdart/rxdart.dart';

import 'package:e_taxi/utils/api_params.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/core/notification/fcm_background_handler.dart';

typedef CustomerPaymentNotificationHandler =
    void Function(Map<String, dynamic> data);

typedef NewRideRequestNotificationHandler =
    void Function(Map<String, dynamic> data);

const String _chatScreenRoute = '/ChatScreen';
const String _notificationTapKey = '__notification_tap__';

bool shouldSuppressChatNotification(Map<String, dynamic> data) {
  if (!isChatNotificationPayload(data)) return false;
  if (!Get.currentRoute.startsWith(_chatScreenRoute)) return false;
  final bookingId = extractChatBookingId(data) ?? '';
  if (bookingId.isEmpty) return true;
  return Get.parameters['bookingId']?.toString() == bookingId;
}

class FireBaseNotification {
  static final FireBaseNotification _fireBaseNotification =
      FireBaseNotification._();

  factory FireBaseNotification() {
    return _fireBaseNotification;
  }

  FireBaseNotification._();

  static void registerBackgroundHandler() {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  late FirebaseMessaging firebaseMessaging;
  final AndroidNotificationChannel channel = NotificationChannels.rideChannel;
  static BehaviorSubject<Map<String, dynamic>> selectNotificationSubject =
      BehaviorSubject<Map<String, dynamic>>();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  String FcmToken = "";

  static CustomerPaymentNotificationHandler? customerPaymentHandler;

  static NewRideRequestNotificationHandler? newRideRequestHandler;

  Future<void> firebaseCloudMessagingLSetup() async {
    firebaseMessaging = FirebaseMessaging.instance;

    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);

    try {
      final token = await firebaseMessaging.getToken();
      if (token != null) {
        FcmToken = token;
        LogUtils.printSuccess("FCM TOKEN: $FcmToken");
      }
    } catch (e) {
      LogUtils.printError("FCM token error: $e");
    }

    firebaseMessaging.onTokenRefresh.listen((token) {
      FcmToken = token;
      LogUtils.printAction("FCM TOKEN REFRESH: $token");
    });

    var initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      await savePendingRideFromNotificationData(initialMessage.data);
      selectNotification(jsonEncode(initialMessage.data), isTerminate: true);
    }

    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      LogUtils.printAction(
        "onMessage notification---->> onMessage data::${message.data}  notification::${message.notification?.title}",
      );

      if (shouldSuppressChatNotification(message.data)) {
        return;
      }

      final data = Map<String, dynamic>.from(message.data);
      final isNewRide = isNewRideRequestPayload(data);
      final title =
          message.notification?.title ??
          data[ApiParams.title]?.toString() ??
          (isNewRide ? 'New Ride Request' : '');
      final body =
          message.notification?.body ??
          data[ApiParams.body]?.toString() ??
          (isNewRide ? 'A new ride request is available' : '');

      await showNotificationFromData(
        title: title,
        body: body,
        data: data,
        id: message.hashCode,
      );

      if (isNewRide) {
        await savePendingRideFromNotificationData(data);
        final handler = newRideRequestHandler;
        if (handler != null) {
          try {
            handler(data);
          } catch (e, st) {
            LogUtils.printError('newRideRequestHandler error: $e\n$st');
          }
        } else {
          LogUtils.printWarning(
            'newRideRequestHandler is NULL — sheet may not open until Home binds',
          );
        }
        selectNotification(jsonEncode(data));
      } else if (NotificationEventType.paymentCompleted.matchesAny(
        notificationTypeCandidates(data),
      )) {
        selectNotification(jsonEncode(data));
        try {
          customerPaymentHandler?.call(data);
        } catch (_) {}
      } else {
        final maybeRide = extractRideJsonFromNotificationData(data);
        if (maybeRide != null &&
            ((maybeRide[ApiParams.bookingId] ??
                        maybeRide[ApiParams.bookingIdCamel] ??
                        maybeRide[ApiParams.booking]) !=
                    null ||
                maybeRide[ApiParams.acceptanceTimer] != null)) {
          await savePendingRideFromNotificationData({
            ...data,
            NotificationPayloadKey.eventType.key:
                data[NotificationPayloadKey.eventType.key] ??
                NotificationEventType.newRideRequest.canonicalValue,
            NotificationPayloadKey.type.key:
                data[NotificationPayloadKey.type.key] ??
                NotificationEventType.newRideRequest.canonicalValue,
          });
          try {
            newRideRequestHandler?.call({
              ...data,
              NotificationPayloadKey.eventType.key:
                  NotificationEventType.newRideRequest.canonicalValue,
              NotificationPayloadKey.type.key:
                  NotificationEventType.newRideRequest.canonicalValue,
              if (data[ApiParams.data] == null) ApiParams.data: maybeRide,
            });
          } catch (_) {}
        }
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) async {
      final data = Map<String, dynamic>.from(message.data);
      if (isNewRideRequestPayload(data)) {
        await savePendingRideFromNotificationData(data);
      }
      selectNotification(jsonEncode(data), isTerminate: true);
    });
  }

  Future<void> setUpLocalNotification() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('notification');

    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings();

    const InitializationSettings initializationSettings =
        InitializationSettings(
          android: initializationSettingsAndroid,
          iOS: initializationSettingsIOS,
        );

    await flutterLocalNotificationsPlugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (payload) async {
        LogUtils.printAction("Notification tap");
        final raw = payload.payload ?? "";
        if (raw.isEmpty) return;
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            final data = Map<String, dynamic>.from(decoded);
            await savePendingRideFromNotificationData(data);
            selectNotification(raw, isTerminate: true);
          }
        } catch (_) {}
      },
    );
    LogUtils.printSuccess("flutterLocalNotificationsPlugin Complete");
  }

  Future<void> selectNotification(
    String? payload, {
    bool isTerminate = false,
  }) async {
    if (payload != null && payload.isNotEmpty) {
      LogUtils.printAction('selectNotificationSubject: $payload');
      Map<String, dynamic> data = jsonDecode(payload);
      if (isTerminate) {
        data[_notificationTapKey] = true;
      }
      selectNotificationSubject.add(data);
    }
  }

  Future<void> notificationPermission() async {
    if (Platform.isIOS) {
      await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
    } else if (Platform.isAndroid) {
      await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    }
    await _iOSPermission(firebaseMessaging);

    try {
      final token = await firebaseMessaging.getToken();
      if (token != null) {
        FcmToken = token;
        LogUtils.printSuccess("FCM TOKEN after permission: $FcmToken");
      }
    } catch (e) {
      LogUtils.printError("FCM token error after permission: $e");
    }
  }

  Future<void> _iOSPermission(FirebaseMessaging firebaseMessaging) async {
    await firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  Future<void> showNotificationFromData({
    required String title,
    required String body,
    required Map<String, dynamic> data,
    int id = 0,
  }) async {
    if (title.isEmpty && body.isEmpty) return;

    try {
      const DarwinNotificationDetails iOSPlatformChannelSpecifics =
          DarwinNotificationDetails();
      final NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: buildRideAndroidNotificationDetails(ticker: 'ticker'),
        iOS: iOSPlatformChannelSpecifics,
      );
      await flutterLocalNotificationsPlugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: platformChannelSpecifics,
        payload: jsonEncode(data),
      );
    } catch (e) {
      LogUtils.printError("showNotificationFromData error: $e");
    }
  }
}
