import 'package:e_taxi/core/localization/localization.dart';
import 'package:e_taxi/features/splash/models/settings_model.dart';
import 'package:e_taxi/features/splash/repositories/settings_service.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/api/common_api_caller.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:get/get.dart';

class SettingsController extends GetxController with LoadingApiMixin {
  /// Returns the single app-wide [SettingsController], registering it as a
  /// permanent singleton on first access. Use this instead of repeating the
  /// `Get.isRegistered ? Get.find : Get.put` dance at every call site.
  static SettingsController get to => Get.isRegistered<SettingsController>()
      ? Get.find<SettingsController>()
      : Get.put(SettingsController(), permanent: true);

  Rxn<SettingsModel> settingsModel = Rxn<SettingsModel>();
  RxList<LanguageModel> languages = <LanguageModel>[].obs;
  RxString selectedLanguageCode = ''.obs;
  RxBool loading = false.obs;
  RxBool changingLanguage = false.obs;

  @override
  void onInit() {
    super.onInit();
    selectedLanguageCode.value = AppPreference.getLanguageCodeOrNull() ?? '';
  }

  Future<SettingsModel?> fetchAndApply() async {
    SettingsModel? result;

    await processApi(
      () => SettingsService.getSettings(),
      loading: (value) => loading.value = value,
      result: (data) {
        if (data != null) {
          settingsModel.value = data;
          languages.assignAll(data.data.languages);
          _applyToConstants(data.data);
          _ensureSelectedLanguage();
          result = data;
        }
      },
      error: (error, stack) {
        LogUtils.printError('Settings fetch error: $error, $stack');
      },
    );

    final code = selectedLanguageCode.value.isNotEmpty
        ? selectedLanguageCode.value
        : (adminDefaultLanguage?.code ?? Constants.defaultLanguageCode);
    final matched = _matchLanguage(code);
    await loadAppLanguage(
      code,
      countryCode: matched?.countryCode,
      fileUrl: matched?.fileUrl,
      updatedAt: matched?.updatedAt ?? 0,
    );

    return result;
  }

  LanguageModel? get adminDefaultLanguage {
    if (languages.isEmpty) return null;
    return languages.firstWhereOrNull((e) => e.isDefault) ?? languages.first;
  }

  LanguageModel? _matchLanguage(String code) {
    final normalized = code.trim().toLowerCase();
    return languages.firstWhereOrNull(
      (e) => e.code.toLowerCase() == normalized,
    );
  }

  Future<void> resetToAdminDefaultLanguage() async {
    await AppPreference.clearLanguagePreference();
    selectedLanguageCode.value = '';

    if (languages.isEmpty) {
      await fetchAndApply();
      return;
    }

    final defaultLang = adminDefaultLanguage;
    if (defaultLang == null || defaultLang.code.isEmpty) {
      LogUtils.printError(
        '[LANG] ISSUE: no admin default language after logout',
      );
      return;
    }

    selectedLanguageCode.value = defaultLang.code;
    LogUtils.printAction(
      '[LANG] resetToAdminDefaultLanguage → ${defaultLang.code} '
      '(get-app-language, pref cleared)',
    );

    final loaded = await loadAppLanguage(
      defaultLang.code,
      countryCode: defaultLang.countryCode,
      fileUrl: defaultLang.fileUrl,
      updatedAt: defaultLang.updatedAt,
    );
    // loadAppLanguage() already switches the locale and rebuilds on success;
    // only fall back to a locale-only switch when translations failed to load.
    if (!loaded) {
      Utils.updateLanguageByCode(
        defaultLang.code,
        countryCode: defaultLang.countryCode,
      );
      Get.forceAppUpdate();
    }
  }

  /// Fetches translations for [code] and, on success, applies them via
  /// [Languages.applyTranslations] and switches [Get]'s locale. Shared by
  /// [loadAppLanguage] and [changeLanguage], which differ only in fetch
  /// options (auth/cache) and the side effects they run around this core.
  ///
  /// Returns the code that was actually applied (which may differ in casing
  /// from [code] if the backend echoes it back), or `null` on failure.
  Future<String?> _fetchAndApplyLanguage(
    String code, {
    String? countryCode,
    String? fileUrl,
    int updatedAt = 0,
    bool preferAuthEndpoint = false,
    bool requireAuth = false,
    bool forceNetwork = false,
  }) async {
    final data = await SettingsService.getAppLanguage(
      code,
      fallbackFileUrl: fileUrl,
      preferAuthEndpoint: preferAuthEndpoint,
      requireAuth: requireAuth,
      forceNetwork: forceNetwork,
      remoteUpdatedAt: updatedAt,
    );
    if (data == null || data.translations.isEmpty) return null;

    final appliedCode = data.code.isNotEmpty ? data.code : code;
    final appliedCountry = data.countryCode.isNotEmpty
        ? data.countryCode
        : countryCode;
    Languages.applyTranslations(
      appliedCode,
      countryCode: appliedCountry,
      translations: data.translations,
    );
    Utils.updateLanguageByCode(appliedCode, countryCode: appliedCountry);
    return appliedCode;
  }

