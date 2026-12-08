import 'package:e_taxi/utils/json_parse.dart';

class SettingsModel {
  final bool success;
  final SettingsModelData data;

  SettingsModel({
    required this.success,
    required this.data,
  });

  factory SettingsModel.fromJson(Map<String, dynamic> json) {
    return SettingsModel(
      success: JsonParse.asBoolOr(json['success']),
      data: SettingsModelData.fromJson(
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json['data'] is Map
            ? Map<String, dynamic>.from(json['data'] as Map)
            : {},
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'success': success,
      'data': data.toJson(),
    };
  }
}

class SettingsModelData {
  final String appName;
  final String supportEmail;
  final String supportPhone;
  final String androidAppVersion;
  final String iosAppVersion;
  final bool androidForceUpdate;
  final bool iosForceUpdate;
  final bool maintenanceMode;
  final String appstoreId;
  final String appleShareLink;
  final String androidShareLink;
  final String currency;
  final String currencySymbol;
  final String countryCode;
  final bool demoMode;
  final String appPrimaryColor;
  /// Active OTP provider from admin: `firebase` | `msg91` | `whatsapp`
  final String otpProvider;
  /// Which login methods the driver app shows (admin toggles).
  final bool mobileAuthEnabled;
  final bool emailAuthEnabled;
  final bool googleAuthEnabled;
  final bool appleAuthEnabled;
  final PusherConfig? pusher;
  final List<LanguageModel> languages;

  SettingsModelData({
    required this.appName,
    required this.supportEmail,
    required this.supportPhone,
    required this.androidAppVersion,
    required this.iosAppVersion,
    required this.androidForceUpdate,
    required this.iosForceUpdate,
    required this.maintenanceMode,
    required this.appstoreId,
    required this.appleShareLink,
    required this.androidShareLink,
    required this.currency,
    required this.currencySymbol,
    required this.countryCode,
    required this.demoMode,
    required this.appPrimaryColor,
    this.otpProvider = 'firebase',
    this.mobileAuthEnabled = true,
    this.emailAuthEnabled = true,
    this.googleAuthEnabled = true,
    this.appleAuthEnabled = true,
    this.pusher,
    required this.languages,
  });

  factory SettingsModelData.fromJson(Map<String, dynamic> json) {
    final languagesJson = json['languages'];
    final languages = <LanguageModel>[];
    if (languagesJson is List) {
      for (final item in languagesJson) {
        if (item is Map) {
          final language = LanguageModel.fromJson(
            Map<String, dynamic>.from(item),
          );
          if (language.isActive) {
            languages.add(language);
          }
        }
      }
    }

    final pusherJson = json['pusher'];
    PusherConfig? pusher;
    if (pusherJson is Map) {
      pusher = PusherConfig.fromJson(Map<String, dynamic>.from(pusherJson));
    }

    return SettingsModelData(
      appName: json['appName'] ?? '',
      supportEmail: json['supportEmail'] ?? '',
      supportPhone: json['supportPhone'] ?? '',
      androidAppVersion: '${json['androidAppVersion'] ?? ''}',
      iosAppVersion: '${json['iosAppVersion'] ?? ''}',
      androidForceUpdate: JsonParse.asBoolOr(json['androidForceUpdate']),
      iosForceUpdate: JsonParse.asBoolOr(json['iosForceUpdate']),
      maintenanceMode: JsonParse.asBoolOr(json['maintenanceMode']),
      appstoreId: json['appstoreId'] ?? '',
      appleShareLink: json['appleShareLink'] ?? '',
      androidShareLink: json['androidShareLink'] ?? '',
      currency: json['currencyCode'] ?? json['currency'] ?? '',
      currencySymbol: json['currencySymbol'] ?? '',
      countryCode: json['countryCode'] ?? '',
      demoMode: JsonParse.asBoolOr(json['demo_mode'] ?? json['demoMode']),
      appPrimaryColor: '${json['appPrimaryColor'] ?? ''}',
      otpProvider: _parseOtpProvider(
        json['otpProvider'] ?? json['otp_provider'],
      ),
      // Missing flag (older backend) → keep the method visible.
      mobileAuthEnabled: JsonParse.asBoolOr(
        json['mobileAuthEnabled'],
        defaultValue: true,
      ),
      emailAuthEnabled: JsonParse.asBoolOr(
        json['emailAuthEnabled'],
        defaultValue: true,
      ),
      googleAuthEnabled: JsonParse.asBoolOr(
        json['googleAuthEnabled'],
        defaultValue: true,
      ),
      appleAuthEnabled: JsonParse.asBoolOr(
        json['appleAuthEnabled'],
        defaultValue: true,
      ),
      pusher: pusher,
      languages: languages,
    );
  }

