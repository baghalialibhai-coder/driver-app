import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Soft drop shadow used by controls floating over a map.
List<BoxShadow> mapFloatingShadow([double alpha = 0.28]) => [
  BoxShadow(
    color: AppColors.woodsmoke.withValues(alpha: alpha),
    offset: Offset(0, 10),
    blurRadius: 26,
    spreadRadius: -8,
  ),
];

/// Upward shadow under a bottom sheet that sits over a map.
List<BoxShadow> mapSheetShadow([double alpha = 0.24]) => [
  BoxShadow(
    color: AppColors.woodsmoke.withValues(alpha: alpha),
    offset: Offset(0, -18),
    blurRadius: 50,
    spreadRadius: -18,
  ),
];

/// 38×4 grey drag handle at the top of a bottom sheet.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38.w,
      height: 4.h,
      decoration: BoxDecoration(
        color: AppColors.athensGray,
        borderRadius: BorderRadius.circular(99),
      ),
    );
  }
}

/// White 40×40 rounded button floating over a map (back, my location, ...).
class MapFloatingButton extends StatelessWidget {
  const MapFloatingButton({
    super.key,
    required this.onTap,
    required this.child,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 40.w,
        height: 40.w,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.whiteColor,
          borderRadius: BorderRadius.circular(14.r),
          boxShadow: mapFloatingShadow(),
        ),
        child: child,
      ),
    );
  }
}

/// White bottom sheet over a map: 30px top corners, upward shadow and a
/// drag handle above [child].
class MapBottomSheet extends StatelessWidget {
  const MapBottomSheet({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        top: 10.h,
        bottom: 20.h + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: AppColors.whiteColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30.r)),
        boxShadow: mapSheetShadow(),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8.h,
        children: [
          const Center(child: SheetHandle()),
          child,
        ],
      ),
    );
  }
}

/// Full-width dark primary action at the bottom of a map sheet.
class SheetActionButton extends StatelessWidget {
  const SheetActionButton({super.key, required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18.r),
        boxShadow: [
          BoxShadow(
            color: AppColors.woodsmoke.withValues(alpha: 0.6),
            offset: Offset(0, 16),
            blurRadius: 34,
            spreadRadius: -14,
          ),
        ],
      ),
      child: Material(
        color: AppColors.woodsmoke,
        borderRadius: BorderRadius.circular(18.r),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: AppColors.whiteColor.withValues(alpha: 0.12),
          child: SizedBox(
            height: 56.h,
            child: Center(
              child: CommonText(
                string: text,
                fontSize: 16.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.whiteColor,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
