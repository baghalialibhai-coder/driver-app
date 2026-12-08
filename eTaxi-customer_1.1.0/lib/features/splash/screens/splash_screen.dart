import 'package:e_taxi/features/splash/controller/settings_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:e_taxi/core/network/network_info.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const Duration _minSplashDuration = Duration(milliseconds: 1500);

  @override
  void initState() {
    super.initState();
    NetworkInfo.setListener();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final languageFuture = restoreSavedLanguage();

      Future.delayed(_minSplashDuration, () async {
        await languageFuture;
        if (!mounted) return;
        redirect();
      });
    });
  }

  Future<void> restoreSavedLanguage() async {
    // Delegates entirely to SettingsController.fetchAndApply(), the single
    // canonical "restore the app's language at startup" flow (fetch
    // settings, match the saved code against the active list, apply — with
    // its own offline/cache fallback if the settings API is unreachable).
    await SettingsController.to.fetchAndApply();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> redirect() async {
    if (!AppPreference.getBoolean(AppPreference.onboardingDone)) {
      Navigation.replace(Routes.onboarding);
    } else if (AppPreference.isLoggedIn()) {
      Navigation.replaceAll(Routes.dashboardScreen);
    } else {
      Navigation.replaceAll(Routes.loginScreen);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.mainPrimaryColor,
      body: Center(
        child: CustomImage(
          image: ImagesAsset.logoSplash,
          wt: 200.w,
          ht: 200.w,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}
