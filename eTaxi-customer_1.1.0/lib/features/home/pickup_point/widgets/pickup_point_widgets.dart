import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Pickup pin fixed over the map's center: the same dark rounded square as
/// the pickup marker on ride selection. While the map is dragged it lifts
/// and leaves a small shadow dot on the exact spot.
class PickupCenterPin extends StatelessWidget {
  const PickupCenterPin({super.key, required this.lifted});

  final bool lifted;

  static const double _size = 26;
  static const double _lift = 16;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: lifted ? 1 : 0),
        duration: Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        builder: (context, lift, _) => SizedBox(
          width: _size + 20,
          height: (_size + _lift) * 2,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Opacity(
                opacity: lift.clamp(0.0, 1.0),
                child: Container(
                  width: 8,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.woodsmoke.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.all(Radius.elliptical(8, 4)),
                  ),
                ),
              ),
              Transform.translate(
                offset: Offset(0, -_lift * lift),
                child: Container(
                  width: _size,
                  height: _size,
                  decoration: BoxDecoration(
                    color: AppColors.woodsmoke,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.whiteColor, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.woodsmoke.withValues(
                          alpha: 0.3 + 0.1 * lift,
                        ),
                        offset: Offset(0, 4 + 6 * lift),
                        blurRadius: 12 + 6 * lift,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Grey card with the address under the pin.
class PickupAddressCard extends StatelessWidget {
  const PickupAddressCard({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.surfaceGrey,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Row(
        spacing: 12.w,
        children: [
          Container(
            width: 36.w,
            height: 36.w,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.woodsmoke,
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Container(
              width: 11.w,
              height: 11.w,
              decoration: BoxDecoration(
                color: AppColors.whiteColor,
                borderRadius: BorderRadius.circular(3.r),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3.h,
              children: [
                CommonText(
                  string: title,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w600,
                  color: AppColors.woodsmoke,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle.isNotEmpty && subtitle != title)
                  CommonText(
                    string: subtitle,
                    fontSize: 12.5.sp,
                    color: AppColors.manatee,
                    softWrap: true,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Outlined pill for "Save location as" (Work, Home, Add new).
class SaveAsChip extends StatelessWidget {
  const SaveAsChip({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 36.h,
        padding: EdgeInsets.symmetric(horizontal: 14.w),
        decoration: BoxDecoration(
          color: AppColors.whiteColor,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: AppColors.athensGray),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6.w,
          children: [
            CustomImage(
              image: icon,
              ht: 15.w,
              wt: 15.w,
              color: AppColors.woodsmoke,
            ),
            CommonText(
              string: label,
              fontSize: 13.sp,
              fontWeight: FontWeight.w500,
              color: AppColors.woodsmoke,
            ),
          ],
        ),
      ),
    );
  }
}
