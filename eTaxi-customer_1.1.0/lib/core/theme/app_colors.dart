import 'package:e_taxi/core/constants/constants.dart';
import 'package:flutter/material.dart';

class AppColors {
  static const Color defaultPrimary = Color(0xFFF1A309);
  static const Color defaultPrimaryContainer = Color(0xFFFEF4E1);

  static Color get mainPrimaryColor =>
      AppConstant().mainPrimaryColor ?? defaultPrimary;

  static Color get primaryContainer =>
      AppConstant().primaryContainer ?? defaultPrimaryContainer;

  /// Darker primary for text on [primaryContainer] (e.g. #FF6A13 → #E05400).
  static Color get primaryDark {
    final hsl = HSLColor.fromColor(mainPrimaryColor);
    return hsl.withLightness((hsl.lightness - 0.1).clamp(0.0, 1.0)).toColor();
  }

  static const Color titleTextColor = Color(0xFF212121);
  static const Color textPrimaryColor = Color(0xFF363636);

  static const Color textSecondaryColor = Color(0xFF383838);
  static const Color hintTextColor = Color(0xFFB3B3B3);
  static const Color textFieldBorderColor = Color(0xFFE6E6E6);
  static const Color textCaptionColor = Color(0xFF616161);
  static const Color bodyText = Color(0xFF4C4C4C);

  static Color grey400 = Colors.grey.shade400;

  static const Color redColor = Colors.red;
  static const Color transparent = Colors.transparent;
  static const Color greenColor = Colors.green;
  static const Color whiteColor = Color(0xFFFFFFFF);
  static const Color blackColor = Color(0xFF000000);
  static const Color whiteGrey = Color(0xFFF7F7F7);
  static const Color errorColor = Color(0xffE91E0C);
  static const Color errorBgColor = Color(0xFFFEEDEC);

  static const Color warningColor = Color(0xffE9640C);
  static const Color warningBgColor = Color(0xFFFEEDE2);

  static const Color successContainer = Color(0xFFE1FEE9);
  static const Color successColor = Color(0xFF03B232);
  static const Color woodsmoke = Color(0xFF17161B);
  static const Color manatee = Color(0xFF8B8FA5);
  static const Color santasGray = Color(0xFF9A9AA8);
  static const Color athensGray = Color(0xFFEDEDF1);
  static const Color surfaceGrey = Color(0xFFF5F5F7);
  static const Color ghost = Color(0xFFC7C7D1);
  static const Color boulder = Color(0xFF757575);
  static const Color mischka = Color(0xFFD9D9E0);

  static const Color amber = Colors.amber;
  static const Color black87 = Colors.black87;
  static const Color black54 = Colors.black54;
  static const Color blueAccent = Colors.blueAccent;
  static const Color black12 = Colors.black12;

  static Color? tryParseHexColor(String? hex) {
    if (hex == null) return null;
    var value = hex.trim();
    if (value.isEmpty) return null;
    if (value.startsWith('#')) value = value.substring(1);
    if (value.startsWith('0x') || value.startsWith('0X')) {
      value = value.substring(2);
    }
    if (value.length == 6) value = 'FF$value';
    if (value.length != 8) return null;
    final intValue = int.tryParse(value, radix: 16);
    if (intValue == null) return null;
    return Color(intValue);
  }
}
