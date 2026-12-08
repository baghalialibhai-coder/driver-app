import 'package:e_taxi/features/splash/models/json_parse.dart';
import 'package:e_taxi/features/splash/models/language_model.dart';

class SettingsModel {
  final bool success;
  final SettingsModelData data;

  SettingsModel({
    required this.success,
    required this.data,
  });

  factory SettingsModel.fromJson(Map<String, dynamic> json) {
    return SettingsModel(
      success: parseJsonBool(json['success']),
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

class PusherSettings {
  final String appId;
  final String key;
  final String cluster;
  final String host;
  final int port;
  final String scheme;

  PusherSettings({
    this.appId = '',
    this.key = '',
    this.cluster = '',
    this.host = '',
    this.port = 443,
    this.scheme = 'https',
  });

  bool get isValid => key.isNotEmpty && (cluster.isNotEmpty || host.isNotEmpty);

  String get websocketUrl {
    if (!isValid) return '';
    final wsHost = cluster.isNotEmpty
        ? 'ws-$cluster.pusher.com'
        : host
            .replaceFirst(RegExp(r'^api-'), 'ws-')
            .replaceFirst(RegExp(r'^https?://'), '');
    return 'wss://$wsHost/app/$key';
  }

  factory PusherSettings.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return PusherSettings();
    return PusherSettings(
      appId: (json['appId'] ?? json['app_id'] ?? '').toString(),
      key: (json['key'] ?? '').toString(),
      cluster: (json['cluster'] ?? '').toString(),
      host: (json['host'] ?? '').toString(),
      port: parseJsonInt(json['port'], defaultValue: 443),
      scheme: (json['scheme'] ?? 'https').toString(),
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
  final String currencyCode;
  final String currencySymbol;
  final String currencyName;
  final String countryCode;
  final bool demoMode;
  final String appPrimaryColor;
  final String otpProvider;

  /// Login methods shown on the login screen; missing → shown.
  final bool mobileAuthEnabled;
  final bool emailAuthEnabled;
  final bool googleAuthEnabled;
  final bool appleAuthEnabled;
  final PusherSettings pusher;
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
    required this.currencyCode,
    required this.currencySymbol,
    required this.currencyName,
    required this.countryCode,
    required this.demoMode,
    this.appPrimaryColor = '',
    this.otpProvider = 'firebase',
    this.mobileAuthEnabled = true,
    this.emailAuthEnabled = true,
    this.googleAuthEnabled = true,
    this.appleAuthEnabled = true,
    PusherSettings? pusher,
    this.languages = const [],
  }) : pusher = pusher ?? PusherSettings();

  factory SettingsModelData.fromJson(Map<String, dynamic> json) {
    final rawLanguages = json['languages'] ?? json['language'];
    final languages = <LanguageModel>[];
    if (rawLanguages is List) {
      for (final item in rawLanguages) {
        if (item is Map) {
          languages.add(
            LanguageModel.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final rawPusher = json['pusher'];
    final pusher = PusherSettings.fromJson(
      rawPusher is Map ? Map<String, dynamic>.from(rawPusher) : null,
    );

    return SettingsModelData(
      appName: json['appName'] ?? '',
      supportEmail: json['supportEmail'] ?? '',
      supportPhone: json['supportPhone'] ?? '',
      androidAppVersion:
          (json['androidAppVersion'] ?? json['android_app_version'] ?? '')
              .toString(),
      iosAppVersion:
          (json['iosAppVersion'] ?? json['ios_app_version'] ?? '').toString(),
      androidForceUpdate: parseJsonBool(
        json['androidForceUpdate'] ?? json['android_force_update'],
      ),
      iosForceUpdate: parseJsonBool(
        json['iosForceUpdate'] ?? json['ios_force_update'],
      ),
      maintenanceMode: json['maintenanceMode'] ?? false,
      appstoreId: json['appstoreId'] ?? '',
      appleShareLink: json['appleShareLink'] ?? '',
      androidShareLink: json['androidShareLink'] ?? '',
      currencyCode: json['currencyCode'] ?? json['currency'] ?? '',
      currencySymbol: json['currencySymbol'] ?? '',
      currencyName: json['currencyName'] ?? '',
      countryCode: json['countryCode'] ?? '',
      demoMode: parseJsonBool(json['demo_mode'] ?? json['demoMode']),
      appPrimaryColor:
          (json['appPrimaryColor'] ?? json['app_primary_color'] ?? '')
              .toString(),
      otpProvider: _parseOtpProvider(
        json['otpProvider'] ?? json['otp_provider'],
      ),
      mobileAuthEnabled: parseJsonBool(
        json['mobileAuthEnabled'],
        defaultValue: true,
      ),
      emailAuthEnabled: parseJsonBool(
        json['emailAuthEnabled'],
        defaultValue: true,
      ),
      googleAuthEnabled: parseJsonBool(
        json['googleAuthEnabled'],
        defaultValue: true,
      ),
      appleAuthEnabled: parseJsonBool(
        json['appleAuthEnabled'],
        defaultValue: true,
      ),
      pusher: pusher,
      languages: languages,
    );
  }

  List<LanguageModel> get activeLanguages =>
      languages.where((language) => language.isActive).toList();

  LanguageModel? get defaultLanguage {
    final active = activeLanguages;
    if (active.isEmpty) return null;
    return active.firstWhere(
      (language) => language.isDefault,
      orElse: () => active.first,
    );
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
      'currencyCode': currencyCode,
      'currencySymbol': currencySymbol,
      'currencyName': currencyName,
      'countryCode': countryCode,
      'demoMode': demoMode,
      'appPrimaryColor': appPrimaryColor,
      'otpProvider': otpProvider,
      'mobileAuthEnabled': mobileAuthEnabled,
      'emailAuthEnabled': emailAuthEnabled,
      'googleAuthEnabled': googleAuthEnabled,
      'appleAuthEnabled': appleAuthEnabled,
      'pusher': pusher.toJson(),
      'languages': languages.map((e) => e.toJson()).toList(),
    };
  }
}

String _parseOtpProvider(dynamic value) {
  final normalized = (value ?? '').toString().trim().toLowerCase();
  if (normalized == 'msg91') return 'msg91';
  if (normalized == 'whatsapp') return 'whatsapp';
  return 'firebase';
}