  Future<bool> loadAppLanguage(
    String code, {
    String? countryCode,
    String? fileUrl,
    int updatedAt = 0,
  }) async {
    if (code.isEmpty) {
      LogUtils.printError(
        '[LANG] ISSUE: loadAppLanguage called with empty code',
      );
      return false;
    }

    final isLoggedIn = AppPreference.getString(
      AppPreference.userToken,
    ).isNotEmpty;
    final needsLookup = fileUrl == null || updatedAt <= 0;
    final matched = needsLookup ? _matchLanguage(code) : null;
    final resolvedFileUrl = fileUrl ?? matched?.fileUrl;
    final resolvedUpdatedAt = updatedAt > 0
        ? updatedAt
        : (matched?.updatedAt ?? 0);
    LogUtils.printAction(
      '[LANG] loadAppLanguage code=$code country=$countryCode '
      'fileUrl=${resolvedFileUrl ?? "(none)"} updatedAt=$resolvedUpdatedAt '
      'loggedIn=$isLoggedIn',
    );

    String? appliedCode;
    try {
      appliedCode = await _fetchAndApplyLanguage(
        code,
        countryCode: countryCode,
        fileUrl: resolvedFileUrl,
        updatedAt: resolvedUpdatedAt,
        preferAuthEndpoint: isLoggedIn,
      );
      if (appliedCode == null) {
        LogUtils.printError(
          '[LANG] ISSUE: loadAppLanguage got null/empty for code=$code',
        );
      }
    } catch (error, stack) {
      LogUtils.printError(
        '[LANG] ISSUE: loadAppLanguage error → $error, $stack',
      );
      appliedCode = null;
    }

    final success = appliedCode != null;
    if (success) {
      Get.forceAppUpdate();
      _logTrProbe(appliedCode);
    }

    LogUtils.printAction('[LANG] loadAppLanguage done success=$success');
    return success;
  }

  Future<bool> changeLanguage(LanguageModel language) async {
    if (language.code.isEmpty) return false;
    if (changingLanguage.value) return false;

    final code = language.code.trim();
    final isLoggedIn = AppPreference.getString(
      AppPreference.userToken,
    ).isNotEmpty;

    if (selectedLanguageCode.value.toLowerCase() == code.toLowerCase()) {
      await AppPreference.setLanguage(code);
      LogUtils.printAction(
        '[LANG] changeLanguage skipped (same code) but preference re-saved=$code',
      );
      return true;
    }

    LogUtils.printAction(
      '[LANG] changeLanguage → $code '
      'fileUrl=${language.fileUrl.isEmpty ? "(empty)" : language.fileUrl} '
      'updatedAt=${language.updatedAt} loggedIn=$isLoggedIn '
      'api=/app-language?code=$code (Bearer token required)',
    );

    String? appliedCode;
    changingLanguage.value = true;
    try {
      appliedCode = await _fetchAndApplyLanguage(
        code,
        countryCode: language.countryCode,
        fileUrl: language.fileUrl,
        updatedAt: language.updatedAt,
        requireAuth: true,
        forceNetwork: true,
      );
      if (appliedCode != null) {
        await AppPreference.setLanguage(code);
        final index = languages.indexWhere(
          (e) => e.code.toLowerCase() == code.toLowerCase(),
        );
        if (index >= 0) {
          await AppPreference.setInt(AppPreference.languageIndex, index);
        }

        selectedLanguageCode.value = code;
        LogUtils.printAction(
          '[LANG] preference SAVED code=$code '
          'verify=${AppPreference.getLanguageCodeOrNull()}',
        );
      } else {
        LogUtils.printError(
          '[LANG] ISSUE: changeLanguage empty translations code=$code',
        );
      }
    } catch (error, stack) {
      LogUtils.printError(
        '[LANG] ISSUE: changeLanguage error → $error, $stack',
      );
      appliedCode = null;
    } finally {
      changingLanguage.value = false;
    }

    final success = appliedCode != null;

    Get.forceAppUpdate();
    _logTrProbe(code);
    LogUtils.printAction(
      '[LANG] changeLanguage done success=$success '
      'saved=${AppPreference.getLanguageCodeOrNull()} '
      'Get.locale=${Get.locale}',
    );
    return success;
  }

