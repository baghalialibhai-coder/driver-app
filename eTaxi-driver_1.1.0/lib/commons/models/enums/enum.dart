enum LoginType {
  phone("Phone"),
  email("Email"),
  google("Google"),
  apple("Apple");

  final String name;

  const LoginType(this.name);
}

enum RegistrationStep {
  location(0),
  profile(1),
  vehicle(2),
  document(3),
  home(4);

  final int value;

  const RegistrationStep(this.value);
}

/// Why the phone OTP screen is shown: a plain OTP login (new driver), or
/// verifying ownership before setting/resetting the phone password.
enum PhoneOtpPurpose { login, setPassword }

/// Keys backend push/socket payloads use to carry a notification's type.
/// Different events are inconsistently sent under different keys, so every
/// notification-classification check should read through these instead of
/// a raw string literal.
enum NotificationPayloadKey {
  type("type"),
  eventType("event_type"),
  event("event"),
  notificationType("notification_type"),
  chatId("chat_id"),
  chatIdCamel("chatId");

  final String key;

  const NotificationPayloadKey(this.key);
}

/// Canonical notification/event categories sent by the backend (FCM data
/// payloads and the Pusher socket channel). Backend values for the same
/// category are inconsistently cased/delimited (e.g. `payment_success` vs
/// `payment.success`), so each category lists every raw value it is known
/// to arrive as, split into values that must match exactly and values that
/// may appear as a substring of a longer event string.
enum NotificationEventType {
  chatMessage(
    canonicalValue: "chat_message",
    exactValues: ["chat", "new_message", "chat_message"],
    containsValues: ["chat.message", "new_message"],
  ),
  documentStatus(
    canonicalValue: "document",
    exactValues: [],
    containsValues: ["document"],
  ),
  newRideRequest(
    canonicalValue: "new_ride_request",
    exactValues: ["new_ride_request", "new.ride.request"],
    containsValues: ["new_ride"],
  ),
  paymentCompleted(
    canonicalValue: "payment_completed",
    exactValues: ["payment_completed", "payment_success", "payment.success"],
    containsValues: [],
  ),
  paymentRelated(
    canonicalValue: "payment",
    exactValues: [],
    containsValues: ["payment"],
  ),
  bookingCancelled(
    canonicalValue: "booking_cancelled",
    exactValues: [
      "user_cancle_booking",
      "user_cancel_booking",
      "user.cancel.booking",
      "booking_cancelled",
      "booking.cancelled",
      "ride_cancelled",
      "ride.cancelled",
      "cancelled",
      "canceled",
      "user_cancelled",
      "user_canceled",
    ],
    containsValues: ["cancle_booking", "cancel_booking"],
  ),
  connectionEstablished(
    canonicalValue: "connection_established",
    exactValues: ["connection_established"],
    containsValues: [],
  ),
  subscriptionExpiryReminder(
    canonicalValue: "subscription_expiry_reminder",
    exactValues: ["subscription_expiry_reminder"],
    containsValues: [],
  );

  /// Value to send when constructing an outgoing/synthetic payload.
  final String canonicalValue;
  final List<String> exactValues;
  final List<String> containsValues;

  const NotificationEventType({
    required this.canonicalValue,
    required this.exactValues,
    required this.containsValues,
  });

  bool matches(String? raw) {
    final value = raw?.toString().toLowerCase().trim() ?? '';
    if (value.isEmpty) return false;
    if (exactValues.contains(value)) return true;
    return containsValues.any((candidate) => value.contains(candidate));
  }

  bool matchesAny(Iterable<String?> values) => values.any(matches);
}

/// A ride/booking's lifecycle stage. The backend's numeric `status`/`statusNo`
/// API field (1-5) is the canonical value sent in requests; the same stage is
/// also returned as inconsistently-spelled strings in various response
/// models, so every stage lists every raw value it is known to arrive as.
enum RideStatus {
  accepted(
    code: 1,
    aliases: ["accepted", "assigned", "driver_accepted", "confirmed"],
  ),
  arrived(code: 2, aliases: ["arrived", "driver_arrived", "reached"]),
  started(
    code: 3,
    aliases: ["started", "in_progress", "inprogress", "ongoing"],
  ),
  completed(code: 4, aliases: ["completed", "complete"]),
  cancelled(
    code: 5,
    aliases: [
      "cancelled",
      "canceled",
      "user_cancelled",
      "user_canceled",
      "driver_cancelled",
      "driver_canceled",
    ],
  );

  /// Value sent to/expected from the `status`/`statusNo` API field.
  final int code;
  final List<String> aliases;

  const RideStatus({required this.code, required this.aliases});

  static RideStatus? fromCode(int? code) {
    if (code == null) return null;
    for (final status in RideStatus.values) {
      if (status.code == code) return status;
    }
    return null;
  }

  static RideStatus? fromApiValue(String? raw, {bool isCode = false}) {
    final value = raw?.toString().toLowerCase().trim() ?? '';
    if (value.isEmpty) return null;
    if (isCode) return fromCode(int.tryParse(value));
    for (final status in RideStatus.values) {
      if (status.aliases.contains(value)) return status;
    }
    return null;
  }
}

/// A driver subscription's `status` from the `/driver/subscription/*` APIs.
enum SubscriptionStatus {
  active("active"),
  upcoming("upcoming"),
  expired("expired"),
  cancelled("cancelled");

  final String value;

  const SubscriptionStatus(this.value);

  static SubscriptionStatus? fromValue(String? raw) {
    final value = raw?.toLowerCase().trim();
    for (final status in SubscriptionStatus.values) {
      if (status.value == value) return status;
    }
    return null;
  }
}

/// Result of `POST /driver/subscription/verify-payment`. The backend reports
/// pending as HTTP 202 and failed as HTTP 402 (see [httpStatus]), both with
/// `success: false`, so those arrive as an `AppException` carrying that code.
enum SubscriptionPaymentStatus {
  pending("pending", httpStatus: 202),
  completed("completed", httpStatus: 200),
  failed("failed", httpStatus: 402);

  final String value;
  final int httpStatus;

  const SubscriptionPaymentStatus(this.value, {required this.httpStatus});

  static SubscriptionPaymentStatus? fromValue(String? raw) {
    final value = raw?.toLowerCase().trim();
    for (final status in SubscriptionPaymentStatus.values) {
      if (status.value == value) return status;
    }
    return null;
  }

  static SubscriptionPaymentStatus? fromHttpStatus(int code) {
    for (final status in SubscriptionPaymentStatus.values) {
      if (status.httpStatus == code) return status;
    }
    return null;
  }
}

/// `payment_method` values the subscription purchase API accepts. Which ones
/// are offered comes from `payment_methods` in `/driver/subscription/plans`.
enum SubscriptionPaymentMethod {
  wallet("wallet"),
  razorpay("razorpay"),
  stripe("stripe"),
  paytm("paytm");

  final String value;

  const SubscriptionPaymentMethod(this.value);

  static SubscriptionPaymentMethod? fromValue(String? raw) {
    final value = raw?.toLowerCase().trim();
    for (final method in SubscriptionPaymentMethod.values) {
      if (method.value == value) return method;
    }
    return null;
  }
}
