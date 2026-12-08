import 'dart:async';
import 'dart:convert';

import 'package:e_taxi/utils/location_utils.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';

class TripConfirmationScreen extends StatefulWidget {
  const TripConfirmationScreen({super.key});

  @override
  State<TripConfirmationScreen> createState() => _TripConfirmationScreenState();
}

class _TripConfirmationScreenState extends State<TripConfirmationScreen> {
  final homeController = Get.find<HomeController>();
  RxBool isPop = false.obs;

  void _goHomeReadyForNextRide() {
    homeController.prepareForNextRide();
    unawaited(homeController.accountController.getUserData());
    unawaited(homeController.accountController.getPerformanceData());
    Navigation.replaceAll(Routes.homeScreen);
  }

  Future<void> _goOfflineAndHome() async {
    homeController.prepareForNextRide();

    homeController.isOnline.value = false;
    await AppPreference.setBoolean(AppPreference.driverIsOnline, value: false);
    homeController.accountController.userModel.update((val) {
      val?.isOnline = '0';
    });
    final profile = homeController.accountController.userModel.value;
    if (profile != null) {
      AppPreference.setProfileModel(jsonEncode(profile.toJson()));
    }

    final latLng =
        LocationService().currentUserLatLg.value ?? const LatLng(0, 0);
    try {
      await homeController.userOnlineOffline(
        latLng,
        screenRedirect: false,
        onlineOffline: 0,
      );
    } catch (_) {}

    if (!mounted) return;
    Navigation.replaceAll(Routes.homeScreen);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: isPop.value,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop == false) {
          isPop.value = true;
          _goHomeReadyForNextRide();
        }
      },
      child: Scaffold(
        body: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            CustomImage(image: ImagesAsset.confirmRide),
            CommonText(
              string: AppString.tripCompletedSuccessFully.tr,
              softWrap: true,
              textAlign: TextAlign.center,
              fontWeight: FontWeight.w500,
              fontSize: 16.sp,
            ),
            4.verticalSpace,
            CommonText(
              string: AppString.yourSummeryRecord.tr,
              softWrap: true,
              textAlign: TextAlign.center,
              fontWeight: FontWeight.w500,
            ),
          ],
        ).paddingSymmetric(horizontal: 16.w),
        bottomNavigationBar: SafeArea(
          bottom: Utils().checkPlatForm,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomButton(
                text: AppString.readyForNextRide.tr,
                onTap: _goHomeReadyForNextRide,
              ),
              16.verticalSpace,
              CustomButton(
                text: AppString.goOffline.tr,
                buttonColor: AppColors.transparent,
                borderColor: AppColors.blackColor,
                onTap: _goOfflineAndHome,
              ),
            ],
          ).paddingAll(16.w),
        ),
      ),
    );
  }
}
