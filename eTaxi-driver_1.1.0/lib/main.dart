import 'dart:async';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/theme/app_theme.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:e_taxi/core/localization/localization.dart';
import 'package:e_taxi/core/notification/firebase_notification_new.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/splash/controller/settings_controller.dart';
import 'package:e_taxi/features/splash/models/settings_model.dart';
import 'package:e_taxi/firebase_options.dart';

// Used only until the backend language list (SettingsController.languages)
// has loaded for the first time. Built from Flutter's own Material-supported
// language set (not a hand-picked list) so a backend language added outside
// the original 6 still resolves its own Localizations.locale during this
// pre-load window instead of silently falling back to English.
final List<Locale> _fallbackSupportedLocales = [
  const Locale('en', 'US'),
  ...kMaterialSupportedLanguages.map(Locale.new),
];

Locale _localeFromLanguage(LanguageModel language) {
  return Utils.resolveLocale(language.code, countryCode: language.countryCode);
}

Future updateLocal() async {
  final code = AppPreference.getLanguage();
  return Utils.updateLanguageByCode(
    code.isNotEmpty ? code : Constants.defaultLanguageCode,
  );
}

Future<void> _initializeDeferredStartup() async {
  await FireBaseNotification().setUpLocalNotification();
  await FireBaseNotification().firebaseCloudMessagingLSetup();
  await Future.wait([Utils().setCurrentMarker(), Utils().setCarMarker()]);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Future.wait<void>([
    if (Firebase.apps.isEmpty)
      Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform),
    GoogleSignIn.instance.initialize(),
    AppPreference.initMySharedPreferences(),
  ]);

  final cachedPrimary = AppPreference.getString(AppPreference.appPrimaryColor);
  if (cachedPrimary.isNotEmpty) {
    Constants().appPrimaryColor = cachedPrimary;
    AppColors.applyPrimaryColor(cachedPrimary);
  }

  FireBaseNotification.registerBackgroundHandler();

  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: AppColors.transparent,
      statusBarBrightness: Brightness.light,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  SettingsController.to;

  final local = await updateLocal();
  runApp(MyApp(initialLocale: local));

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_initializeDeferredStartup());
  });
}

class MyApp extends StatelessWidget {
  final Locale initialLocale;

  const MyApp({required this.initialLocale, super.key});

  @override
  Widget build(BuildContext context) {
    final settingsController = SettingsController.to;

    return ScreenUtilInit(
      designSize: const Size(390, 844),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (_, child) {
        return Obx(() {
          final dynamicLocales = settingsController.languages
              .map(_localeFromLanguage)
              .toSet()
              .toList();
          final supportedLocales = dynamicLocales.isNotEmpty
              ? dynamicLocales
              : _fallbackSupportedLocales;

          return GetMaterialApp(
            debugShowCheckedModeBanner: false,
            translations: Languages(),

            locale: Get.locale ?? initialLocale,

            fallbackLocale: const Locale(Constants.defaultLanguageCode, 'US'),
            supportedLocales: supportedLocales,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],

            initialBinding: AppBidding(),

            theme: AppTheme.lightTheme,
            initialRoute: Routes.splash,
            getPages: Routes.pages,
            defaultTransition: Routes.defaultTransition,
            routingCallback: (routing) {
              if (!Get.isRegistered<HomeController>()) return;
              Get.find<HomeController>().onNavigationRouteChanged();
            },
            builder: (context, child) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    onTap: () {
                      Utils.hideKeyboardInApp(context);
                    },
                    child: child,
                  ),
                ],
              );
            },
          );
        });
      },
    );
  }
}

class AppBidding extends Bindings {
  @override
  void dependencies() {}
}
