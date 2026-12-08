import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

class AppTheme {
  static ThemeData get theme => ThemeData(
    useMaterial3: true,
    fontFamily: Constants.fontFamily,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.mainPrimaryColor,
      brightness: Brightness.light,
    ).copyWith(primary: AppColors.mainPrimaryColor),
    textSelectionTheme: TextSelectionThemeData(
      selectionHandleColor: AppColors.mainPrimaryColor,
      selectionColor: AppColors.transparent,
    ),
    dividerTheme: DividerThemeData(color: AppColors.textFieldBorderColor),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: AppColors.mainPrimaryColor,
    ),
  );
}
