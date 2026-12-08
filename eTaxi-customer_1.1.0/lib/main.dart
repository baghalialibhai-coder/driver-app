import 'dart:async';

import 'package:e_taxi/features/splash/controller/settings_controller.dart';
import 'package:e_taxi/features/splash/models/language_model.dart';
import 'package:e_taxi/features/splash/repositories/settings_service.dart';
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

import 'package:e_taxi/core/localization/app_translations.dart';
import 'package:e_taxi/core/notification/firebase_notification_service.dart';
import 'package:e_taxi/firebase_options.dart';

// Every language Flutter's built-in Material/Widgets localizations ship
// translations for, used only until SettingsController.languages (the
// backend-driven list) has loaded for the first time — SettingsController.languages
// starts empty on every cold start (no local cache), so this runs on every
// launch, not just the first ever. A comprehensive fallback (rather than a
// hand-picked one) means a dynamically-added language resolves correctly
// from the first frame: Flutter's basicLocaleListResolution re-resolves
// even an explicitly-set `locale` against `supportedLocales`, silently
// substituting `supportedLocales.first` (English) for any requested locale
// it can't match — so a hand-picked list would show English chrome/text
// direction for any language outside it until the network call completes.
final List<Locale> _fallbackSupportedLocales = <Locale>[
  const Locale('en', 'US'),
  ...kMaterialSupportedLanguages.where((code) => code != 'en').map(Locale.new),
];

Locale _localeFromLanguage(LanguageModel language) =>
    Utils.resolveLocale(language.code, countryCode: language.countryCode);

Future<void> _safely(Future<void> Function() task) async {
  try {
    await task();
  } catch (_) {}
}

Future<void> initializeDeferredServices() async {
  // These three chains are independent of one another, so run them
  // concurrently instead of awaiting each in sequence.
  await Future.wait([
    _safely(() async {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      final notification = FireBaseNotification();
      await Future.wait([
        notification.setUpLocalNotification(),
        notification.firebaseCloudMessagingLSetup(),
      ]);
    }),
    _safely(Utils().warmUpMapMarkers),
  ]);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await AppPreference.initMySharedPreferences();
  SettingsService.restoreCachedBranding();
  SettingsController.to;

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: AppColors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );

  // No extra hold here: SplashScreen already shows the logo for a minimum
  // time while settings and language load.
  runApp(const MyApp());

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(initializeDeferredServices());
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final savedCode = AppPreference.getLanguage();
    final initialLocale = Locale(
      savedCode,
      AppTranslations.defaultCountryCodeFor(savedCode),
    );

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
            title: AppConstant().appName,
            debugShowCheckedModeBanner: false,
            translations: AppTranslations(),
            locale: Get.locale ?? initialLocale,
            fallbackLocale: const Locale(Constants.defaultLanguageCode, 'US'),
            supportedLocales: supportedLocales,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: AppTheme.theme,
            initialRoute: Routes.splash,
            getPages: Routes.pages,
            defaultTransition: Routes.defaultTransition,
            builder: (context, child) => GestureDetector(
              onTap: () => Utils.hideKeyboardInApp(context),
              child: child,
            ),
          );
        });
      },
    );
  }
}
