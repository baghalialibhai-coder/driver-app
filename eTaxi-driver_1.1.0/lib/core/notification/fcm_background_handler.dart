import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:e_taxi/firebase_options.dart';
import 'package:e_taxi/utils/api_params.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/commons/models/enums/enum.dart';

/// The single Android notification channel this app posts ride/document/
/// payment alerts to. Defined once here (rather than as separate literal
/// strings in the background handler and `FireBaseNotification`) so the two
/// can never drift apart.
class NotificationChannels {
  static const String rideChannelId = 'high_importance_channel';
  static const String rideChannelName = 'High Importance Notifications';
  static const String rideChannelDescription =
      'This channel is used for important notifications.';

  static const AndroidNotificationChannel rideChannel =
      AndroidNotificationChannel(
        rideChannelId,
        rideChannelName,
        description: rideChannelDescription,
        importance: Importance.high,
      );
}

/// Shared `AndroidNotificationDetails` for a locally-shown ride/document/
/// payment notification — used by both the killed-app background handler
/// (`firebaseMessagingBackgroundHandler`) and the foreground path
/// (`FireBaseNotification.showNotificationFromData`), which otherwise
/// duplicated the same importance/priority/icon/sound settings.
AndroidNotificationDetails buildRideAndroidNotificationDetails({
  String? ticker,
}) {
  return AndroidNotificationDetails(
    NotificationChannels.rideChannelId,
    NotificationChannels.rideChannelName,
    channelDescription: NotificationChannels.rideChannelDescription,
    importance: Importance.max,
    priority: Priority.high,
    icon: 'notification',
    playSound: true,
    enableVibration: true,
    ticker: ticker,
  );
}

/// The `type`/`event_type`/`event` fields, in that precedence order, that
/// every notification-classification check below reads through instead of
/// a raw string literal — see `NotificationPayloadKey`'s doc comment for why
/// the backend is inconsistent about which key carries a payload's type.
List<String?> notificationTypeCandidates(Map<String, dynamic> data) => [
  data[NotificationPayloadKey.type.key]?.toString(),
  data[NotificationPayloadKey.eventType.key]?.toString(),
  data[NotificationPayloadKey.event.key]?.toString(),
];

bool isChatNotificationPayload(Map<String, dynamic> data) {
  if (data.containsKey(NotificationPayloadKey.chatId.key) ||
      data.containsKey(NotificationPayloadKey.chatIdCamel.key)) {
    return true;
  }

  return NotificationEventType.chatMessage.matchesAny(
    notificationTypeCandidates(data),
  );
}

bool isDocumentNotificationPayload(Map<String, dynamic> data) {
  final candidates = <String?>[
    ...notificationTypeCandidates(data),
    data[NotificationPayloadKey.notificationType.key]?.toString(),
  ];

  final nested = data[ApiParams.data];
  if (nested is Map) {
    candidates.add(nested[NotificationPayloadKey.type.key]?.toString());
    candidates.add(nested[NotificationPayloadKey.eventType.key]?.toString());
    candidates.add(nested[NotificationPayloadKey.event.key]?.toString());
  } else if (nested is String && nested.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(nested);
      if (decoded is Map) {
        candidates.add(decoded[NotificationPayloadKey.type.key]?.toString());
        candidates.add(
          decoded[NotificationPayloadKey.eventType.key]?.toString(),
        );
        candidates.add(decoded[NotificationPayloadKey.event.key]?.toString());
      }
    } catch (_) {}
  }

  if (NotificationEventType.documentStatus.matchesAny(candidates)) {
    return true;
  }

  final title = (data[ApiParams.title] ?? '').toString().toLowerCase();
  final body = (data[ApiParams.body] ?? '').toString().toLowerCase();
  final text = '$title $body';
  if (text.contains('document') &&
      (text.contains('approv') ||
          text.contains('reject') ||
          text.contains('verif'))) {
    return true;
  }

  return false;
}

String? extractChatBookingId(Map<String, dynamic> data) {
  final nestedBooking = data[ApiParams.booking];
  final nestedId = nestedBooking is Map
      ? (nestedBooking[ApiParams.id] ??
                nestedBooking[ApiParams.bookingId] ??
                '')
            .toString()
            .trim()
      : '';

  final id =
      (data[ApiParams.bookingId] ??
              data[ApiParams.bookingIdCamel] ??
              data[ApiParams.bookingIdLowercase] ??
              nestedId)
          .toString()
          .trim();
  if (id.isEmpty || id == 'null' || id == 'undefined') return null;
  return id;
}

