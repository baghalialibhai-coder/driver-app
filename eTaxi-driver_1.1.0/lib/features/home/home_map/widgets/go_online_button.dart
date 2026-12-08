import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';

class GoOnlineButton extends StatelessWidget {
  const GoOnlineButton({
    required this.onTap,
    this.bgColor,
    this.title,
    super.key,
  });

  final VoidCallback onTap;
  final Color? bgColor;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24.r),
          color: bgColor ?? AppColors.greyColor,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomImage(
              image: ImagesAsset.drivingCar,
              ht: 32.w,
              wt: 32.w,
              color: AppColors.whiteColor,
            ),
            10.horizontalSpace,
            CommonText(
              string: title ?? AppString.goOnline.tr,
              fontSize: 22.sp,
              color: AppColors.whiteColor,
            ),
          ],
        ),
      ),
    );
  }
}
