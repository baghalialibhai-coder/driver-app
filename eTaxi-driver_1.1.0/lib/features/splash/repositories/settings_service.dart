import 'dart:convert';

import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/api/responce_handler.dart';
import 'package:e_taxi/features/splash/models/app_language_model.dart';
import 'package:e_taxi/features/splash/models/settings_model.dart';
import 'package:e_taxi/core/constants/api_constants.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:http/http.dart' as http;

class SettingsService {
  static Future<SettingsModel?> getSettings() async {
    try {
      final response = await Api().get(ApiConstants.setting);
      await ResponseHandler.checkResponseError(
        response,
        showException: false,
      );

      return SettingsModel.fromJson(jsonDecode(response.body));
    } catch (e, st) {
      LogUtils.printError('Settings API error: $e, $st');
      return null;
    }
  }


  static Future<AppLanguageModel?> getAppLanguage(
    String code, {
    String? fallbackFileUrl,
    bool preferAuthEndpoint = false,
    bool requireAuth = false,
    bool forceNetwork = false,
    int remoteUpdatedAt = 0,
  }) async {
    final cached = AppPreference.getCachedAppLanguage(code);
    final localUpdatedAt = AppPreference.getCachedLanguageUpdatedAt(code);
    final token = AppPreference.getString(AppPreference.userToken);
    final mustSendToken = requireAuth || preferAuthEndpoint;

    final cacheSchemaOk =
        AppPreference.getAppLanguageCacheSchema() >=
        AppPreference.appLanguageCacheSchema;

    final cacheValid = !forceNetwork &&
        cached.isNotEmpty &&
        remoteUpdatedAt > 0 &&
        localUpdatedAt == remoteUpdatedAt &&
        cacheSchemaOk;

    LogUtils.printAction(
      '[LANG] getAppLanguage start code=$code '
      'requireAuth=$mustSendToken forceNetwork=$forceNetwork '
      'hasToken=${token.isNotEmpty} '
      'remoteUpdatedAt=$remoteUpdatedAt localUpdatedAt=$localUpdatedAt '
      'cachedKeys=${cached.length} cacheValid=$cacheValid',
    );

    if (cacheValid) {
      LogUtils.printSuccess(
        '[LANG] CACHE HIT — updated_at=$remoteUpdatedAt '
        'keys=${cached.length} (skip download)',
      );
      return AppLanguageModel(
        success: true,
        code: code,
        countryCode: '',
        isRtl: false,
        translations: cached,
        fileUrl: null,
      );
    }

    if (mustSendToken && token.isEmpty) {
      LogUtils.printError(
        '[LANG] ISSUE: /app-language?code=$code needs token on language select',
      );
    }

    LogUtils.printAction(
      '[LANG] calling GET /app-language?code=$code '
      'with Bearer token=${token.isNotEmpty} '
      '(forceNetwork=$forceNetwork remote=$remoteUpdatedAt '
      'local=$localUpdatedAt keys=${cached.length})',
    );

    final appLanguageResult = await _fetchLanguageFromEndpoint(
      endpoint: ApiConstants.appLanguage,
      code: code,
      label: 'app-language',
      remoteUpdatedAt: remoteUpdatedAt,
    );
    if (appLanguageResult != null) return appLanguageResult;

    final fileUrl = fallbackFileUrl?.trim() ?? '';
    if (fileUrl.startsWith('http')) {
      LogUtils.printAction('[LANG] trying settings fileUrl fallback: $fileUrl');
      try {
        final translations = await _downloadLanguageFile(fileUrl);
        LogUtils.printAction(
          '[LANG] fileUrl keys=${translations.length} '
          'sample=${_sampleEntries(translations)}',
        );
        if (translations.isNotEmpty) {
          await _persistLanguageCache(
            code: code,
            translations: translations,
            remoteUpdatedAt: remoteUpdatedAt,
          );
          LogUtils.printSuccess(
            '[LANG] SUCCESS from settings fileUrl — ${translations.length} keys',
          );
          return AppLanguageModel(
            success: true,
            code: code,
            countryCode: '',
            isRtl: false,
            translations: translations,
            fileUrl: fileUrl,
          );
        }
        LogUtils.printError('[LANG] ISSUE: fileUrl downloaded but 0 keys');
      } catch (e, st) {
        LogUtils.printError('[LANG] ISSUE: fileUrl fallback failed → $e, $st');
      }
    } else {
      LogUtils.printError(
        '[LANG] ISSUE: no valid settings fileUrl for code=$code '
        '(got: "${fallbackFileUrl ?? ""}")',
      );
    }

    if (cached.isNotEmpty) {
      LogUtils.printAction(
        '[LANG] using STALE CACHE fallback — ${cached.length} keys '
        'sample=${_sampleEntries(cached)}',
      );
      return AppLanguageModel(
        success: true,
        code: code,
        countryCode: '',
        isRtl: false,
        translations: cached,
        fileUrl: null,
      );
    }

    LogUtils.printError(
      '[LANG] ISSUE: no translations from API, fileUrl, or cache for code=$code',
    );
    return null;
  }

