import 'dart:convert';

class AppLanguageModel {
  final Map<String, String> translations;
  final String? fileUrl;

  AppLanguageModel({
    required this.translations,
    this.fileUrl,
  });

  factory AppLanguageModel.fromJson(dynamic json) {
    if (json == null) {
      return AppLanguageModel(translations: {});
    }

    if (json is Map) {
      final map = Map<String, dynamic>.from(json);
      final data = map['data'];

      if (data is String) {
        final decoded = _tryDecodeMap(data);
        if (decoded != null) {
          return AppLanguageModel.fromJson({'data': decoded});
        }
      }

      if (data is Map) {
        final dataMap = Map<String, dynamic>.from(data);
        final parsed = _extractTranslations(dataMap);
        final fileUrl = _extractFileUrl(dataMap) ?? _extractFileUrl(map);
        return AppLanguageModel(translations: parsed, fileUrl: fileUrl);
      }

      final parsed = _extractTranslations(map);
      final fileUrl = _extractFileUrl(map);
      return AppLanguageModel(translations: parsed, fileUrl: fileUrl);
    }

    if (json is String) {
      final decoded = _tryDecodeMap(json);
      if (decoded != null) {
        return AppLanguageModel.fromJson(decoded);
      }
    }

    return AppLanguageModel(translations: {});
  }

  static Map<String, dynamic>? _tryDecodeMap(String value) {
    try {
      final decoded = jsonDecode(value);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return null;
  }

  static String? _extractFileUrl(Map<String, dynamic> map) {
    final candidates = [
      map['fileUrl'],
      map['file_url'],
      map['jsonUrl'],
      map['json_url'],
      map['url'],
      map['languageFileUrl'],
      map['language_file_url'],
    ];
    for (final candidate in candidates) {
      final value = candidate?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return null;
  }

  static Map<String, String> _extractTranslations(Map<String, dynamic> map) {
    final nestedKeys = [
      'translations',
      'labels',
      'app_labels',
      'appLabels',
      'strings',
      'language',
      'locale',
    ];

    for (final key in nestedKeys) {
      final value = map[key];
      if (value is Map) {
        return _toStringMap(Map<String, dynamic>.from(value));
      }
      if (value is String) {
        final decoded = _tryDecodeMap(value);
        if (decoded != null) {
          return _toStringMap(decoded);
        }
      }
    }

    final flat = <String, String>{};
    for (final entry in map.entries) {
      if (entry.value is String ||
          entry.value is num ||
          entry.value is bool) {
        final key = entry.key.toString();
        if (_isMetaKey(key)) continue;
        flat[key] = entry.value.toString();
      }
    }
    return flat;
  }

  static bool _isMetaKey(String key) {
    const meta = {
      'success',
      'code',
      'status',
      'fileUrl',
      'file_url',
      'jsonUrl',
      'json_url',
      'url',
      'languageFileUrl',
      'language_file_url',
      'version',
      'appFileVersion',
      'app_file_version',
      'isRtl',
      'is_rtl',
      'updatedAt',
      'updated_at',
      'data',
    };
    return meta.contains(key);
  }

  static Map<String, String> _toStringMap(Map<String, dynamic> map) {
    final result = <String, String>{};
    for (final entry in map.entries) {
      if (entry.value == null) continue;
      if (entry.value is Map || entry.value is List) continue;
      result[entry.key.toString()] = entry.value.toString();
    }
    return result;
  }
}
