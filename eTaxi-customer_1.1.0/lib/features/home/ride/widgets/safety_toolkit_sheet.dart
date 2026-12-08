import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/features/home/common/widgets/map_sheet_widgets.dart';
import 'package:e_taxi/features/home/common/widgets/ride_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// "Safety toolkit" bottom sheet opened from the Safety buttons on the
/// driver-arriving screen. Only lists actions the app already supports.
class SafetyToolkitSheet extends StatelessWidget {
  const SafetyToolkitSheet({
    super.key,
    required this.onShareTrip,
    required this.onEmergencyContacts,
    required this.onVerifyRide,
  });

  final VoidCallback onShareTrip;
  final VoidCallback onEmergencyContacts;
  final VoidCallback onVerifyRide;

  /// Each action closes the sheet first, then runs.
  static Future<void> show(
    BuildContext context, {
    required VoidCallback onShareTrip,
    required VoidCallback onEmergencyContacts,
    required VoidCallback onVerifyRide,
  }) {
    VoidCallback closeThen(VoidCallback action) => () {
      Navigator.of(context).pop();
      action();
    };

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.transparent,
      barrierColor: const Color(0xFF0A0A0C).withValues(alpha: 0.45),
      builder: (_) => SafetyToolkitSheet(
        onShareTrip: closeThen(onShareTrip),
        onEmergencyContacts: closeThen(onEmergencyContacts),
        onVerifyRide: closeThen(onVerifyRide),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20.w,
        12.h,
        20.w,
        26.h + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: AppColors.whiteColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 5.h,
        children: [
          const SheetHandle(),
          Padding(
            padding: EdgeInsets.only(top: 11.h),
            child: SizedBox(
              width: double.infinity,
              child: CommonText(
                string: AppString.safetyToolkit.tr,
                fontSize: 19.sp,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.38,
                color: AppColors.woodsmoke,
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: CommonText(
              string: AppString.safetyDescription.tr,
              fontSize: 12.5.sp,
              fontWeight: FontWeight.w300,
              softWrap: true,
              color: AppColors.manatee,
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 11.h),
            child: Column(
              spacing: 8.h,
              children: [
                _ToolkitRow(
                  icon: IconAsset.shareTrip,
                  title: AppString.shareTripStatus.tr,
                  subtitle: AppString.shareTripStatusSubtitle.tr,
                  onTap: onShareTrip,
                ),
                _ToolkitRow(
                  icon: IconAsset.emergencyAlert,
                  title: AppString.emergencyContact.tr,
                  subtitle: AppString.emergencyContactsSubtitle.tr,
                  onTap: onEmergencyContacts,
                ),
                _ToolkitRow(
                  icon: IconAsset.safetyOutline,
                  title: AppString.verifyYourRide.tr,
                  subtitle: AppString.verifyYourRideSubtitle.tr,
                  onTap: onVerifyRide,
                ),
              ],
            ),
          ),
          OutlinedTapBox(
            height: 52.h,
            onTap: () => Navigator.of(context).pop(),
            child: Center(
              child: CommonText(
                string: AppString.close.tr,
                fontSize: 15.sp,
                fontWeight: FontWeight.w500,
                color: AppColors.woodsmoke,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolkitRow extends StatelessWidget {
  const _ToolkitRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedTapBox(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        child: Row(
          spacing: 12.w,
          children: [
            Container(
              width: 38.w,
              height: 38.w,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(13.r),
              ),
              child: CustomImage(
                image: icon,
                wt: 18.w,
                ht: 18.w,
                color: AppColors.mainPrimaryColor,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2.h,
                children: [
                  CommonText(
                    string: title,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.woodsmoke,
                    overflow: TextOverflow.ellipsis,
                  ),
                  CommonText(
                    string: subtitle,
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w300,
                    color: AppColors.manatee,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
