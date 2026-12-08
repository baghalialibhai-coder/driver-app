import 'package:e_taxi/commons/widgets/cachenetworkimage.dart';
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

/// White card floating over the top of the map during the trip:
/// "On the way to <destination>" on the left, minutes left on the right.
class OnTripDestinationCard extends StatelessWidget {
  const OnTripDestinationCard({
    super.key,
    required this.destination,
    required this.minutesLeft,
  });

  final String destination;

  /// Null shows "--" (not known yet).
  final int? minutesLeft;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56.h,
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      decoration: BoxDecoration(
        color: AppColors.whiteColor,
        borderRadius: BorderRadius.circular(18.r),
        boxShadow: [
          BoxShadow(
            color: AppColors.woodsmoke.withValues(alpha: 0.26),
            offset: const Offset(0, 12),
            blurRadius: 30,
            spreadRadius: -10,
          ),
        ],
      ),
      child: Row(
        spacing: 12.w,
        children: [
          Container(
            width: 34.w,
            height: 34.w,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: CustomImage(
              image: IconAsset.shareTrip,
              wt: 18.w,
              ht: 18.w,
              color: AppColors.mainPrimaryColor,
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CommonText(
                  string: AppString.onTheWayTo.tr.toUpperCase(),
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.66,
                  color: AppColors.manatee,
                  overflow: TextOverflow.ellipsis,
                ),
                CommonText(
                  string: destination,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w600,
                  color: AppColors.woodsmoke,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              CommonText(
                string: minutesLeft == null ? "--" : "$minutesLeft",
                fontSize: 19.sp,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.38,
                color: AppColors.woodsmoke,
              ),
              CommonText(
                string: AppString.minLeft.tr,
                fontSize: 11.sp,
                fontWeight: FontWeight.w300,
                color: AppColors.manatee,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet over the map during the trip: pickup → drop-off progress bar,
/// driver card with chat/call buttons, and Share trip / Safety buttons.
class OnTripSheet extends StatelessWidget {
  const OnTripSheet({
    super.key,
    required this.pickupName,
    required this.dropoffName,
    required this.progress,
    required this.driverName,
    required this.driverPhoto,
    required this.vehicleInfo,
    required this.onDriverTap,
    required this.onMessage,
    this.onCall,
    required this.onShareTrip,
    required this.onSafety,
  });

  final String pickupName;
  final String dropoffName;

  /// 0..1 share of the route already driven.
  final double progress;
  final String driverName;
  final String driverPhoto;
  final String vehicleInfo;
  final VoidCallback onDriverTap;
  final VoidCallback onMessage;

  /// Null when the driver has no phone number; the call button is hidden.
  final VoidCallback? onCall;
  final VoidCallback onShareTrip;
  final VoidCallback onSafety;

  @override
  Widget build(BuildContext context) {
    return MapBottomSheet(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 20.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8.h,
          children: [
            Padding(
              padding: EdgeInsets.only(top: 8.h, bottom: 8.h),
              child: _TripProgress(
                pickupName: pickupName,
                dropoffName: dropoffName,
                progress: progress,
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onDriverTap,
              child: _DriverCard(
                name: driverName,
                photo: driverPhoto,
                vehicleInfo: vehicleInfo,
                onMessage: onMessage,
                onCall: onCall,
              ),
            ),
            Padding(
              padding: EdgeInsets.only(top: 4.h),
              child: Row(
                spacing: 9.w,
                children: [
                  Expanded(
                    child: RideContactButton(
                      icon: IconAsset.shareUpload,
                      label: AppString.shareTrip.tr,
                      onTap: onShareTrip,
                      height: 50,
                      iconSize: 17,
                      fontSize: 13.5,
                    ),
                  ),
                  Expanded(
                    child: RideContactButton(
                      icon: IconAsset.safetyOutline,
                      label: AppString.safety.tr,
                      onTap: onSafety,
                      height: 50,
                      iconSize: 17,
                      fontSize: 13.5,
                    ),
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

/// "Palm Grove Rd  ━━━━──────  Indiranagar".
class _TripProgress extends StatelessWidget {
  const _TripProgress({
    required this.pickupName,
    required this.dropoffName,
    required this.progress,
  });

  final String pickupName;
  final String dropoffName;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(99);
    return Row(
      spacing: 10.w,
      children: [
        Flexible(
          child: CommonText(
            string: pickupName,
            fontSize: 12.sp,
            fontWeight: FontWeight.w500,
            color: AppColors.woodsmoke,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Expanded(
          flex: 2,
          child: Container(
            height: 6.h,
            alignment: AlignmentDirectional.centerStart,
            decoration: BoxDecoration(
              color: AppColors.surfaceGrey,
              borderRadius: radius,
            ),
            child: FractionallySizedBox(
              widthFactor: progress.clamp(0.0, 1.0),
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.mainPrimaryColor,
                  borderRadius: radius,
                ),
              ),
            ),
          ),
        ),
        Flexible(
          child: CommonText(
            string: dropoffName,
            fontSize: 12.sp,
            fontWeight: FontWeight.w500,
            color: AppColors.mainPrimaryColor,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _DriverCard extends StatelessWidget {
  const _DriverCard({
    required this.name,
    required this.photo,
    required this.vehicleInfo,
    required this.onMessage,
    required this.onCall,
  });

  final String name;
  final String photo;
  final String vehicleInfo;
  final VoidCallback onMessage;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: AppColors.surfaceGrey,
        borderRadius: BorderRadius.circular(18.r),
      ),
      child: Row(
        spacing: 12.w,
        children: [
          NetworkImageWidget(
            image: photo,
            displayName: name,
            wt: 44.w,
            ht: 44.w,
            radius: 12.r,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CommonText(
                  string: name,
                  fontSize: 14.5.sp,
                  fontWeight: FontWeight.w600,
                  color: AppColors.woodsmoke,
                  overflow: TextOverflow.ellipsis,
                ),
                if (vehicleInfo.isNotEmpty)
                  CommonText(
                    string: vehicleInfo,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w300,
                    color: AppColors.manatee,
                    softWrap: true,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          HeaderIconButton(
            size: 40.w,
            radius: 14.r,
            color: AppColors.whiteColor,
            onTap: onMessage,
            child: CustomImage(image: IconAsset.chatBubble, wt: 18.w, ht: 18.w),
          ),
          if (onCall != null)
            HeaderIconButton(
              size: 40.w,
              radius: 14.r,
              color: AppColors.mainPrimaryColor,
              onTap: onCall!,
              child: CustomImage(
                image: IconAsset.phoneCall,
                wt: 18.w,
                ht: 18.w,
                color: AppColors.whiteColor,
              ),
            ),
        ],
      ),
    );
  }
}
