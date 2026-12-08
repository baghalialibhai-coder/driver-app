import 'dart:convert';

import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/localization/app_translations.dart';
import 'package:e_taxi/core/api/api_constants.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

import 'package:e_taxi/features/splash/controller/settings_controller.dart';
import 'package:e_taxi/features/splash/models/app_language_model.dart';
import 'package:e_taxi/features/splash/models/settings_model.dart';

class SettingsService {
  static Future<SettingsModel> getSettings() async {
    return SettingsModel.fromJson(
      await Api().getJson(
        ApiConstants.setting,
        queryData: {'code': AppPreference.getLanguage()},
      ),
    );
  }

  static Future<Map<String, String>> getAppLanguage(
    String code, {
    String? fallbackFileUrl,
    int updatedAt = 0,
    bool forceDownload = false,
  }) async {
    final cached = AppPreference.getCachedAppLanguage(code);
    final cachedUpdatedAt = AppPreference.getCachedAppLanguageUpdatedAt(code);
    final cacheSchemaOk =
        AppPreference.getLanguageCacheSchema() >=
        AppPreference.currentLanguageCacheSchema;

    if (!forceDownload &&
        cacheSchemaOk &&
        cached.isNotEmpty &&
        updatedAt > 0 &&
        cachedUpdatedAt == updatedAt) {
      LogUtils.printAction(
        'APP LANGUAGE CACHE HIT: $code updated_at=$updatedAt',
      );
      return cached;
    }

    final hasToken = AppPreference.getString(
      AppPreference.userToken,
    ).trim().isNotEmpty;

    try {
      final decoded = await Api().getJson(
        ApiConstants.appLanguage,
        queryData: {'code': code},
        includeAuthToken: hasToken,
        showException: false,
      );
      final model = AppLanguageModel.fromJson(decoded);

      Map<String, String> translations = {};
      if (model.translations.isNotEmpty) {
        translations = model.translations;
      } else {
        final fileUrl = model.fileUrl;
        if (fileUrl != null && fileUrl.isNotEmpty) {
          translations = await _downloadTranslationsFromUrl(fileUrl);
        } else if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          final data = map['data'];
          if (data is String && data.startsWith('http')) {
            translations = await _downloadTranslationsFromUrl(data);
          }
        }
      }

      if (translations.isNotEmpty) {
        await _cacheTranslations(code, translations, updatedAt);
        return translations;
      }
    } catch (e, st) {
      LogUtils.printError("APP LANGUAGE API ERROR:::$e, $st");
    }

    final fileUrl = fallbackFileUrl?.trim() ?? '';
    if (fileUrl.isNotEmpty) {
      try {
        final translations = await _downloadTranslationsFromUrl(fileUrl);
        if (translations.isNotEmpty) {
          await _cacheTranslations(code, translations, updatedAt);
          return translations;
        }
      } catch (e, st) {
        LogUtils.printError("APP LANGUAGE FILE ERROR:::$e, $st");
      }
    }

