/// Field names used in backend request bodies and response/socket JSON
/// payloads. Whenever a request or response parameter is added or changed,
/// define its key here first and reference it from call sites — never
/// repeat the raw string literal inline.
class ApiParams {
  // Common identifiers
  static const String id = "id";
  static const String bookingId = "booking_id";
  static const String bookingIdCamel = "bookingId";
  static const String bookingIdLowercase = "bookingid";
  static const String booking = "booking";
  static const String status = "status";
  static const String bookingStatus = "booking_status";
  static const String driverAuthToken = "driver_auth_token";
  static const String transactionId = "transaction_id";
  static const String transactionIdCamel = "transactionId";
  static const String paymentMethod = "payment_method";
  static const String socketId = "socket_id";

  // Notification / ride payload
  static const String title = "title";
  static const String body = "body";
  static const String data = "data";
  static const String pickup = "pickup";
  static const String acceptanceTimer = "acceptance_timer";
  static const String acceptanceTimerCamel = "acceptanceTimer";
  static const String ride = "ride";
  static const String rideData = "ride_data";
  static const String rideDataCamel = "rideData";
  static const String payload = "payload";

  // Phone + password auth (check-phone, login/phone-password, password/*)
  static const String phone = "phone";
  static const String countryCode = "country_code";
  static const String password = "password";
  static const String passwordConfirmation = "password_confirmation";
  static const String otp = "otp";
  static const String firebaseIdToken = "firebase_id_token";
  static const String deviceToken = "device_token";
  static const String isRegister = "is_register";
  static const String hasPassword = "has_password";
  static const String currentPassword = "current_password";
  static const String newPassword = "new_password";

  // Route (POST /driver/route)
  static const String originLatitude = "origin_latitude";
  static const String originLongitude = "origin_longitude";
  static const String destinationLatitude = "destination_latitude";
  static const String destinationLongitude = "destination_longitude";
  static const String encodedPolyline = "encoded_polyline";
  static const String distanceMeters = "distance_meters";
  static const String durationSeconds = "duration_seconds";
  static const String instruction = "instruction";
  static const String error = "error";
  static const String message = "message";

  // Places (POST /driver/places/autocomplete, /driver/places/details)
  static const String input = "input";
  static const String latitude = "latitude";
  static const String longitude = "longitude";
  static const String sessionToken = "session_token";
  static const String placeId = "place_id";
  static const String description = "description";
  static const String name = "name";
  static const String formattedAddress = "formatted_address";

  // Subscription (/driver/subscription/*)
  static const String planId = "plan_id";
  static const String planName = "plan_name";
  static const String price = "price";
  static const String amount = "amount";
  static const String currency = "currency";
  static const String currencySymbol = "currency_symbol";
  static const String durationType = "duration_type";
  static const String durationDays = "duration_days";
  static const String commissionRate = "commission_rate";
  static const String startsAt = "starts_at";
  static const String endsAt = "ends_at";
  static const String remainingDays = "remaining_days";
  static const String statusLabel = "status_label";
  static const String isEnabled = "is_enabled";
  static const String plans = "plans";
  static const String paymentMethods = "payment_methods";
  static const String walletBalance = "wallet_balance";
  static const String activeSubscription = "active_subscription";
  static const String requiresPayment = "requires_payment";
  static const String payment = "payment";
  static const String paymentLink = "payment_link";
  static const String paymentStatus = "payment_status";
  static const String isExistingPayment = "is_existing_payment";
  static const String subscription = "subscription";
  static const String subscriptions = "subscriptions";
  static const String pagination = "pagination";
  static const String page = "page";
  static const String perPage = "per_page";
  static const String transaction = "transaction";
  static const String source = "source";
  static const String paidAt = "paid_at";

  // Socket (Pusher protocol envelope) — named distinctly from
  // NotificationPayloadKey.event/.eventType (lib/commons/models/enums/enum.dart),
  // which are the *incoming* payload's type-classification keys. These are
  // the *outgoing* envelope keys SocketChannelService sends; same literal
  // value ("event"), different purpose — don't conflate the two.
  static const String socketEnvelopeEvent = "event";
  static const String socketEnvelopeChannel = "channel";
}
