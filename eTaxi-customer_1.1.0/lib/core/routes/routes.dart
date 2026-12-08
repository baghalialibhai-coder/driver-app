import 'package:e_taxi/features/auth/screens/login_screen.dart';
import 'package:e_taxi/features/auth/screens/otpverify_screen.dart';
import 'package:e_taxi/features/auth/screens/register_screen.dart';
import 'package:e_taxi/features/auth/screens/set_password_screen.dart';
import 'package:e_taxi/features/auth/screens/term_service_screen.dart';
import 'package:e_taxi/features/dashboard/screens/dashboard_screen.dart';
import 'package:e_taxi/features/home/book_vehicle/screens/book_vehicle_screen.dart';
import 'package:e_taxi/features/home/cancel_request/screens/cancel_request_screen.dart';
import 'package:e_taxi/features/home/driver_details/screens/driver_details_screen.dart';
import 'package:e_taxi/features/home/home_map/screens/home_screen.dart';
import 'package:e_taxi/features/home/offer/screens/offer_screen.dart';
import 'package:e_taxi/features/home/pickup_point/screens/pickup_point_screen.dart';
import 'package:e_taxi/features/home/rate_driver/screens/rate_driver_screen.dart';
import 'package:e_taxi/features/home/report_issue/screens/report_issue_screen.dart';
import 'package:e_taxi/features/home/ride/screens/ride_tracking_screen.dart';
import 'package:e_taxi/features/home/search/screens/pickup_search_screen.dart';
import 'package:e_taxi/features/home/search/screens/destination_search_screen.dart';
import 'package:e_taxi/features/home/trip_details/screens/trip_details_screen.dart';
import 'package:e_taxi/features/onboarding/screens/onboarding_scrreen.dart';
import 'package:e_taxi/features/profile/screens/language_screen.dart';
import 'package:e_taxi/features/profile/screens/notification_screen.dart';
import 'package:e_taxi/features/profile/screens/profile_screen.dart';
import 'package:e_taxi/features/profile/screens/refer_earn_screen.dart';
import 'package:e_taxi/features/profile/screens/safety_screen.dart';
import 'package:e_taxi/features/trip/screens/ride_details_screen.dart';
import 'package:e_taxi/features/trip/screens/trip_screen.dart';
import 'package:e_taxi/features/wallet/screens/wallet_screen.dart';
import 'package:get/get.dart';

import 'package:e_taxi/features/auth/screens/forgot_pasword.dart';
import 'package:e_taxi/features/home/payment/screens/payment_selection_screen.dart';
import 'package:e_taxi/features/home/chat/screens/chat_screen.dart';
import 'package:e_taxi/features/profile/screens/edit_profile.dart';
import 'package:e_taxi/features/profile/screens/change_password_screen.dart';
import 'package:e_taxi/features/splash/screens/splash_screen.dart';
import 'package:e_taxi/features/trip/screens/chat_support.dart';