    return cached;
  }

  static Future<void> _cacheTranslations(
    String code,
    Map<String, String> translations,
    int updatedAt,
  ) async {
    await AppPreference.setCachedAppLanguage(code, translations);
    if (updatedAt > 0) {
      await AppPreference.setCachedAppLanguageUpdatedAt(code, updatedAt);
    }
    await AppPreference.setLanguageCacheSchema(
      AppPreference.currentLanguageCacheSchema,
    );
  }

  static Future<Map<String, String>> _downloadTranslationsFromUrl(
    String url,
  ) async {
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(
          'Failed to download language file: ${response.statusCode}',
        );
      }
      final decoded = jsonDecode(response.body);
      return AppLanguageModel.fromJson(decoded).translations;
    } catch (e, st) {
      LogUtils.printError("APP LANGUAGE FILE DOWNLOAD ERROR:::$e, $st");
      rethrow;
    }
  }

  /// Fetches translations for [code] and applies them via
  /// [AppTranslations.applyTranslations], or falls back to a locale-only
  /// switch (via [Utils.updateLanguageByCode]) when none were available.
  ///
  /// The single place every "load one language" call site (splash,
  /// dashboard, auth, the language picker) delegates its fetch → apply →
  /// fallback sequence to, so that logic exists in exactly one place.
  /// [getAppLanguage] never throws — it already falls back to a stale
  /// cache internally — so this doesn't need its own try/catch.
  ///
  /// Returns whether real translations were applied (`false` means the
  /// locale-only fallback ran instead).
  static Future<bool> fetchAndApplyLanguage(
    String code, {
    String? countryCode,
    String? fileUrl,
    int updatedAt = 0,
    bool forceDownload = false,
    bool persistPreference = false,
  }) async {
    final resolvedCountry = countryCode?.trim().isNotEmpty == true
        ? countryCode!.trim()
        : AppTranslations.defaultCountryCodeFor(code);

    final translations = await getAppLanguage(
      code,
      fallbackFileUrl: fileUrl,
      updatedAt: updatedAt,
      forceDownload: forceDownload,
    );

    final applied = translations.isNotEmpty;
    if (applied) {
      AppTranslations.applyTranslations(code, resolvedCountry, translations);
    } else {
      Utils.updateLanguageByCode(code, countryCode: resolvedCountry);
    }
    if (persistPreference) {
      await AppPreference.setLanguage(code);
    }
    return applied;
  }

  static Future<void> applyDefaultLanguageFromSettings() async {
    try {
      final model = await getSettings();
      applyToAppConstant(model.data);

      final defaultLang = model.data.defaultLanguage;
      final code = (defaultLang != null && defaultLang.code.isNotEmpty)
          ? defaultLang.code
          : Constants.defaultLanguageCode;
      final countryCode =
          (defaultLang != null && defaultLang.countryCode.isNotEmpty)
          ? defaultLang.countryCode
          : AppTranslations.defaultCountryCodeFor(code);

      await fetchAndApplyLanguage(
        code,
        countryCode: countryCode,
        fileUrl: defaultLang?.fileUrl,
        updatedAt: defaultLang?.updatedAt ?? 0,
        persistPreference: true,
      );
    } catch (e, st) {
      LogUtils.printError('DEFAULT LANGUAGE ERROR:::$e, $st');
      Utils.updateLanguageByCode(Constants.defaultLanguageCode);
    }
  }

  static Future<void> clearSessionAndResetLanguage() async {
    await AppPreference.clearSharedPreferences();
    await applyDefaultLanguageFromSettings();
  }

  static void applyToAppConstant(SettingsModelData settings) {
    final appConstant = AppConstant();

    final activeLanguages = settings.activeLanguages;
    if (activeLanguages.isNotEmpty) {
      // Single hub every language-fetching flow (splash, dashboard, auth,
      // profile, language picker) already runs through — keeps
      // SettingsController.languages (and the reactive supportedLocales
      // derived from it in main.dart) in sync regardless of entry point.
      SettingsController.to.languages.assignAll(activeLanguages);
    }

    if (settings.appName.isNotEmpty) {
      appConstant.appName = settings.appName;
    }

    appConstant.supportEmail = settings.supportEmail;
    appConstant.supportPhone = settings.supportPhone;
    appConstant.androidAppVersion = settings.androidAppVersion;
    appConstant.iosAppVersion = settings.iosAppVersion;
    appConstant.androidForceUpdate = settings.androidForceUpdate;
    appConstant.iosForceUpdate = settings.iosForceUpdate;
    appConstant.maintenanceMode = settings.maintenanceMode;
    appConstant.countryCode = settings.countryCode.isNotEmpty
        ? settings.countryCode
        : 'IN';
    appConstant.demoMode = settings.demoMode;
    LogUtils.printAction('SETTINGS demo_mode: ${settings.demoMode}');

    appConstant.otpProvider = settings.otpProvider;
    AppPreference.setString(AppPreference.otpProvider, settings.otpProvider);
    LogUtils.printAction('SETTINGS otpProvider: ${settings.otpProvider}');

    appConstant.mobileAuthEnabled = settings.mobileAuthEnabled;
    appConstant.emailAuthEnabled = settings.emailAuthEnabled;
    appConstant.googleAuthEnabled = settings.googleAuthEnabled;
    appConstant.appleAuthEnabled = settings.appleAuthEnabled;

    appConstant.currency = settings.currencyCode.isNotEmpty
        ? settings.currencyCode
        : 'INR';
    if (settings.currencySymbol.isNotEmpty) {
      appConstant.currencySymbol = settings.currencySymbol;
    }
    if (settings.currencyName.isNotEmpty) {
      appConstant.currencyName = settings.currencyName;
    }

    if (settings.appstoreId.isNotEmpty) {
      appConstant.appStoreId = settings.appstoreId;
    }
    if (settings.appleShareLink.isNotEmpty) {
      appConstant.iosLink = settings.appleShareLink;
    }
    if (settings.androidShareLink.isNotEmpty) {
      appConstant.androidLink = settings.androidShareLink;
    }

    if (settings.appPrimaryColor.isNotEmpty) {
      if (appConstant.applyPrimaryColor(settings.appPrimaryColor)) {
        AppPreference.setString(
          AppPreference.appPrimaryColor,
          settings.appPrimaryColor,
        );
        LogUtils.printAction(
          'SETTINGS appPrimaryColor: ${settings.appPrimaryColor}',
        );
      }
    }

    if (settings.pusher.isValid) {
      appConstant.pusher = settings.pusher;
      AppPreference.setString(
        AppPreference.pusherSettings,
        jsonEncode(settings.pusher.toJson()),
      );
      LogUtils.printAction('SETTINGS pusher: ${settings.pusher.websocketUrl}');
    }
  }

  static void restoreCachedBranding() {
    final hex = AppPreference.getString(AppPreference.appPrimaryColor);
    if (hex.isNotEmpty) {
      AppConstant().applyPrimaryColor(hex);
    }

    final cachedOtpProvider = AppPreference.getString(
      AppPreference.otpProvider,
    ).trim().toLowerCase();
    if (cachedOtpProvider == 'msg91' ||
        cachedOtpProvider == 'whatsapp' ||
        cachedOtpProvider == 'firebase') {
      AppConstant().otpProvider = cachedOtpProvider;
    }

    final rawPusher = AppPreference.getString(AppPreference.pusherSettings);
    if (rawPusher.isEmpty) return;
    try {
      final decoded = jsonDecode(rawPusher);
      if (decoded is Map) {
        final pusher = PusherSettings.fromJson(
          Map<String, dynamic>.from(decoded),
        );
        if (pusher.isValid) {
          AppConstant().pusher = pusher;
        }
      }
    } catch (e, st) {
      LogUtils.printError('PUSHER CACHE RESTORE ERROR:::$e, $st');
    }
  }
}
