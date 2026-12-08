import 'package:e_taxi/core/constants/constants.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';


class AppTranslations extends Translations {
  /// Populated entirely at runtime by [applyTranslations] once the backend
  /// responds — nothing about which languages exist is hardcoded here.
  /// `.tr` simply returns the raw key for any locale not yet applied.
  static final Map<String, Map<String, String>> _keys = {};

  static final RxInt localeVersion = 0.obs;

  @override
  Map<String, Map<String, String>> get keys => _keys;

  static String localeKey(String code, String countryCode) {
    final language = Constants.normalizeLanguageCode(code);
    final country = Constants.resolveCountryCode(
      language,
      countryCode: countryCode,
    );
    return '${language}_$country';
  }

  /// Kept for callers outside this file; delegates to the single source of
  /// truth in [Constants.defaultCountryForLanguage].
  static String defaultCountryCodeFor(String code) =>
      Constants.defaultCountryForLanguage(code);

  static void applyTranslations(
    String code,
    String countryCode,
    Map<String, String> translations,
  ) {
    final language = Constants.normalizeLanguageCode(code);
    final country = Constants.resolveCountryCode(
      language,
      countryCode: countryCode,
    );
    final key = localeKey(language, country);
    final map = Map<String, String>.from(translations);

    _keys[key] = map;
    Get.addTranslations({key: map});

    Get.updateLocale(Locale(language, country));
    localeVersion.value++;
    Get.forceAppUpdate();
  }
}
