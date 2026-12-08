import 'dart:async';
import 'dart:convert';

import 'package:e_taxi/core/constants/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppPreference {
  static late SharedPreferences _prefs;
  static const String _languageKey = 'languageKey';
  static const String _appLanguageCachePrefix = 'appLanguageCache_';
  static const String _appLanguageUpdatedAtPrefix = 'appLanguageUpdatedAt_';
  static const String _appLanguageCacheSchemaKey = 'appLanguageCacheSchema';
  static const int appLanguageCacheSchema = 3;
  static const String onboardingDone = 'onboardingDone';
  static const String userToken = "userToken";
  static const String userStep = "userStepComplete";
  static const String userInitData = "userIniData";
  static const String userRegisterStepComplete = "userRegiStepComp";
  static const String profileApprove = "ProfileApprove";
  static const String userId = "UserID";
  static const String languageIndex = "LanguageIndexave";
  static const String location = "USER LOCATION";
  static const String driverRideType = "driverRideType";
  static const String driverRideTime = "driverRideTime";
  static const String driverIsOnline = "driverIsOnline";
  static const String locationPermissionDeclined =
      "locationPermissionDeclined";
  static const String backgroundLocationPermissionDeclined =
      "backgroundLocationPermissionDeclined";
  static const String notificationPermissionAllowed =
      "notificationPermissionAllowed";
  static const String notificationPermissionDeclined =
      "notificationPermissionDeclined";
  static const String otpProvider = "otpProvider";

  /// `LoginType.name` of the method used for the current session (cleared
  /// on logout with the rest of the prefs).
  static const String loginType = "loginType";

  static const String pendingReviewData = "pendingReviewData";

  static const String pendingRideRequestData = "pendingRideRequestData";

  static const String dismissedRideRequestIds = "dismissedRideRequestIds";

  static const String activeBookingId = "activeBookingId";

  static const String activeRideData = "activeRideData";

  static const String lastCompletedRideShownId = "last_completed_ride_shown_id";

  static const String paymentConfirmedBookingId = "payment_confirmed_booking_id";

  static const String lastSettlementBookingId = "last_settlement_booking_id";

  static const String lastConfirmedTransactionId = "last_confirmed_transaction_id";

  static const String appPrimaryColor = "appPrimaryColor";

  static const String userProfileData = "USERPROFILEDATA";

  static bool isRideBookingSettled(String? bookingId) {
    final id = bookingId?.trim() ?? '';
    if (id.isEmpty) return false;
    if (getString(paymentConfirmedBookingId).trim() == id) return true;
    if (getString(lastSettlementBookingId).trim() == id) return true;
    return false;
  }

  static bool isRidePostTrip(String? bookingId) {
    final id = bookingId?.trim() ?? '';
    if (id.isEmpty) return false;
    if (isRideBookingSettled(id)) return true;
    return getString(lastCompletedRideShownId).trim() == id;
  }

  static bool isTransactionConfirmed(String? transactionId) {
    final id = transactionId?.trim() ?? '';
    if (id.isEmpty) return false;
    return getString(lastConfirmedTransactionId).trim() == id;
  }


  static Future<void> markPaymentConfirmed({
    required String bookingId,
    String? transactionId,
  }) async {
    final id = bookingId.trim();
    if (id.isNotEmpty) {
      await setString(paymentConfirmedBookingId, id);
      await setString(lastSettlementBookingId, id);
      await setString(lastCompletedRideShownId, id);
    }
    final txn = transactionId?.trim() ?? '';
    if (txn.isNotEmpty) {
      await setString(lastConfirmedTransactionId, txn);
    }
  }

  static Future<void> markRidePostTrip(String bookingId) async {
    final id = bookingId.trim();
    if (id.isEmpty) return;
    await setString(lastCompletedRideShownId, id);
  }

  static Future initMySharedPreferences() async {
    _prefs = await SharedPreferences.getInstance();
  }

  static Future<void> reload() async {
    await _prefs.reload();
  }

  static Future<void> clearSharedPreferences() async {
    final dismissed = getDismissedRideRequestIds();
    await _prefs.clear();
    if (dismissed.isNotEmpty) {
      await setDismissedRideRequestIds(dismissed);
    }
    return;
  }

  static List<String> getDismissedRideRequestIds() {
    final raw = getString(dismissedRideRequestIds).trim();
    if (raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> setDismissedRideRequestIds(List<String> ids) async {
    final unique = <String>[];
    for (final id in ids) {
      final trimmed = id.trim();
      if (trimmed.isEmpty || unique.contains(trimmed)) continue;
      unique.add(trimmed);
    }
    final capped =
        unique.length > 50 ? unique.sublist(unique.length - 50) : unique;
    await setString(dismissedRideRequestIds, jsonEncode(capped));
  }

  static bool isRideRequestDismissed(String? bookingId) {
    final id = bookingId?.trim() ?? '';
    if (id.isEmpty) return false;
    return getDismissedRideRequestIds().contains(id);
  }

  static Future<void> markRideRequestDismissed(String? bookingId) async {
    final id = bookingId?.trim() ?? '';
    if (id.isEmpty) return;
    final ids = getDismissedRideRequestIds();
    if (ids.contains(id)) return;
    ids.add(id);
    await setDismissedRideRequestIds(ids);
  }

  static Future<void> clearRideRequestDismissed(String? bookingId) async {
    final id = bookingId?.trim() ?? '';
    if (id.isEmpty) return;
    final ids = getDismissedRideRequestIds();
    if (!ids.remove(id)) return;
    await setDismissedRideRequestIds(ids);
  }

  static bool hasLanguagePreference() {
    final String? value = _prefs.getString(_languageKey);
    return value != null && value.trim().isNotEmpty;
  }

  static String? getLanguageCodeOrNull() {
    final String? value = _prefs.getString(_languageKey);
    if (value != null && value.trim().isNotEmpty) {
      return value.trim();
    }

    if (_prefs.containsKey(languageIndex)) {
      final index = getInt(languageIndex);
      const legacyCodes = ['en', 'hi', 'ar', 'pt', 'he', 'ru'];
      if (index >= 0 && index < legacyCodes.length) {
        return legacyCodes[index];
      }
    }
    return null;
  }

  static String getLanguage() {
    return getLanguageCodeOrNull() ?? '';
  }

  static Future setLanguage(String value) async {
    await _prefs.setString(_languageKey, value.trim());
  }

  static Future<void> clearLanguagePreference() async {
    await _prefs.remove(_languageKey);
    await _prefs.remove(languageIndex);
  }

  static Future<void> setCachedAppLanguage(
    String code,
    Map<String, String> translations,
  ) async {
    final language =
        code.trim().isEmpty ? Constants.defaultLanguageCode : code.trim();
    await _prefs.setString(
      '$_appLanguageCachePrefix$language',
      jsonEncode(translations),
    );
  }

  static Map<String, String> getCachedAppLanguage(String code) {
    final language =
        code.trim().isEmpty ? Constants.defaultLanguageCode : code.trim();
    final raw = _prefs.getString('$_appLanguageCachePrefix$language');
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return decoded.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
    } catch (_) {
      return {};
    }
  }

  static int getCachedLanguageUpdatedAt(String code) {
    final language =
        code.trim().isEmpty ? Constants.defaultLanguageCode : code.trim();
    return _prefs.getInt('$_appLanguageUpdatedAtPrefix$language') ?? 0;
  }

  static Future<void> setCachedLanguageUpdatedAt(
    String code,
    int updatedAt,
  ) async {
    final language =
        code.trim().isEmpty ? Constants.defaultLanguageCode : code.trim();
    await _prefs.setInt('$_appLanguageUpdatedAtPrefix$language', updatedAt);
  }

  static int getAppLanguageCacheSchema() {
    return _prefs.getInt(_appLanguageCacheSchemaKey) ?? 0;
  }

  static Future<void> setAppLanguageCacheSchema(int schema) async {
    await _prefs.setInt(_appLanguageCacheSchemaKey, schema);
  }

  static Future setString(String key, String value) async {
    await _prefs.setString(key, value);
  }

  static void removeKey(String key) {
    _prefs.remove(key);
  }

  static String getString(String key) {
    final String? value = _prefs.getString(key);
    return value ?? "";
  }

  static Future setBoolean(String key, {required bool value}) async {
    await _prefs.setBool(key, value);
  }

  static bool getBoolean(String key) {
    final bool? value = _prefs.getBool(key);
    return value ?? false;
  }

  static Future setLong(String key, double value) async {
    await _prefs.setDouble(key, value);
  }

  static double getLong(String key) {
    final double? value = _prefs.getDouble(key);
    return value ?? 0.0;
  }

  static Future setInt(String key, int value) async {
    await _prefs.setInt(key, value);
  }

  static int getInt(String key) {
    final int? value = _prefs.getInt(key);
    return value ?? 0;
  }

  static setProfileModel(String data) {
    _prefs.setString(userProfileData, data);
  }

  static String getProfileData() {
    return _prefs.getString(userProfileData) ?? "";
  }
}