bool isNewRideRequestPayload(Map<String, dynamic> data) {
  final fields = notificationTypeCandidates(data);

  if (isChatNotificationPayload(data)) return false;
  if (isDocumentNotificationPayload(data)) return false;
  if (NotificationEventType.paymentRelated.matchesAny(fields)) {
    return false;
  }

  if (NotificationEventType.newRideRequest.matchesAny(fields)) {
    return true;
  }

  if (data[ApiParams.acceptanceTimer] != null ||
      data[ApiParams.acceptanceTimerCamel] != null) {
    return true;
  }

  final nested = extractRideJsonFromNotificationData(data);
  if (nested == null) return false;
  return nested[ApiParams.acceptanceTimer] != null ||
      nested[ApiParams.acceptanceTimerCamel] != null ||
      (nested[ApiParams.bookingId] ??
              nested[ApiParams.bookingIdCamel] ??
              nested[ApiParams.booking]) !=
          null;
}

Map<String, dynamic>? extractRideJsonFromNotificationData(
  Map<String, dynamic> data,
) {
  if (isChatNotificationPayload(data)) return null;
  if (isDocumentNotificationPayload(data)) return null;

  final rideDataRaw = data[ApiParams.data];
  if (rideDataRaw is String && rideDataRaw.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(rideDataRaw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
  } else if (rideDataRaw is Map) {
    return Map<String, dynamic>.from(rideDataRaw);
  }

  for (final key in [
    ApiParams.ride,
    ApiParams.rideData,
    ApiParams.rideDataCamel,
    ApiParams.payload,
  ]) {
    final value = data[key];
    if (value is String && value.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(value);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    } else if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
  }

  final hasBooking =
      (data[ApiParams.bookingId] ?? data[ApiParams.bookingIdCamel]) != null ||
      data[ApiParams.booking] is Map;
  final hasPickup = data[ApiParams.pickup] != null;
  final hasTimer =
      data[ApiParams.acceptanceTimer] != null ||
      data[ApiParams.acceptanceTimerCamel] != null;
  if (hasBooking || hasPickup || hasTimer) {
    return Map<String, dynamic>.from(data);
  }

  return null;
}

Future<void> savePendingRideFromNotificationData(
  Map<String, dynamic> data,
) async {
  if (!isNewRideRequestPayload(data)) return;

  final rideJson = extractRideJsonFromNotificationData(data);
  if (rideJson == null) return;

  final nestedBookingId = rideJson[ApiParams.booking];
  final bookingId =
      (rideJson[ApiParams.bookingId] ??
              rideJson[ApiParams.bookingIdCamel] ??
              (nestedBookingId is Map ? nestedBookingId[ApiParams.id] : null) ??
              '')
          .toString()
          .trim();
  if (bookingId.isEmpty) return;

  final activeId = AppPreference.getString(AppPreference.activeBookingId);
  if (activeId.isNotEmpty && activeId == bookingId) return;

  if (!AppPreference.getBoolean(AppPreference.driverIsOnline)) return;

  if (AppPreference.isRideRequestDismissed(bookingId)) return;

  if (AppPreference.isRidePostTrip(bookingId)) return;

  final timerRaw =
      rideJson[ApiParams.acceptanceTimer] ??
      rideJson[ApiParams.acceptanceTimerCamel];
  final timer = timerRaw is int
      ? timerRaw
      : int.tryParse(timerRaw?.toString() ?? '') ?? 10;

  // Note: this is this app's own local SharedPreferences serialization
  // format (read back via the same literal keys in HomeController), not a
  // backend request/response contract — so it intentionally does not use
  // ApiParams.
  await AppPreference.setString(
    AppPreference.pendingRideRequestData,
    jsonEncode({
      'rideData': rideJson,
      'receivedAt': DateTime.now().millisecondsSinceEpoch,
      'acceptanceTimer': timer,
      'bookingId': bookingId,
    }),
  );
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  await AppPreference.initMySharedPreferences();

  final data = Map<String, dynamic>.from(message.data);
  final isNewRide = isNewRideRequestPayload(data);
  if (isNewRide) {
    await savePendingRideFromNotificationData(data);
  }

  if (message.notification != null) return;

  final title =
      data[ApiParams.title]?.toString() ??
      (isNewRide ? 'New Ride Request' : '');
  final body =
      data[ApiParams.body]?.toString() ??
      (isNewRide ? 'A new ride request is available' : '');
  if (title.isEmpty && body.isEmpty) return;

  final plugin = FlutterLocalNotificationsPlugin();
  if (Platform.isAndroid) {
    await plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(NotificationChannels.rideChannel);
  }

  await plugin.show(
    id: message.hashCode,
    title: title,
    body: body,
    notificationDetails: NotificationDetails(
      android: buildRideAndroidNotificationDetails(),
    ),
    payload: jsonEncode(data),
  );
}
