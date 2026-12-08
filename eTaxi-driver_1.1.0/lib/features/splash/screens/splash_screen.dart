import 'dart:async';

import 'package:e_taxi/core/notification/firebase_notification_new.dart';
import 'package:e_taxi/features/splash/controller/settings_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/network/network_info.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late final settingsController = SettingsController.to;

  static const Duration _minSplashDuration = Duration(milliseconds: 1200);

  @override
  void initState() {
    super.initState();
    NetworkInfo.setListener();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startAppFlow();
    });
  }

  Future<void> _startAppFlow() async {
    await Future.wait([
      Future.delayed(_minSplashDuration),
      settingsController.fetchAndApply(),
    ]);
    if (!mounted) return;

    await _navigation();
  }

  Future<void> _navigation() async {
    final onboarding = AppPreference.getBoolean(AppPreference.onboardingDone);

    if (onboarding == false) {
      Navigation.replace(Routes.onboardingScreen);
      return;
    }

    final userToken = AppPreference.getString(AppPreference.userToken);
    if (userToken.isEmpty) {
      Navigation.replace(Routes.registerScreen);
      return;
    }
    unawaited(FireBaseNotification().notificationPermission());

    final step = AppPreference.getInt(AppPreference.userStep);
    if (step != RegistrationStep.home.value) {
      Navigation.replace(Routes.registerScreen);
      return;
    }

    final profileApprove = AppPreference.getBoolean(
      AppPreference.profileApprove,
    );
    if (!profileApprove) {
      Navigation.replace(Routes.accountDeActiveScreen);
      return;
    }

    final pendingReview = AppPreference.getString(
      AppPreference.pendingReviewData,
    );
    if (pendingReview.isNotEmpty) {
      Navigation.replaceAll(Routes.homeScreen);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (Get.currentRoute == Routes.reviewScreen) return;
        Navigation.pushNamed(Routes.reviewScreen);
      });
    } else {
      Navigation.replace(Routes.homeScreen);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.mainPrimaryColor,
      body: Center(
        child: ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(6)),
          child: CustomImage(
            image: ImagesAsset.logoSplash,
            ht: 180.h,
            wt: 180.h,
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }
}
