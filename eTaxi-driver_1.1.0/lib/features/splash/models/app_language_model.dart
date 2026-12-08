import 'package:e_taxi/utils/json_parse.dart';

class AppLanguageModel {
  final bool success;
  final String code;
  final String countryCode;
  final bool isRtl;
  final Map<String, String> translations;
  final String? fileUrl;

  AppLanguageModel({
    required this.success,
    required this.code,
    required this.countryCode,
    required this.isRtl,
    required this.translations,
    this.fileUrl,
  });

  factory AppLanguageModel.fromJson(Map<String, dynamic> json) {
    final dataRaw = json['data'];
    final Map<String, dynamic> data;
    if (dataRaw is Map) {
      data = Map<String, dynamic>.from(dataRaw);
    } else if (dataRaw is String && dataRaw.startsWith('http')) {
      data = <String, dynamic>{'fileUrl': dataRaw};
    } else {
      data = Map<String, dynamic>.from(json);
    }

    final fileUrl = _firstString(data, const [
      'fileUrl',
      'file_url',
      'jsonUrl',
      'json_url',
      'file',
      'languageFile',
      'language_file',
    ]);

    return AppLanguageModel(
      success: JsonParse.asBoolOr(json['success'], defaultValue: true),
      code: (data['code'] ?? json['code'] ?? '').toString(),
      countryCode: (data['countryCode'] ?? data['country_code'] ?? '').toString(),
      isRtl: JsonParse.asBoolOr(data['isRtl'] ?? data['is_rtl']),
      translations: _extractTranslations(data),
      fileUrl: fileUrl,
    );
  }

  static Map<String, String> _extractTranslations(Map<String, dynamic> data) {
    const nestedKeys = [
      'translations',
      'labels',
      'app_labels',
      'appLabels',
      'strings',
      'values',
      'file_content',
      'fileContent',
    ];

    for (final key in nestedKeys) {
      final nested = data[key];
      if (nested is Map) {
        return _toStringMap(Map<String, dynamic>.from(nested));
      }
    }

    
    const metaKeys = {
      'id',
      'code',
      'countryCode',
      'country_code',
      'imageUrl',
      'image_url',
      'isRtl',
      'is_rtl',
      'isDefault',
      'is_default',
      'isActive',
      'is_active',
      'appFileVersion',
      'app_file_version',
      'fileUrl',
      'file_url',
      'jsonUrl',
      'json_url',
      'file',
      'languageFile',
      'language_file',
      'rtl',
      'success',
      'message',
      'updated_at',
      'updatedAt',
      'data',
      'nameInEnglish',
      'name_in_english',
    };

    final result = <String, String>{};
    data.forEach((key, value) {
      if (metaKeys.contains(key)) return;
      if (key == 'name' &&
          (data.containsKey('code') ||
              data.containsKey('countryCode') ||
              data.containsKey('country_code'))) {
        return;
      }
      if (value is Map || value is List) return;
      if (value == null) return;
      result[key.toString()] = value.toString();
    });
    return result;
  }

  static Map<String, String> fromFileJson(dynamic json) {
    if (json is Map) {
      final map = Map<String, dynamic>.from(json);
      if (map['data'] is Map) {
        return _extractTranslations(Map<String, dynamic>.from(map['data']));
      }
      return _toStringMap(map);
    }
    return {};
  }

  static Map<String, String> _toStringMap(Map<String, dynamic> source) {
    final result = <String, String>{};
    source.forEach((key, value) {
      if (value == null) return;
      if (value is Map || value is List) return;
      result[key.toString()] = value.toString();
    });
    return result;
  }

  static String? _firstString(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return null;
  }
}
