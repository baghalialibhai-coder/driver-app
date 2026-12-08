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

/// Bottom sheet shown over the map while the driver is heading to (or waiting
/// at) the pickup: countdown + PIN header, driver card, contact actions,
/// pickup row and cancel button.
class DriverArrivingSheet extends StatelessWidget {
  const DriverArrivingSheet({
    super.key,
    required this.timerLabel,
    required this.timerSeconds,
    required this.pin,
    required this.driverName,
    required this.driverPhoto,
    required this.rating,
    required this.vehicleInfo,
    required this.vehicleIcon,
    required this.numberPlate,
    required this.pickupAddress,
    required this.onDriverTap,
    required this.onMessage,
    this.onCall,
    required this.onSafety,
    required this.onCancel,
  });

  final String timerLabel;

  /// Seconds left on the countdown; null shows "--:--" (not known yet).
  final int? timerSeconds;
  final String pin;
  final String driverName;
  final String driverPhoto;
  final String rating;
  final String vehicleInfo;
  final String vehicleIcon;
  final String numberPlate;
  final String pickupAddress;
  final VoidCallback onDriverTap;
  final VoidCallback onMessage;

  /// Null when the driver has no phone number; the Call button is hidden.
  final VoidCallback? onCall;
  final VoidCallback onSafety;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final topRadius = BorderRadius.vertical(top: Radius.circular(30.r));
    return Container(
      decoration: BoxDecoration(
        color: AppColors.whiteColor,
        borderRadius: topRadius,
        boxShadow: mapSheetShadow(),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TimerPinHeader(
            label: timerLabel,
            value: timerSeconds == null ? "--:--" : formatClock(timerSeconds!),
            pin: pin,
            radius: topRadius,
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              20.w,
              16.h,
              20.w,
              20.h + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              spacing: 12.h,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onDriverTap,
                  child: _DriverCard(
                    name: driverName,
                    photo: driverPhoto,
                    rating: rating,
                    vehicleInfo: vehicleInfo,
                    vehicleIcon: vehicleIcon,
                    numberPlate: numberPlate,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(top: 4.h),
                  child: Row(
                    spacing: 9.w,
                    children: [
                      Expanded(
                        child: RideContactButton(
                          icon: IconAsset.chatBubble,
                          label: AppString.message.tr,
                          onTap: onMessage,
                        ),
                      ),
                      if (onCall != null)
                        Expanded(
                          child: RideContactButton(
                            icon: IconAsset.phoneCall,
                            label: AppString.call.tr,
                            onTap: onCall!,
                          ),
                        ),
                      Expanded(
                        child: RideContactButton(
                          icon: IconAsset.safetyOutline,
                          label: AppString.safety.tr,
                          onTap: onSafety,
                        ),
                      ),
                    ],
                  ),
                ),
                _PickupRow(address: pickupAddress),
                OutlinedTapBox(
                  height: 50.h,
                  onTap: onCancel,
                  child: Center(
                    child: CommonText(
                      string: AppString.cancel.tr,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w500,
                      color: AppColors.manatee,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// White "Safety" pill that floats over the top-right of the map.
class DriverArrivingSafetyButton extends StatelessWidget {
  const DriverArrivingSafetyButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14.r);
    final primary = AppColors.mainPrimaryColor;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: mapFloatingShadow(),
      ),
      child: Material(
        color: AppColors.whiteColor,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 40.w,
            padding: EdgeInsets.symmetric(horizontal: 14.w),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 7.w,
              children: [
                CustomImage(
                  image: IconAsset.safetyOutline,
                  wt: 17.w,
                  ht: 17.w,
                  color: primary,
                ),
                CommonText(
                  string: AppString.safety.tr,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  color: primary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Dark strip: "Arriving in 4:06" on the left, 4-digit ride PIN on the right.
class _TimerPinHeader extends StatelessWidget {
  const _TimerPinHeader({
    required this.label,
    required this.value,
    required this.pin,
    required this.radius,
  });

  final String label;
  final String value;
  final String pin;
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) {
    final captionColor = AppColors.whiteColor.withValues(alpha: 0.5);
    return Container(
      height: 64.h,
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      decoration: BoxDecoration(
        color: AppColors.woodsmoke,
        borderRadius: radius,
      ),
      child: Row(
        spacing: 12.w,
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3.h,
              children: [
                CommonText(
                  string: label.toUpperCase(),
                  fontSize: 10.5.sp,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 1.05,
                  color: captionColor,
                  overflow: TextOverflow.ellipsis,
                ),
                CommonText(
                  string: value,
                  fontSize: 19.sp,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.38,
                  color: AppColors.whiteColor,
                ),
              ],
            ),
          ),
          if (pin.isNotEmpty)
            Row(
              spacing: 9.w,
              children: [
                CommonText(
                  string: AppString.pin.tr.toUpperCase(),
                  fontSize: 10.5.sp,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 1.05,
                  color: captionColor,
                ),
                Row(
                  spacing: 5.w,
                  children: [
                    for (final digit in pin.split(''))
                      Container(
                        width: 26.w,
                        height: 32.h,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.whiteColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: CommonText(
                          string: digit,
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w600,
                          color: AppColors.whiteColor,
                        ),
                      ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DriverCard extends StatelessWidget {
  const _DriverCard({
    required this.name,
    required this.photo,
    required this.rating,
    required this.vehicleInfo,
    required this.vehicleIcon,
    required this.numberPlate,
  });

  final String name;
  final String photo;
  final String rating;
  final String vehicleInfo;
  final String vehicleIcon;
  final String numberPlate;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 13.w,
      children: [
        VerifiedDriverAvatar(
          photo: photo,
          name: name,
          size: 54.w,
          radius: 16.r,
          badgeSize: 24.w,
          checkSize: 10.w,
          badgeOverflow: Offset(5.w, 9.w),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4.h,
            children: [
              Row(
                spacing: 7.w,
                children: [
                  Flexible(
                    child: CommonText(
                      string: name,
                      fontSize: 16.5.sp,
                      fontWeight: FontWeight.w600,
                      color: AppColors.woodsmoke,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (rating.isNotEmpty) DriverRatingChip(rating: rating),
                ],
              ),
              if (vehicleInfo.isNotEmpty)
                CommonText(
                  string: vehicleInfo,
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w300,
                  color: AppColors.manatee,
                  softWrap: true,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 5.h,
          children: [
            NetworkImageWidget(
              image: vehicleIcon,
              wt: 63.w,
              ht: 43.w,
              boxFit: BoxFit.contain,
              errorWidget: CustomImage(
                image: IconAsset.car,
                wt: 63.w,
                ht: 43.w,
                fit: BoxFit.contain,
              ),
            ),
            if (numberPlate.isNotEmpty)
              Container(
                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 3.h),
                decoration: BoxDecoration(
                  color: AppColors.surfaceGrey,
                  borderRadius: BorderRadius.circular(6.r),
                ),
                child: CommonText(
                  string: numberPlate,
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.22,
                  color: AppColors.woodsmoke,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _PickupRow extends StatelessWidget {
  const _PickupRow({required this.address});

  final String address;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46.h,
      padding: EdgeInsets.symmetric(horizontal: 14.w),
      decoration: BoxDecoration(
        color: AppColors.surfaceGrey,
        borderRadius: BorderRadius.circular(14.r),
      ),
      child: Row(
        spacing: 10.w,
        children: [
          const PlaceSquareMarker(color: AppColors.woodsmoke),
          Expanded(
            child: CommonText(
              string: AppString.pickupWithAddress.trParams({
                'address': address,
              }),
              fontSize: 12.5.sp,
              fontWeight: FontWeight.w400,
              color: AppColors.woodsmoke,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
