import 'package:e_taxi/features/splash/models/json_parse.dart';

class LanguageModel {
  final int id;
  final String name;
  final String nameInEnglish;
  final String code;
  final String countryCode;
  final String imageUrl;
  final bool isRtl;
  final bool isDefault;
  final bool isActive;
  final String appFileVersion;
  final int updatedAt;
  final String fileUrl;

  LanguageModel({
    required this.id,
    required this.name,
    required this.nameInEnglish,
    required this.code,
    required this.countryCode,
    required this.imageUrl,
    required this.isRtl,
    required this.isDefault,
    required this.isActive,
    required this.appFileVersion,
    required this.updatedAt,
    this.fileUrl = '',
  });

  factory LanguageModel.fromJson(Map<String, dynamic> json) {
    return LanguageModel(
      id: parseJsonInt(json['id']),
      name: (json['name'] ?? '').toString(),
      nameInEnglish: (json['nameInEnglish'] ?? json['name_in_english'] ?? '')
          .toString(),
      code: (json['code'] ?? '').toString(),
      countryCode: (json['countryCode'] ?? json['country_code'] ?? '')
          .toString(),
      imageUrl: (json['imageUrl'] ?? json['image_url'] ?? json['image'] ?? '')
          .toString(),
      isRtl: parseJsonBool(json['isRtl'] ?? json['is_rtl']),
      isDefault: parseJsonBool(json['isDefault'] ?? json['is_default']),
      isActive: parseJsonBool(
        json['isActive'] ?? json['is_active'],
        defaultValue: true,
      ),
      appFileVersion:
          (json['appFileVersion'] ?? json['app_file_version'] ?? '').toString(),
      updatedAt: parseJsonInt(json['updatedAt'] ?? json['updated_at']),
      fileUrl: (json['fileUrl'] ??
              json['file_url'] ??
              json['jsonUrl'] ??
              json['json_url'] ??
              json['languageFileUrl'] ??
              json['language_file_url'] ??
              json['appFile'] ??
              json['app_file'] ??
              '')
          .toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'nameInEnglish': nameInEnglish,
      'code': code,
      'countryCode': countryCode,
      'imageUrl': imageUrl,
      'isRtl': isRtl,
      'isDefault': isDefault,
      'isActive': isActive,
      'appFileVersion': appFileVersion,
      'updatedAt': updatedAt,
      'fileUrl': fileUrl,
    };
  }

  String get displayTitle =>
      nameInEnglish.isNotEmpty ? nameInEnglish : name;

  String get displaySubtitle => name.isNotEmpty ? name : nameInEnglish;
}
