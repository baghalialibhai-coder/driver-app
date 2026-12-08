import 'dart:async';
import 'dart:developer';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';

class NetworkInfo {
  static final Connectivity _connectivity = Connectivity();
  static RxBool isTryAgainLoading = false.obs;
  static StreamSubscription<List<ConnectivityResult>>? _subscription;

  static const String _noInternetRoute = '/NoInternetScreen';

  // Treat anything other than an explicit "none" as online (wifi/mobile,
  // but also ethernet/vpn/bluetooth etc.) rather than allow-listing
  // wifi/mobile only, which misreported those other transports as offline.
  static bool _hasConnection(List<ConnectivityResult> result) {
    return result.isNotEmpty && !result.contains(ConnectivityResult.none);
  }

  static Future<bool> checkInternet({bool showPopUp = false}) async {
    final List<ConnectivityResult> connectivityResult = await _connectivity
        .checkConnectivity();
    final bool isNetworkAvailable = _hasConnection(connectivityResult);
    if (showPopUp && (!isNetworkAvailable)) {
      if (Get.currentRoute != _noInternetRoute) {
        // Pinned explicitly rather than relying on GetX's runtimeType-based
        // auto-naming for an unnamed route, which isn't guaranteed stable
        // across build modes and would silently break every
        // Get.currentRoute == _noInternetRoute check below.
        Get.to(
          () => NoInternetScreen(),
          routeName: _noInternetRoute,
          transition: Transition.fadeIn,
        );
      }
    }
    log("checkInternet: $isNetworkAvailable");
    return isNetworkAvailable;
  }

  static void setListener() {
    checkInternet(showPopUp: true);
    // Cancel any previous listener first — calling this more than once
    // (e.g. re-entering the splash flow) would otherwise stack duplicate
    // listeners, each independently pushing/popping NoInternetScreen.
    _subscription?.cancel();
    _subscription = _connectivity.onConnectivityChanged.listen((
      List<ConnectivityResult> result,
    ) {
      log("onConnectivityChanged: $result");
      if (_hasConnection(result)) {
        if (Get.currentRoute == _noInternetRoute) {
          Get.back();
        }
      } else {
        if (Get.currentRoute != _noInternetRoute) {
          Get.to(
            () => NoInternetScreen(),
            routeName: _noInternetRoute,
            transition: Transition.fadeIn,
          );
        }
      }
    });
  }

  static void dispose() {
    _subscription?.cancel();
    _subscription = null;
  }
}

class NoInternetScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.whiteGrey,
        body: Container(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CustomImage(image: ImagesAsset.noInternet),
              24.verticalSpace,
              CommonText(
                string: AppString.noInternetConnection.tr,
                fontWeight: FontWeight.w700,
                fontSize: 18.sp,
                textAlign: TextAlign.center,
                softWrap: true,
              ),
              12.verticalSpace,
              CommonText(
                string: AppString.unableToConnectToTheNetwork.tr,
                fontWeight: FontWeight.w500,
                fontSize: 14.sp,
                textAlign: TextAlign.center,
                softWrap: true,
              ),
              12.verticalSpace,
              Obx(
                () => CustomButton(
                  text: AppString.tryAgain.tr,
                  isLoader: NetworkInfo.isTryAgainLoading.value,
                  onTap: NetworkInfo.isTryAgainLoading.value == true
                      ? null
                      : () async {
                          NetworkInfo.isTryAgainLoading(true);
                          final bool isNetworkAvailable =
                              await NetworkInfo.checkInternet();
                          if (isNetworkAvailable) {
                            if (Get.currentRoute ==
                                NetworkInfo._noInternetRoute) {
                              Get.back();
                            }
                          }
                          await Future.delayed(
                            const Duration(milliseconds: 1000),
                          );
                          NetworkInfo.isTryAgainLoading(false);
                        },
                ).paddingAll(16.w),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
