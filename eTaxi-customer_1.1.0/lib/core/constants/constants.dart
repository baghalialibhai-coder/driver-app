import 'package:e_taxi/features/splash/models/settings_model.dart';
import 'package:e_taxi/core/api/api_constants.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class Constants {
  static const String fontFamily = "Outfit";
  static const String defaultLanguageCode = "en";

  /// Number of digits in a login OTP.
  static const int otpLength = 6;

  static const Map<String, String> _defaultCountryByLanguage = {
    'en': 'US',
    'hi': 'IN',
    'ar': 'AE',
    'pt': 'PT',
    'he': 'IL',
    'ru': 'RU',
  };

  /// The single source of truth for "what country subtag does this language
  /// fall back to" when the backend doesn't send one.
  static String defaultCountryForLanguage(String code) {
    return _defaultCountryByLanguage[code.trim().toLowerCase()] ?? 'US';
  }

  /// Trims + lowercases a language code, defaulting to [defaultLanguageCode]
  /// when empty.
  static String normalizeLanguageCode(String code) {
    final trimmed = code.trim();
    return trimmed.isEmpty ? defaultLanguageCode : trimmed.toLowerCase();
  }

  /// Trims/uppercases [countryCode] when given, otherwise falls back to
  /// [defaultCountryForLanguage] for [normalizedLanguageCode].
  static String resolveCountryCode(
    String normalizedLanguageCode, {
    String? countryCode,
  }) {
    final trimmed = countryCode?.trim() ?? '';
    return trimmed.isNotEmpty
        ? trimmed.toUpperCase()
        : defaultCountryForLanguage(normalizedLanguageCode);
  }

  /// The app's current UI language code, falling back to [defaultLanguageCode]
  /// before any locale has been set.
  static String get currentLanguageCode =>
      Get.locale?.languageCode ?? defaultLanguageCode;
}

/// App-wide runtime state, mostly populated from the backend "settings" API
/// response and read from all over the app via [AppConstant.internal].
class AppConstant {
  AppConstant._();

  static AppConstant internal = AppConstant._();

  factory AppConstant() => internal;

  // --- Session / current trip -----------------------------------------
  String userLoginType = "";
  String bookingId = "";
  String socketId = "";
  RxString reportString = "".obs;

  // --- App identity & store metadata -----------------------------------
  String appName = "eTaxi";
  String androidAppVersion = "";
  String iosAppVersion = "";
  bool androidForceUpdate = false;
  bool iosForceUpdate = false;
  bool maintenanceMode = false;
  bool demoMode = false;
  String androidLink = "";
  String iosLink = "";
  String appStoreId = "";

  // --- Support contacts --------------------------------------------------
  String supportEmail = "";
  String supportPhone = "";

  // --- Localization & currency --------------------------------------------
  String countryCode = "IN";
  String local = "en_IN";
  String currency = "INR";
  String currencySymbol = "";
  String currencyName = "";

  // --- OTP provider --------------------------------------------------------
  String otpProvider = 'firebase';

  // --- Login methods (settings API) ----------------------------------------
  bool mobileAuthEnabled = true;
  bool emailAuthEnabled = true;
  bool googleAuthEnabled = true;
  bool appleAuthEnabled = true;

  /// True when OTP is verified by the backend (msg91/whatsapp) instead of
  /// Firebase's own client-side verification flow.
  bool get isBackendOtpProvider {
    final provider = otpProvider.trim().toLowerCase();
    return provider == 'msg91' || provider == 'whatsapp';
  }

  // --- Branding / theming --------------------------------------------------
  String appPrimaryColor = "";
  Color? mainPrimaryColor;
  Color? primaryContainer;

  /// Bumped on every successful [applyPrimaryColor] call so widgets can
  /// react to a live branding-color change without rebuilding on every field.
  final RxInt brandingVersion = 0.obs;

  bool applyPrimaryColor(String hex) {
    final color = AppColors.tryParseHexColor(hex);
    if (color == null) return false;
    appPrimaryColor = hex.trim();
    mainPrimaryColor = color;
    primaryContainer = Color.alphaBlend(
      color.withValues(alpha: 0.12),
      AppColors.whiteColor,
    );
    brandingVersion.value++;
    return true;
  }

  // --- Pusher (realtime) ---------------------------------------------------
  PusherSettings pusher = PusherSettings();

  String get pusherWebsocketUrl => pusher.websocketUrl;

  // --- Content page links (CMS pages served by the backend) ---------------
  String get aboutUs => _contentPageUrl('about-us');
  String get termsCondition => _contentPageUrl('terms-conditions');
  String get privacyPolicy => _contentPageUrl('privacy-policy');
  String get contactUs => _contentPageUrl('contact-us');

  String _contentPageUrl(String slug) {
    final base = '${ApiConstants.domain}/page/$slug';
    final code = AppPreference.getLanguage().trim();
    if (code.isEmpty) return base;
    return '$base?code=$code';
  }
}
