import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/features/home/common/widgets/app_dialog.dart';
import 'package:e_taxi/features/home/common/utils/trip_share.dart';
import 'package:e_taxi/features/home/common/widgets/map_sheet_widgets.dart';
import 'package:e_taxi/features/home/common/widgets/ride_widgets.dart';

class DriverDetailsScreen extends StatefulWidget {
  const DriverDetailsScreen({super.key});

  @override
  State<DriverDetailsScreen> createState() => _DriverDetailsScreenState();
}

class _DriverDetailsScreenState extends State<DriverDetailsScreen> {
  @override
  Widget build(BuildContext context) {
    final data = riderBookingModel.value?.data;
    final driver = data?.driver;
    final vehicle = driver?.vehicle;
    final driverPhone = (driver?.phone ?? "").trim();
    return Scaffold(
      backgroundColor: AppColors.whiteColor,
      body: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop == false) {
            final result = await AppDialog.commonDialog(
              barrierDismissible: false,
              childs: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  CommonText(
                    string: AppConstant().appName,
                    fontWeight: FontWeight.w600,
                    fontSize: 26.sp,
                  ),
                  16.verticalSpace,
                  CommonText(
                    string: AppString.areYouSureGoBack.tr,
                    fontSize: 16.sp,
                    softWrap: true,
                  ),
                  24.verticalSpace,
                  CustomButton(
                    text: AppString.no.tr,
                    onTap: () {
                      Get.back(result: false);
                    },
                  ),
                  16.verticalSpace,
                  CustomButton(
                    text: AppString.yes.tr,
                    buttonColor: AppColors.transparent,
                    borderColor: AppColors.blackColor,
                    onTap: () {
                      Get.back(result: true);
                    },
                  ),
                ],
              ),
            );
            if (result) {
              Navigation.replaceAll(Routes.dashboardScreen);
            }
          }
        },
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _Header(onBack: Get.back),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 20.h),
                  child: Column(
                    spacing: 12.h,
                    children: [
                      _DriverProfile(
                        name: driver?.name ?? "",
                        phone: driver?.phone ?? "",
                        photo: driver?.profilePhoto ?? "",
                      ),
                      Padding(
                        padding: EdgeInsets.only(top: 8.h),
                        child: Row(
                          spacing: 9.w,
                          children: [
                            Expanded(
                              child: _StatTile(
                                value: driver?.rating ?? "",
                                label: AppString.rating.tr,
                                showStar: true,
                              ),
                            ),
                            Expanded(
                              child: _StatTile(
                                value: driver?.totalTrips ?? "",
                                label: AppString.trip.tr,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _InfoCard(
                        children: [
                          _InfoRow(
                            title: AppString.memberSince.tr,
                            value: vehicle?.year ?? "",
                          ),
                          _InfoRow(
                            title: AppString.vehicleModel.tr,
                            value: vehicle?.model ?? "",
                          ),
                          _InfoRow(
                            title: AppString.plateNumber.tr,
                            value: vehicle?.numberPlate ?? "",
                          ),
                        ],
                      ),
                      _InfoCard(
                        children: [
                          _AddressRow(
                            label: AppString.pickupFrom.tr,
                            address: data?.booking?.pickupAddress ?? "",
                            markerColor: AppColors.woodsmoke,
                          ),
                          _AddressRow(
                            label: AppString.destination.tr,
                            address: data?.booking?.dropoffAddress ?? "",
                            markerColor: AppColors.mainPrimaryColor,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(
          20.w,
          16.h,
          20.w,
          20.h + MediaQuery.paddingOf(context).bottom,
        ),
        decoration: BoxDecoration(
          color: AppColors.whiteColor,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30.r)),
          boxShadow: mapSheetShadow(),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12.h,
          children: [
            Row(
              spacing: 9.w,
              children: [
                Expanded(
                  child: RideContactButton(
                    icon: IconAsset.chatBubble,
                    label: AppString.message.tr,
                    onTap: Get.find<HomeController>().openBookingChat,
                  ),
                ),
                if (driverPhone.isNotEmpty)
                  Expanded(
                    child: RideContactButton(
                      icon: IconAsset.phoneCall,
                      label: AppString.call.tr,
                      onTap: () {
                        Utils().launchDialer(driverPhone);
                      },
                    ),
                  ),
                Expanded(
                  child: RideContactButton(
                    icon: IconAsset.shareTrip,
                    label: AppString.share.tr,
                    onTap: () => TripShare.share(context, data),
                  ),
                ),
              ],
            ),
            PrimaryGlowButton(
              label: AppString.continueString.tr,
              onTap: Get.back,
              height: 50.h,
              radius: 16.r,
              fontSize: 15.sp,
              shadowOffsetY: 14,
              shadowBlur: 30,
              shadowSpread: -12,
            ),
          ],
        ),
      ),
    );
  }
}

/// Grey back button and the "Driver details" title.
class _Header extends StatelessWidget {
  const _Header({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return RideHeaderBar(
      children: [
        HeaderBackButton(onTap: onBack),
        Expanded(
          child: CommonText(
            string: AppString.driverDetails.tr,
            fontSize: 17.sp,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.34,
            color: AppColors.woodsmoke,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Large rounded photo with the primary check badge, name and phone.
class _DriverProfile extends StatelessWidget {
  const _DriverProfile({
    required this.name,
    required this.phone,
    required this.photo,
  });

  final String name;
  final String phone;
  final String photo;

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: 4.h,
      children: [
        VerifiedDriverAvatar(
          photo: photo,
          name: name,
          size: 84.w,
          radius: 24.r,
          badgeSize: 28.w,
          checkSize: 12.w,
          badgeOverflow: Offset(6.w, 6.w),
        ),
        Padding(
          padding: EdgeInsets.only(top: 8.h),
          child: CommonText(
            string: name,
            fontSize: 19.sp,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.38,
            color: AppColors.woodsmoke,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (phone.isNotEmpty)
          CommonText(
            string: phone,
            fontSize: 13.sp,
            fontWeight: FontWeight.w300,
            color: AppColors.manatee,
          ),
      ],
    );
  }
}

/// Grey tile with a big value and a small caption underneath.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.value,
    required this.label,
    this.showStar = false,
  });

  final String value;
  final String label;
  final bool showStar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 14.h, horizontal: 12.w),
      decoration: BoxDecoration(
        color: AppColors.surfaceGrey,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        spacing: 4.h,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 5.w,
            children: [
              if (showStar)
                CustomImage(
                  image: IconAsset.ratingStar,
                  wt: 15.w,
                  ht: 15.w,
                  color: AppColors.mainPrimaryColor,
                ),
              Flexible(
                child: CommonText(
                  string: value.isEmpty ? "-" : value,
                  fontSize: 19.sp,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.38,
                  color: AppColors.woodsmoke,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          CommonText(
            string: label.toUpperCase(),
            fontSize: 10.5.sp,
            fontWeight: FontWeight.w400,
            letterSpacing: 1.05,
            color: AppColors.manatee,
          ),
        ],
      ),
    );
  }
}

/// White card with a 1px border; children are separated by thin dividers.
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      decoration: BoxDecoration(
        color: AppColors.whiteColor,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: AppColors.athensGray),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: AppColors.athensGray,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 14.h),
      child: Row(
        spacing: 12.w,
        children: [
          Expanded(
            child: CommonText(
              string: title,
              fontSize: 12.5.sp,
              fontWeight: FontWeight.w300,
              color: AppColors.manatee,
            ),
          ),
          Flexible(
            child: CommonText(
              string: value.isEmpty ? "-" : value,
              fontSize: 13.5.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.woodsmoke,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Small coloured square marker, caption and the address.
class _AddressRow extends StatelessWidget {
  const _AddressRow({
    required this.label,
    required this.address,
    required this.markerColor,
  });

  final String label;
  final String address;
  final Color markerColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 14.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12.w,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 4.h),
            child: PlaceSquareMarker(color: markerColor),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3.h,
              children: [
                CommonText(
                  string: label,
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w300,
                  color: AppColors.manatee,
                ),
                CommonText(
                  string: address,
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w500,
                  color: AppColors.woodsmoke,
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
