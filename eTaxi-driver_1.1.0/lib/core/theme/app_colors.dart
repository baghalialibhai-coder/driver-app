import 'package:flutter/material.dart';

class AppColors {
  static const Color _defaultPrimary = Color(0xFFF1A309);
  static const Color _defaultPrimaryContainer = Color(0xFFFEF4E1);

  static Color mainPrimaryColor = _defaultPrimary;
  static const Color titleTextColor = Color(0xFF212121);

  static const Color textPrimaryColor = Color(0xFF363636);
  static const Color bodyText = Color(0xFF4C4C4C);

  static const Color textSecondaryColor = Color(0xFF383838);
  static const Color hintTextColor = Color(0xFFB3B3B3);
  static const Color textFieldBorderColor = Color(0xFFE6E6E6);
  static const Color textCaptionColor = Color(0xFF616161);
  static const Color textRedirectColor = Color(0xFF9E9E9E);
  static const Color dividerColor = Color(0xFFE6ECEF);
  static const Color clickCircle = Color(0xFFD9D9D9);
  static const Color greyColor = Color(0xFF8A8A8A);
  static const Color headlineColor = Color(0xFF383838);

  static const Color redColor = Colors.red;
  static const Color greenColor = Colors.green;
  static const Color whiteColor = Color(0xFFFFFFFF);
  static const Color whiteGrey = Color(0xFFF7F7F7);
  static const Color blackColor = Color(0xFF000000);

  static const Color errorColor = Color(0xffE91E0C);
  static const Color errorBgColor = Color(0xFFFEEDEC);

  static const Color warningColor = Color(0xffE9640C);
  static const Color warningBgColor = Color(0xFFFEEDE2);

  static const Color successContainer = Color(0xFFE1FEE9);
  static const Color successColor = Color(0xFF03B232);
  static Color primaryContainer = _defaultPrimaryContainer;
  static const Color transparent = Colors.transparent;

  static bool applyPrimaryColor(String hex) {
    final color = parseHexColor(hex);
    if (color == null) return false;

    mainPrimaryColor = color;
    primaryContainer =
        Color.lerp(color, Colors.white, 0.88) ?? _defaultPrimaryContainer;
    return true;
  }

  static Color? parseHexColor(String hex) {
    var cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length == 6) {
      cleaned = 'FF$cleaned';
    }
    if (cleaned.length != 8) return null;

    final value = int.tryParse(cleaned, radix: 16);
    if (value == null) return null;
    return Color(value);
  }

  static Color grey300Color = Colors.grey.shade300;

  static Color grey50Color = Colors.grey.shade50;

  static const Color black54Color = Colors.black54;

  static const Color amberColor = Colors.amber;
}
