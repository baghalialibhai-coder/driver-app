import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

class Languages extends Translations {
  static final Map<String, Map<String, String>> _keys = {
    'en_US': {},
    'hi_IN': {},
    'ar_AE': {},
  };

  @override
  Map<String, Map<String, String>> get keys => _keys;

  static String localeKey(String code, {String? countryCode}) {
    final normalizedCode = Constants.normalizeLanguageCode(code);
    final country = Constants.resolveCountryCode(
      normalizedCode,
      countryCode: countryCode,
    );
    return '${normalizedCode}_$country';
  }

  static void applyTranslations(
    String code, {
    String? countryCode,
    required Map<String, String> translations,
  }) {
    if (translations.isEmpty) {
      LogUtils.printError(
        '[LANG] ISSUE: applyTranslations called with empty map',
      );
      return;
    }

    final normalizedCode = Constants.normalizeLanguageCode(code);
    final fullKey = localeKey(normalizedCode, countryCode: countryCode);
    final copy = <String, String>{};
    for (final entry in translations.entries) {
      final k = entry.key;
      final v = entry.value;
      copy[k] = v;
      if (k.isNotEmpty) {
        final lowerFirst = '${k[0].toLowerCase()}${k.substring(1)}';
        final upperFirst = '${k[0].toUpperCase()}${k.substring(1)}';
        copy.putIfAbsent(lowerFirst, () => v);
        copy.putIfAbsent(upperFirst, () => v);
      }
      if (k.contains('_')) {
        final camel = _snakeToCamel(k);
        if (camel.isNotEmpty) {
          copy.putIfAbsent(camel, () => v);
        }
      }
    }

    _keys[fullKey] = copy;
    _keys[normalizedCode] = copy;
    Get.appendTranslations({fullKey: copy, normalizedCode: copy});

    if (kDebugMode) {
      final welcomeKey = AppString.welcome;
      final languageKey = AppString.language;
      final aboutKey = AppString.aboutUs;
      final hasWelcomeKey = copy.containsKey(welcomeKey);
      final hasLanguageKey = copy.containsKey(languageKey);
      final hasAboutKey = copy.containsKey(aboutKey);
      final sampleKeys = copy.keys.take(5).toList();

      LogUtils.printSuccess(
        '[LANG] applyTranslations locale=$fullKey (+$normalizedCode) '
        'keys=${copy.length} Get.locale=${Get.locale}',
      );
      LogUtils.printAction('[LANG] sample backend keys=$sampleKeys');
      LogUtils.printAction(
        '[LANG] key-match check: "$welcomeKey"=$hasWelcomeKey '
        '"$languageKey"=$hasLanguageKey "$aboutKey"=$hasAboutKey '
        '"amount"=${copy.containsKey("amount")} '
        '"Amount"=${copy.containsKey("Amount")}',
      );

      if (!hasWelcomeKey && !hasLanguageKey && !hasAboutKey) {
        LogUtils.printError(
          '[LANG] ISSUE: backend keys still mismatch AppString. '
          'Expected "$welcomeKey" / "$aboutKey", got $sampleKeys',
        );
      } else {
        LogUtils.printSuccess(
          '[LANG] key-match OK — AppString camelCase aligns with backend',
        );
      }
    }
  }

  static String _snakeToCamel(String key) {
    final parts = key.split('_').where((p) => p.isNotEmpty).toList();
    if (parts.length < 2) return key;
    final first = parts.first.toLowerCase();
    final rest = parts.skip(1).map((p) {
      final lower = p.toLowerCase();
      return '${lower[0].toUpperCase()}${lower.substring(1)}';
    }).join();
    return '$first$rest';
  }
}
