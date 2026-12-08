import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:get/get.dart';

import 'package:e_taxi/features/splash/models/language_model.dart';
import 'package:e_taxi/features/splash/models/settings_model.dart';
import 'package:e_taxi/features/splash/repositories/settings_service.dart';

class SettingsController extends GetxController with LoadingMixin {
  /// Returns the single app-wide [SettingsController], registering it as a
  /// permanent singleton on first access. Use this instead of repeating the
  /// `Get.isRegistered ? Get.find : Get.put` dance at every call site.
  static SettingsController get to => Get.isRegistered<SettingsController>()
      ? Get.find<SettingsController>()
      : Get.put(SettingsController(), permanent: true);

  final RxList<LanguageModel> languages = <LanguageModel>[].obs;
  final RxString selectedLanguageCode = ''.obs;
  final RxBool isLoadingLanguages = false.obs;

  SettingsModelData? settingsData;

  @override
  void onInit() {
    super.onInit();
    selectedLanguageCode.value = AppPreference.getLanguage();
  }

  /// The single canonical "restore the app's language at startup" flow —
  /// used by the splash screen and reused (rather than reimplemented) by
  /// any other screen that needs the same thing.
  Future<void> fetchAndApply() async {
    isLoadingLanguages.value = true;
    final savedCode = AppPreference.getLanguage().trim();
    final hasSavedPreference = AppPreference.hasLanguagePreference();

    try {
      final model = await SettingsService.getSettings();
      settingsData = model.data;
      SettingsService.applyToAppConstant(model.data);

      final active = model.data.activeLanguages;
      languages.assignAll(active);

      LanguageModel? selected;
      if (hasSavedPreference && savedCode.isNotEmpty) {
        selected = _matchLanguage(active, savedCode);
      }
      selected ??= model.data.defaultLanguage;

      final code = (selected != null && selected.code.isNotEmpty)
          ? selected.code
          : (savedCode.isNotEmpty ? savedCode : Constants.defaultLanguageCode);

      selectedLanguageCode.value = code;
      // Sync API language code only — don't mark as user choice.
      await loadAppLanguage(
        code,
        countryCode: selected?.countryCode,
        fileUrl: selected?.fileUrl,
        updatedAt: selected?.updatedAt ?? 0,
        persistPreference: true,
      );
    } catch (e, st) {
      LogUtils.printError('SettingsController.fetchAndApply::$e, $st');
      // Settings API unreachable (e.g. first launch offline) — fall back to
      // whatever's cached for the saved language, or retry once for the
      // backend default.
      if (hasSavedPreference && savedCode.isNotEmpty) {
        await loadAppLanguage(savedCode, persistPreference: true);
      } else {
        await SettingsService.applyDefaultLanguageFromSettings();
      }
    } finally {
      isLoadingLanguages.value = false;
    }
  }

  LanguageModel? _matchLanguage(List<LanguageModel> list, String code) {
    for (final language in list) {
      if (language.code == code) return language;
    }
    return null;
  }

  Future<void> loadAppLanguage(
    String code, {
    String? countryCode,
    String? fileUrl,
    int updatedAt = 0,
    bool persistPreference = false,
  }) {
    return SettingsService.fetchAndApplyLanguage(
      code,
      countryCode: countryCode,
      fileUrl: fileUrl,
      updatedAt: updatedAt,
      persistPreference: persistPreference,
    );
  }

  /// Called right after a successful login/registration so a freshly
  /// authenticated session picks up the user's saved language preference,
  /// or the backend's admin default if none was ever chosen.
  Future<void> loadLanguageAfterAuth() async {
    final savedCode = AppPreference.getLanguage().trim();
    if (AppPreference.hasLanguagePreference() && savedCode.isNotEmpty) {
      await loadAppLanguage(savedCode, persistPreference: true);
    } else {
      await SettingsService.applyDefaultLanguageFromSettings();
    }
  }

  Future<void> changeLanguage(LanguageModel language) async {
    final code = language.code.trim();
    if (code.isEmpty) return;

    handleLoading(true);
    try {
      await AppPreference.setLanguageUserSelected(code);
      selectedLanguageCode.value = code;

      // fetchAndApplyLanguage never throws and always leaves the locale in
      // a valid state (real translations, or a locale-only fallback), so
      // there's nothing further to catch here.
      await SettingsService.fetchAndApplyLanguage(
        code,
        countryCode: language.countryCode,
        fileUrl: language.fileUrl,
        updatedAt: language.updatedAt,
        forceDownload: true,
      );
      update();
    } finally {
      handleLoading(false);
    }
  }
}