  static String _parseOtpProvider(dynamic value) {
    final provider = '${value ?? ''}'.trim().toLowerCase();
    if (provider == 'msg91') return 'msg91';
    if (provider == 'whatsapp') return 'whatsapp';
    return 'firebase';
  }

  Map<String, dynamic> toJson() {
    return {
      'appName': appName,
      'supportEmail': supportEmail,
      'supportPhone': supportPhone,
      'androidAppVersion': androidAppVersion,
      'iosAppVersion': iosAppVersion,
      'androidForceUpdate': androidForceUpdate,
      'iosForceUpdate': iosForceUpdate,
      'maintenanceMode': maintenanceMode,
      'appstoreId': appstoreId,
      'appleShareLink': appleShareLink,
      'androidShareLink': androidShareLink,
      'currency': currency,
      'currencySymbol': currencySymbol,
      'countryCode': countryCode,
      'demoMode': demoMode,
      'appPrimaryColor': appPrimaryColor,
      'otpProvider': otpProvider,
      'mobileAuthEnabled': mobileAuthEnabled,
      'emailAuthEnabled': emailAuthEnabled,
      'googleAuthEnabled': googleAuthEnabled,
      'appleAuthEnabled': appleAuthEnabled,
      'pusher': pusher?.toJson(),
      'languages': languages.map((e) => e.toJson()).toList(),
    };
  }
}

class PusherConfig {
  final String appId;
  final String key;
  final String cluster;
  final String host;
  final int port;
  final String scheme;

  PusherConfig({
    required this.appId,
    required this.key,
    required this.cluster,
    required this.host,
    required this.port,
    required this.scheme,
  });

  factory PusherConfig.fromJson(Map<String, dynamic> json) {
    return PusherConfig(
      appId: '${json['appId'] ?? ''}',
      key: '${json['key'] ?? ''}',
      cluster: '${json['cluster'] ?? ''}',
      host: '${json['host'] ?? ''}',
      port: int.tryParse('${json['port'] ?? ''}') ?? 443,
      scheme: '${json['scheme'] ?? 'https'}',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'appId': appId,
      'key': key,
      'cluster': cluster,
      'host': host,
      'port': port,
      'scheme': scheme,
    };
  }

  String get websocketUrl {
    if (key.isEmpty) return '';

    final wsScheme = scheme.toLowerCase() == 'http' ? 'ws' : 'wss';
    final String wsHost;
    if (host.isNotEmpty) {
      wsHost = host.replaceFirst('api-', 'ws-');
    } else if (cluster.isNotEmpty) {
      wsHost = 'ws-$cluster.pusher.com';
    } else {
      return '';
    }

    return '$wsScheme://$wsHost/app/$key';
  }
}

class LanguageModel {
  final String id;
  final String name;
  final String nameInEnglish;
  final String code;
  final String countryCode;
  final String imageUrl;
  final String fileUrl;
  final bool isRtl;
  final bool isDefault;
  final bool isActive;
  final String appFileVersion;
  final int updatedAt;

  LanguageModel({
    required this.id,
    required this.name,
    required this.nameInEnglish,
    required this.code,
    required this.countryCode,
    required this.imageUrl,
    this.fileUrl = '',
    required this.isRtl,
    required this.isDefault,
    required this.isActive,
    required this.appFileVersion,
    this.updatedAt = 0,
  });

  factory LanguageModel.fromJson(Map<String, dynamic> json) {
    return LanguageModel(
      id: '${json['id'] ?? ''}',
      name: json['name'] ?? '',
      nameInEnglish: json['nameInEnglish'] ?? '',
      code: json['code'] ?? '',
      countryCode: json['countryCode'] ?? '',
      imageUrl: json['imageUrl'] ?? '',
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
      isRtl: JsonParse.asBoolOr(json['isRtl']),
      isDefault: JsonParse.asBoolOr(json['isDefault']),
      isActive: JsonParse.asBoolOr(json['isActive'], defaultValue: true),
      appFileVersion: '${json['appFileVersion'] ?? ''}',
      updatedAt: JsonParse.asInt(json['updated_at'] ?? json['updatedAt']) ?? 0,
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
      'fileUrl': fileUrl,
      'isRtl': isRtl,
      'isDefault': isDefault,
      'isActive': isActive,
      'appFileVersion': appFileVersion,
      'updated_at': updatedAt,
    };
  }

  String get displayName {
    if (nameInEnglish.isNotEmpty) return _capitalize(nameInEnglish);
    if (name.isNotEmpty) return _capitalize(name);
    return code.toUpperCase();
  }

  String get nativeName {
    if (name.isNotEmpty) return _capitalize(name);
    return displayName;
  }

  static String _capitalize(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return trimmed;
    return '${trimmed[0].toUpperCase()}${trimmed.substring(1)}';
  }
}