  static Future<AppLanguageModel?> _fetchLanguageFromEndpoint({
    required String endpoint,
    required String code,
    required String label,
    required int remoteUpdatedAt,
  }) async {
    try {
      final response = await Api().get(
        endpoint,
        queryData: {'code': code},
      );
      final bodyPreview = response.body.length > 180
          ? '${response.body.substring(0, 180)}...'
          : response.body;
      LogUtils.printAction(
        '[LANG] /$label status=${response.statusCode} bodyPreview=$bodyPreview',
      );

      await ResponseHandler.checkResponseError(
        response,
        showException: false,
      );

      final decoded = jsonDecode(response.body);
      if (decoded is! Map) {
        throw const FormatException('App language response is not a JSON object');
      }

      final model = AppLanguageModel.fromJson(
        Map<String, dynamic>.from(decoded),
      );

      Map<String, String> translations = {};
      String source = 'empty';
      if (model.translations.isNotEmpty) {
        translations = model.translations;
        source = '${label}_inline';
      } else {
        final fileUrl = model.fileUrl;
        if (fileUrl != null && fileUrl.startsWith('http')) {
          LogUtils.printAction('[LANG] /$label has fileUrl, downloading: $fileUrl');
          translations = await _downloadLanguageFile(fileUrl);
          source = '${label}_fileUrl';
        } else if (decoded['data'] is String &&
            decoded['data'].toString().startsWith('http')) {
          final url = decoded['data'].toString();
          LogUtils.printAction('[LANG] /$label data is URL, downloading: $url');
          translations = await _downloadLanguageFile(url);
          source = '${label}_data_url';
        } else {
          LogUtils.printError(
            '[LANG] ISSUE: /$label OK but no translations & no fileUrl',
          );
        }
      }

      LogUtils.printAction(
        '[LANG] /$label parsed source=$source keys=${translations.length} '
        'sample=${_sampleEntries(translations)}',
      );

      if (translations.isNotEmpty) {
        await _persistLanguageCache(
          code: code,
          translations: translations,
          remoteUpdatedAt: remoteUpdatedAt,
        );
        LogUtils.printSuccess(
          '[LANG] SUCCESS from $source — ${translations.length} keys cached '
          'updatedAt=$remoteUpdatedAt',
        );
        return AppLanguageModel(
          success: model.success,
          code: model.code.isNotEmpty ? model.code : code,
          countryCode: model.countryCode,
          isRtl: model.isRtl,
          translations: translations,
          fileUrl: model.fileUrl,
        );
      }
    } catch (e, st) {
      LogUtils.printError('[LANG] ISSUE: /$label failed → $e');
      LogUtils.printError('[LANG] stack: $st');
    }
    return null;
  }

  static Future<void> _persistLanguageCache({
    required String code,
    required Map<String, String> translations,
    required int remoteUpdatedAt,
  }) async {
    await AppPreference.setCachedAppLanguage(code, translations);
    if (remoteUpdatedAt > 0) {
      await AppPreference.setCachedLanguageUpdatedAt(code, remoteUpdatedAt);
    }
    await AppPreference.setAppLanguageCacheSchema(
      AppPreference.appLanguageCacheSchema,
    );
  }

  static String _sampleEntries(Map<String, String> map, {int count = 3}) {
    if (map.isEmpty) return '{}';
    final entries =
        map.entries.take(count).map((e) => '"${e.key}":"${e.value}"');
    return '{${entries.join(', ')}}';
  }

  static Future<Map<String, String>> _downloadLanguageFile(String url) async {
    try {
      final response = await http.get(Uri.parse(url));
      LogUtils.printAction(
        '[LANG] download file status=${response.statusCode} url=$url',
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        LogUtils.printError(
          '[LANG] ISSUE: file download bad status ${response.statusCode}',
        );
        return {};
      }
      final body = response.body.trimLeft();
      if (body.startsWith('<!DOCTYPE') || body.startsWith('<html')) {
        LogUtils.printError('[LANG] ISSUE: language file URL returned HTML: $url');
        return {};
      }
      final decoded = jsonDecode(response.body);
      final map = AppLanguageModel.fromFileJson(decoded);
      LogUtils.printAction('[LANG] file JSON parsed keys=${map.length}');
      return map;
    } catch (e, st) {
      LogUtils.printError('[LANG] ISSUE: language file download error: $e, $st');
      return {};
    }
  }
}
