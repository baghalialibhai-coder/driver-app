/// Field names used in backend request/response and push/socket JSON
/// payloads. Whenever a request, response, or socket-event field is
/// touched, define its key here first and reference it from call sites —
/// never repeat the raw string literal inline.
///
/// The `event` socket-classification key, and the *values* compared against
/// `type`/`notification_type`/`chat_id` (e.g. `'chat'`, `'refund'`), are
/// intentionally left out of this list — they're a separate, larger
/// refactor, not a general param-name cleanup.
class ApiParams {
  // Common identifiers
  static const String id = "id";
  static const String bookingId = "booking_id";
  static const String booking = "booking";
  static const String user = "user";
  static const String userId = "user_id";
  static const String status = "status";
  static const String socketId = "socket_id";
  static const String data = "data";
  static const String channel = "channel";

  // Notification payload
  static const String title = "title";
  static const String body = "body";
  static const String message = "message";
  static const String chatId = "chat_id";
  static const String notificationType = "type";
  static const String notificationTypeFallback = "notification_type";

  // Ride-issue payload
  static const String issueReport = "issue_report";
  static const String issueTypeLabel = "issue_type_label";
  static const String customIssue = "custom_issue";
}
