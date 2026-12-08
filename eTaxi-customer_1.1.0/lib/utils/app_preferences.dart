import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:e_taxi/features/auth/models/register_model.dart';
import 'package:e_taxi/core/constants/constants.dart';

class AppPreference {
  static late SharedPreferences _prefs;

  static const String _languageKey = 'languageKey1';
  static const String _languageUserSelectedKey = 'languageUserSelected';
  static const String _appLanguageCachePrefix = 'appLanguageCache_';
  static const String _appLanguageUpdatedAtPrefix = 'appLanguageUpdatedAt_';
  static const String languageCacheSchema = 'languageCacheSchema';
  static const int currentLanguageCacheSchema = 2;
  static const String onboardingDone = "OnBoardingDone1";
  static const String userToken = "userToken1";
  static const String userLogin = "userLogin1";

  static const String userModel = "userModel1";
  static const String languageIndex = "languageIndex";
  static const List<String> _legacyLanguageCodes = [
    'en',
    'hi',
    'ar',
    'pt',
    'he',
    'ru',
  ];
  static const String userLoginDetailsModel = "userLoginDetailsModel1";
  static const String userId = "USERID";
  static const String rideType = "rideType";
  static const String RideTime = "RideTime";
  static const String bookingFare = "bookingFare";
  static const String driverLastLocation = "driverLastLocation";
  static const String driverProfile = "driverProfile";
  static const String pendingDriverReview = "pendingDriverReview";
  static const String reviewedBookingIds = "reviewedBookingIds";
  static const String paidBookingIds = "paidBookingIds";
  static const String appPrimaryColor = "appPrimaryColor";
  static const String pusherSettings = "pusherSettings";
  static const String otpProvider = "otpProvider";
  static const String recentPlaces = "recentPlaces";

  static const location = "Location0";
  static const walletData = "walletData";

  static Future initMySharedPreferences() async {
    _prefs = await SharedPreferences.getInstance();
  }

  static Future<void> clearSharedPreferences() async {
    final keysToPreserve = <String, Object?>{};
    for (final key in _prefs.getKeys()) {
      if (key.startsWith(paidBookingIds) ||
          key.startsWith(reviewedBookingIds) ||
          key == appPrimaryColor ||
          key == pusherSettings ||
          key == otpProvider) {
        keysToPreserve[key] = _prefs.get(key);
      }
    }

    await _prefs.clear();

    for (final entry in keysToPreserve.entries) {
      final value = entry.value;
      if (value is String) {
        await _prefs.setString(entry.key, value);
      } else if (value is bool) {
        await _prefs.setBool(entry.key, value);
      } else if (value is int) {
        await _prefs.setInt(entry.key, value);
      } else if (value is double) {
        await _prefs.setDouble(entry.key, value);
      } else if (value is List<String>) {
        await _prefs.setStringList(entry.key, value);
      }
    }
  }

  static void removeKey(String key) {
    _prefs.remove(key);
  }

  static Future<void> removeKeysWithPrefix(String prefix) async {
    final keys = _prefs.getKeys().where((key) => key.startsWith(prefix));
    for (final key in keys.toList()) {
      await _prefs.remove(key);
    }
  }

  static Future setString(String key, String value) async {
    await _prefs.setString(key, value);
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

  static bool hasLanguagePreference() {
    return getBoolean(_languageUserSelectedKey);
  }

  static bool isLoggedIn() {
    return getString(userToken).trim().isNotEmpty && getBoolean(userLogin);
  }

  static Future<void> clearLanguagePreference() async {
    await _prefs.remove(_languageKey);
    await _prefs.remove(languageIndex);
    await _prefs.remove(_languageUserSelectedKey);
    await removeKeysWithPrefix(_appLanguageCachePrefix);
    await removeKeysWithPrefix(_appLanguageUpdatedAtPrefix);
  }

  static String getLanguage() {
    final String? value = _prefs.getString(_languageKey);
    if (value != null && value.trim().isNotEmpty) {
      return value.trim();
    }

    if (_prefs.containsKey(languageIndex)) {
      final index = _prefs.getInt(languageIndex) ?? 0;
      final code = codeFromLanguageIndex(index);
      _prefs.setString(_languageKey, code);
      return code;
    }

    return Constants.defaultLanguageCode;
  }

  static Future setLanguage(String value) async {
    await _prefs.setString(_languageKey, value.trim());
  }

  static Future setLanguageUserSelected(String value) async {
    await setLanguage(value);
    await setBoolean(_languageUserSelectedKey, value: true);
  }

  /// Trimmed [code], or the default language when it's empty.
  static String _languageOrDefault(String code) {
    final trimmed = code.trim();
    return trimmed.isEmpty ? Constants.defaultLanguageCode : trimmed;
  }

  static Future<void> setCachedAppLanguage(
    String code,
    Map<String, String> translations,
  ) async {
    await _prefs.setString(
      '$_appLanguageCachePrefix${_languageOrDefault(code)}',
      jsonEncode(translations),
    );
  }

  static Map<String, String> getCachedAppLanguage(String code) {
    final raw = _prefs.getString(
      '$_appLanguageCachePrefix${_languageOrDefault(code)}',
    );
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

  static Future<void> setCachedAppLanguageUpdatedAt(
    String code,
    int updatedAt,
  ) async {
    await _prefs.setInt(
      '$_appLanguageUpdatedAtPrefix${_languageOrDefault(code)}',
      updatedAt,
    );
  }

  static int getCachedAppLanguageUpdatedAt(String code) {
    return _prefs.getInt(
          '$_appLanguageUpdatedAtPrefix${_languageOrDefault(code)}',
        ) ??
        0;
  }

  static int getLanguageCacheSchema() {
    return getInt(languageCacheSchema);
  }

  static Future<void> setLanguageCacheSchema(int version) async {
    await setInt(languageCacheSchema, version);
  }

  static String codeFromLanguageIndex(int index) {
    if (index >= 0 && index < _legacyLanguageCodes.length) {
      return _legacyLanguageCodes[index];
    }
    return Constants.defaultLanguageCode;
  }

  static void setUserModel(User? user) {
    _prefs.setString(userModel, jsonEncode(user?.toJson()));
  }

  static User? getUserModel() {
    final data = _prefs.getString(userModel) ?? "";

    if (data.isEmpty) {
      return null;
    }
    final Map<String, dynamic> model = jsonDecode(data) as Map<String, dynamic>;
    return User.fromJson(model);
  }
}