  void _logTrProbe(String code) {
    final welcome = AppString.welcome.tr;
    final language = AppString.language.tr;
    final passengerLeft = AppString.passengerLeftIteam.tr;
    final translated =
        welcome != AppString.welcome || language != AppString.language;
    if (translated) {
      LogUtils.printSuccess(
        '[LANG] .tr PROBE OK code=$code '
        'Welcome→"$welcome" Language→"$language" '
        'passengerLeftIteam→"$passengerLeft"',
      );
    } else {
      LogUtils.printError(
        '[LANG] ISSUE: .tr still English after apply. '
        'Welcome→"$welcome" Language→"$language" '
        'passengerLeftIteam→"$passengerLeft" '
        'locale=${Get.locale} — backend keys likely mismatch AppString.',
      );
    }
    if (passengerLeft == AppString.passengerLeftIteam) {
      LogUtils.printError(
        '[LANG] ISSUE: passengerLeftIteam missing in applied translations '
        '(showing raw key). locale=${Get.locale}',
      );
    }
  }

  Future<void> loadLanguageAfterAuth() async {
    final code = selectedLanguageCode.value.isNotEmpty
        ? selectedLanguageCode.value
        : (AppPreference.getLanguageCodeOrNull() ??
              adminDefaultLanguage?.code ??
              Constants.defaultLanguageCode);
    final matched = _matchLanguage(code);
    await loadAppLanguage(
      code,
      countryCode: matched?.countryCode,
      fileUrl: matched?.fileUrl,
      updatedAt: matched?.updatedAt ?? 0,
    );
  }

  void _ensureSelectedLanguage() {
    if (languages.isEmpty) return;

    final isLoggedIn = AppPreference.getString(
      AppPreference.userToken,
    ).isNotEmpty;
    final savedCode = AppPreference.getLanguageCodeOrNull();

    if (isLoggedIn && savedCode != null && savedCode.isNotEmpty) {
      final matched = _matchLanguage(savedCode);
      selectedLanguageCode.value = matched?.code ?? savedCode;
      LogUtils.printAction(
        '[LANG] restore saved language=${selectedLanguageCode.value} '
        '(logged in, matched=${matched != null})',
      );
      return;
    }

    final defaultLang = adminDefaultLanguage;
    selectedLanguageCode.value = defaultLang?.code ?? languages.first.code;
    LogUtils.printAction(
      '[LANG] using admin default language=${selectedLanguageCode.value} '
      '(loggedIn=$isLoggedIn saved=${savedCode ?? "(none)"})',
    );
  }

  void _applyToConstants(SettingsModelData settings) {
    final appConstants = Constants();

    if (settings.appName.isNotEmpty) {
      appConstants.appName = settings.appName;
    }
    appConstants.androidAppVersion = settings.androidAppVersion;
    appConstants.iosAppVersion = settings.iosAppVersion;
    appConstants.androidForceUpdate = settings.androidForceUpdate;
    appConstants.iosForceUpdate = settings.iosForceUpdate;
    appConstants.supportEmail = settings.supportEmail;
    appConstants.supportPhone = settings.supportPhone;
    appConstants.maintenanceMode = settings.maintenanceMode;
    appConstants.countryCode = settings.countryCode;
    appConstants.demoMode = settings.demoMode;
    appConstants.otpProvider = settings.otpProvider;
    AppPreference.setString(AppPreference.otpProvider, settings.otpProvider);
    appConstants.mobileAuthEnabled = settings.mobileAuthEnabled;
    appConstants.emailAuthEnabled = settings.emailAuthEnabled;
    appConstants.googleAuthEnabled = settings.googleAuthEnabled;
    appConstants.appleAuthEnabled = settings.appleAuthEnabled;

    if (settings.appstoreId.isNotEmpty) {
      appConstants.appStoreId = settings.appstoreId;
    }
    if (settings.appleShareLink.isNotEmpty) {
      appConstants.iosLink = settings.appleShareLink;
    }
    if (settings.androidShareLink.isNotEmpty) {
      appConstants.androidLink = settings.androidShareLink;
    }
    if (settings.currency.isNotEmpty) {
      appConstants.currency = settings.currency;
    }
    if (settings.currencySymbol.isNotEmpty) {
      appConstants.currencySymbol = settings.currencySymbol;
    }

    if (settings.appPrimaryColor.isNotEmpty) {
      appConstants.appPrimaryColor = settings.appPrimaryColor;
      AppPreference.setString(
        AppPreference.appPrimaryColor,
        settings.appPrimaryColor,
      );
      final applied = AppColors.applyPrimaryColor(settings.appPrimaryColor);
      if (applied && Get.context != null) {
        Get.forceAppUpdate();
      }
    }

    final pusher = settings.pusher;
    if (pusher != null) {
      if (pusher.appId.isNotEmpty) {
        appConstants.pusherAppId = pusher.appId;
      }
      if (pusher.key.isNotEmpty) {
        appConstants.pusherKey = pusher.key;
      }
      if (pusher.cluster.isNotEmpty) {
        appConstants.pusherCluster = pusher.cluster;
      }
      if (pusher.host.isNotEmpty) {
        appConstants.pusherHost = pusher.host;
      }
      if (pusher.port > 0) {
        appConstants.pusherPort = pusher.port;
      }
      if (pusher.scheme.isNotEmpty) {
        appConstants.pusherScheme = pusher.scheme;
      }
    }
  }
}
