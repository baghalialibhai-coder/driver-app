import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/core/theme/app_colors.dart';

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      scaffoldBackgroundColor: AppColors.whiteGrey,
      fontFamily: Constants.fontFamily,
      colorScheme: ColorScheme.light(primary: AppColors.mainPrimaryColor),
      textSelectionTheme: TextSelectionThemeData(
        selectionHandleColor: AppColors.mainPrimaryColor,
        selectionColor: AppColors.transparent,
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: AppColors.whiteColor,
        elevation: 0,
        shadowColor: AppColors.transparent,
        surfaceTintColor: AppColors.transparent,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: AppColors.titleTextColor,
          fontWeight: FontWeight.w500,
          fontSize: 16.sp,
          fontFamily: Constants.fontFamily,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.whiteColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
      ),
      dividerTheme: DividerThemeData(color: AppColors.textFieldBorderColor),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.mainPrimaryColor,
      ),
    );
  }
}
