import 'package:e_taxi/core/constants/api_constants.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:get/get.dart';

class Constants {
  // ---------------------------------------------------------------------
  // Singleton boilerplate
  // ---------------------------------------------------------------------
  Constants._();
  factory Constants() {
    return _internal;
  }
  static Constants _internal = Constants._();

  // ---------------------------------------------------------------------
  // App-wide static constants
  // ---------------------------------------------------------------------
  static const String fontFamily = "Outfit";
  static const String defaultLanguageCode = "en";

  // ---------------------------------------------------------------------
  // Language / locale helpers
  // ---------------------------------------------------------------------

  /// Fallback country per language when the backend doesn't supply one.
  static const Map<String, String> _defaultCountryByLanguage = {
    'en': 'US',
    'hi': 'IN',
    'ar': 'AE',
    'pt': 'PT',
    'he': 'IL',
    'ru': 'RU',
  };

  static String defaultCountryForLanguage(String code) {
    return _defaultCountryByLanguage[code.trim().toLowerCase()] ?? 'US';
  }

  /// Lowercases and trims a language code, falling back to [defaultLanguageCode]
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

  // ---------------------------------------------------------------------
  // Runtime/session state (mutated during app usage, not remote config)
  // ---------------------------------------------------------------------
  static String userLoginType = "";

  static String bookingId = "";
  static RxString transactionId = "".obs;
  static RxString paymentMode = "".obs;

  static String socketId = "";

  // ---------------------------------------------------------------------
  // Content page URLs (about us, terms, privacy, contact)
  // ---------------------------------------------------------------------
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

  // ---------------------------------------------------------------------
  // Remote app config (populated from the backend settings/config API)
  // ---------------------------------------------------------------------
  String appName = "eTaxi Driver";
  String androidAppVersion = "";
  String iosAppVersion = "";
  bool androidForceUpdate = false;
  bool iosForceUpdate = false;
  String supportEmail = "";
  String supportPhone = "";
  bool maintenanceMode = false;
  String countryCode = "IN";
  bool demoMode = false;

  /// `firebase` | `msg91` | `whatsapp`
  String otpProvider = "firebase";

  /// Login methods enabled in admin (`/settings`); all on until loaded.
  bool mobileAuthEnabled = true;
  bool emailAuthEnabled = true;
  bool googleAuthEnabled = true;
  bool appleAuthEnabled = true;
  String local = "en_IN";
  String currency = "INR";
  String currencySymbol = "";
  String androidLink = "";
  String iosLink = "";
  String appStoreId = "";

  // ---------------------------------------------------------------------
  // Theming
  // ---------------------------------------------------------------------
  String appPrimaryColor = "";

  // ---------------------------------------------------------------------
  // Pusher (real-time socket) config
  // ---------------------------------------------------------------------
  String pusherAppId = "";
  String pusherKey = "";
  String pusherCluster = "";
  String pusherHost = "";
  int pusherPort = 0;
  String pusherScheme = "";

  /// Builds the Pusher websocket URL from the configured host/cluster,
  /// deriving the `ws`/`wss` scheme from [pusherScheme].
  String get pusherWebsocketUrl {
    if (pusherKey.isEmpty) return '';

    final scheme = pusherScheme.isEmpty ? 'https' : pusherScheme;
    final wsScheme = scheme.toLowerCase() == 'http' ? 'ws' : 'wss';
    final String wsHost;
    if (pusherHost.isNotEmpty) {
      wsHost = pusherHost.replaceFirst('api-', 'ws-');
    } else if (pusherCluster.isNotEmpty) {
      wsHost = 'ws-$pusherCluster.pusher.com';
    } else {
      return '';
    }

    return '$wsScheme://$wsHost/app/$pusherKey';
  }
}
