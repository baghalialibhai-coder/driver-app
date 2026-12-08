import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class CheckboxWidget extends StatelessWidget {
  const CheckboxWidget({
    required this.onTap,
    required this.title,
    required this.select,
    this.radius,
    super.key,
  });

  final String title;
  final bool select;
  final Function(bool) onTap;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: ValueKey("$title"),
      onTap: () {
        onTap(!select);
      },
      behavior: HitTestBehavior.translucent,
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 100),
            height: 24.h,
            width: 24.h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius ?? 4.r),
              border: Border.all(
                color: select
                    ? AppColors.mainPrimaryColor
                    : AppColors.blackColor,
              ),
              color: select
                  ? AppColors.mainPrimaryColor
                  : AppColors.transparent,
            ),
            alignment: Alignment.center,
            child: select
                ? CustomImage(
                    image: IconAsset.done,
                    ht: 16.h,
                    wt: 16.h,
                    color: AppColors.whiteColor,
                  )
                : null,
          ),
          8.horizontalSpace,
          CommonText(string: title),
        ],
      ),
    );
  }
}

/// Square tick-box + label row with a green "done" fill when selected, used
/// for single-choice reason lists (cancel ride, report an issue).
class TickBoxTile extends StatelessWidget {
  const TickBoxTile({
    required this.title,
    required this.isSelected,
    required this.onTap,
    this.boldWhenSelected = false,
    super.key,
  });

  final String title;
  final bool isSelected;
  final VoidCallback onTap;
  final bool boldWhenSelected;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Row(
        spacing: 12.w,
        children: [
          Container(
            height: 24.h,
            width: 24.h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4.r),
              color: isSelected ? AppColors.greenColor : AppColors.whiteColor,
              border: Border.all(
                color: isSelected
                    ? AppColors.transparent
                    : AppColors.titleTextColor,
              ),
            ),
            alignment: Alignment.center,
            child: Icon(Icons.done, size: 12, color: AppColors.whiteColor),
          ),
          CommonText(
            string: title,
            fontSize: 14.sp,
            softWrap: true,
            fontWeight: boldWhenSelected && isSelected
                ? FontWeight.w600
                : FontWeight.w400,
          ),
        ],
      ),
    );
  }
}
