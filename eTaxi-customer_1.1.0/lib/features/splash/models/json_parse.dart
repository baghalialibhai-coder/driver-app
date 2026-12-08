/// Small JSON coercion helpers shared by the settings/language models,
/// which each parse loosely-typed backend responses (`LanguageModel`,
/// `SettingsModelData`, `PusherSettings`, ...).
int parseJsonInt(dynamic value, {int defaultValue = 0}) {
  if (value == null) return defaultValue;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? defaultValue;
  return defaultValue;
}

bool parseJsonBool(dynamic value, {bool defaultValue = false}) {
  if (value == null) return defaultValue;
  if (value is bool) return value;
  if (value is int) return value == 1;
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    return normalized == '1' || normalized == 'true';
  }
  return defaultValue;
}