mixin Routes {
  static const defaultTransition = Transition.cupertino;

  static const String splash = '/splash';
  static const String onboarding = '/OnboardingScrreen';
  static const String loginScreen = '/LoginScreen';
  static const String otpVerifyScreen = '/OtpverifyScreen';
  static const String registerScreen = '/RegisterScreen';
  static const String termServiceScreen = '/TermServiceScreen';
  static const String dashboardScreen = '/DashboardScreen';
  static const String homeScreen = '/HomeScreen';
  static const String walletScreen = '/WalletScreen';
  static const String tripScreen = '/TripScreen';
  static const String profileScreen = '/profileScreen';
  static const String destinationSearchScreen = '/DestinationSearchScreen';
  static const String pickupSearchScreen = '/PickupSearchScreen';
  static const String bookVehicleScreen = '/BookVehicleScreen';
  static const String paymentSelectScreen = '/PaymentSelectScreen';
  static const String pickupPointScreen = '/PickupPointScreen';
  static const String offerScreen = '/OfferScreen';
  static const String rideTrackingScreen = '/RideTrackingScreen';
  static const String driverDetailsScreen = '/DriverDetailsScreen';
  static const String tripDetailsScreen = '/TripDetailsScreen';
  static const String cancelRequestScreen = '/CancelRequestScreen';
  static const String rateDriverScreen = '/RateDriverScreen';
  static const String reportIssueScreen = '/ReportIssueScreen';
  static const String rideDetailsScreen = '/RideDetailsScreen';
  static const String chatSupportScreen = '/ChatSupportScreen';
  static const String safetyScreen = '/SafetyScreen';
  static const String languageScreen = '/LanguageScreen';
  static const String notificationScreen = '/NotificationScreen';
  static const String referScreen = '/ReferScreen';
  static const String editProfileScreen = '/EditProfileScreen';
  static const String chatScreen = '/ChatScreen';
  static const String forgotPasswordScreen = '/ForgotPasswordScreen';
  static const String setPasswordScreen = '/SetPasswordScreen';
  static const String changePasswordScreen = '/ChangePasswordScreen';

  static List<GetPage<dynamic>> pages = [
    GetPage<dynamic>(name: splash, page: () => const SplashScreen()),
    GetPage<dynamic>(name: onboarding, page: () => OnboardingScreens()),
    GetPage<dynamic>(name: loginScreen, page: () => LoginScreen()),
    GetPage<dynamic>(name: otpVerifyScreen, page: () => OtpverifyScreen()),
    GetPage<dynamic>(name: registerScreen, page: () => RegisterScreen()),
    GetPage<dynamic>(name: termServiceScreen, page: () => TermServiceScreen()),

    GetPage<dynamic>(name: dashboardScreen, page: () => DashboardScreen()),
    GetPage<dynamic>(name: homeScreen, page: () => HomeScreen()),
    GetPage<dynamic>(name: walletScreen, page: () => WalletScreen()),

    GetPage<dynamic>(name: tripScreen, page: () => TripScreen()),
    GetPage<dynamic>(name: profileScreen, page: () => ProfileScreen()),

    GetPage<dynamic>(
      name: pickupSearchScreen,
      page: () => PickupSearchScreen(),
    ),
    GetPage<dynamic>(
      name: destinationSearchScreen,
      page: () => DestinationSearchScreen(),
    ),
    GetPage<dynamic>(name: bookVehicleScreen, page: () => BookVehicleScreen()),
    GetPage<dynamic>(
      name: paymentSelectScreen,
      page: () => PaymentSelectScreen(),
    ),
    GetPage<dynamic>(name: pickupPointScreen, page: () => PickupPointScreen()),
    GetPage<dynamic>(
      name: offerScreen,
      page: () => OfferScreen(
        offerCode: Get.parameters['offerCode'] ?? "",
        vehicleId: Get.parameters['vehicleId'] ?? "",
      ),
    ),
    GetPage<dynamic>(
      name: rideTrackingScreen,
      page: () => RideTrackingScreen(),
    ),
    GetPage<dynamic>(
      name: driverDetailsScreen,
      page: () => DriverDetailsScreen(),
    ),
    GetPage<dynamic>(name: tripDetailsScreen, page: () => TripDetailsScreen()),
    GetPage<dynamic>(
      name: cancelRequestScreen,
      page: () => CancelRequestScreen(),
    ),
    GetPage<dynamic>(name: rateDriverScreen, page: () => RateDriverScreen()),
    GetPage<dynamic>(name: reportIssueScreen, page: () => ReportIssueScreen()),
    GetPage<dynamic>(
      name: rideDetailsScreen,
      page: () => RideDetailsScreen(index: Get.parameters['index'] ?? "0"),
    ),

    GetPage<dynamic>(
      name: chatSupportScreen,
      page: () => ChatSupportScreen(
        bookingId: Get.parameters['bookingId'] ?? "",
        title: Get.parameters['title'] ?? "",
      ),
    ),

    GetPage<dynamic>(name: safetyScreen, page: () => SafetyScreen()),
    GetPage<dynamic>(name: languageScreen, page: () => LanguageScreen()),

    GetPage<dynamic>(name: referScreen, page: () => ReferEarnScreen()),

    GetPage<dynamic>(
      name: notificationScreen,
      page: () => NotificationScreen(),
    ),
    GetPage<dynamic>(name: editProfileScreen, page: () => EditProfileScreen()),
    GetPage<dynamic>(
      name: chatScreen,
      page: () => ChatScreen(bookingId: Get.parameters['bookingId'] ?? ""),
    ),
    GetPage<dynamic>(
      name: forgotPasswordScreen,
      page: () => ForgotPasswordScreen(),
    ),
    GetPage<dynamic>(name: setPasswordScreen, page: () => SetPasswordScreen()),
    GetPage<dynamic>(
      name: changePasswordScreen,
      page: () => ChangePasswordScreen(),
    ),
  ];
}
