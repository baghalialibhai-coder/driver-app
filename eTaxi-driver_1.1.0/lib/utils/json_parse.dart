/// Lenient converters for backend JSON values whose wire type is not
/// consistent across endpoints (ints sent as strings, bools sent as `0`/`1`
/// or `"true"`, empty strings for missing numbers, ...). Use these from model
/// `fromJson` factories instead of re-declaring private `_parseX` helpers.
class JsonParse {
  JsonParse._();

  static String? asString(dynamic value) => value?.toString();

  /// `null`/`""` → `null`; doubles are rounded.
  static int? asInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.round();
    final s = value.toString().trim();
    if (s.isEmpty) return null;
    return int.tryParse(s) ?? double.tryParse(s)?.round();
  }

  static num? asNum(dynamic value) {
    if (value == null) return null;
    if (value is num) return value;
    return num.tryParse(value.toString().trim());
  }

  /// Accepts `true`/`false`, `1`/`0` and their string forms; anything else
  /// is `null`.
  static bool? asBool(dynamic value) {
    if (value == null) return null;
    if (value is bool) return value;
    if (value is num) return value != 0;
    final s = value.toString().trim().toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0') return false;
    return null;
  }

  static bool asBoolOr(dynamic value, {bool defaultValue = false}) =>
      asBool(value) ?? defaultValue;
}
