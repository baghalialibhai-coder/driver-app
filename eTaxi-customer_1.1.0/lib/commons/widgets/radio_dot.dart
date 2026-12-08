import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:e_taxi/core/theme/app_colors.dart';

/// 24px primary-outlined circle, filled with a 16px primary dot when
/// [selected].
class RadioDot extends StatelessWidget {
  const RadioDot({super.key, required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24.w,
      width: 24.w,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.mainPrimaryColor),
      ),
      alignment: Alignment.center,
      child: selected
          ? Container(
              height: 16.w,
              width: 16.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.mainPrimaryColor,
              ),
            )
          : null,
    );
  }
}
