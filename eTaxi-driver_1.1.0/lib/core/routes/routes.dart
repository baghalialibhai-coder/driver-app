import 'package:e_taxi/features/account/screens/account_screen.dart';
import 'package:e_taxi/features/account/screens/edit_profile.dart';
import 'package:e_taxi/features/account/screens/change_password_screen.dart';
import 'package:e_taxi/features/auth/bindding/auth_bindind.dart';
import 'package:e_taxi/features/auth/screens/account_review.dart';
import 'package:e_taxi/features/auth/screens/auth/otp_verify_screen.dart';
import 'package:e_taxi/features/auth/screens/auth/register_screen.dart';
import 'package:e_taxi/features/auth/screens/auth/set_password_screen.dart';
import 'package:e_taxi/features/auth/screens/document_screen.dart';
import 'package:e_taxi/features/auth/screens/location_setup/location_set_screen.dart';
import 'package:e_taxi/features/auth/screens/location_setup/manual_location_screen.dart';
import 'package:e_taxi/features/auth/screens/profile_setup_screen.dart';
import 'package:e_taxi/features/auth/screens/uploading_screen.dart';
import 'package:e_taxi/features/auth/screens/vehicle_setup_screen.dart';
import 'package:e_taxi/features/home/account_status/screens/account_deactive_screen.dart';
import 'package:e_taxi/features/home/payment/screens/cash_collect_screen.dart';
import 'package:e_taxi/features/home/chat/screens/chat_screen.dart';
import 'package:e_taxi/features/home/home_map/screens/home_screen.dart';
import 'package:e_taxi/features/home/rate_rider/screens/review_screen.dart';
import 'package:e_taxi/features/onboarding/screens/onboarding_screen.dart';
import 'package:e_taxi/features/trip_activity/screens/trip_activity_screen.dart';
import 'package:e_taxi/features/wallet/screens/earning_screen.dart';
import 'package:get/get.dart';

import 'package:e_taxi/features/account/screens/documentScreen.dart';
import 'package:e_taxi/features/account/screens/driver_preference.dart';
import 'package:e_taxi/features/account/screens/language_screen.dart';
import 'package:e_taxi/features/account/screens/notification_screen.dart';
import 'package:e_taxi/features/account/screens/preference_screen.dart';
import 'package:e_taxi/features/account/screens/refer_earn_screen.dart';
import 'package:e_taxi/features/account/screens/save_location_screen.dart';
import 'package:e_taxi/features/account/widgets/search_address.dart';
import 'package:e_taxi/features/auth/screens/forgot_pasword.dart';
import 'package:e_taxi/features/help_center/screens/helpcenter_screen.dart';
import 'package:e_taxi/features/help_center/screens/raise_ticket.dart';
import 'package:e_taxi/features/home/cancel_request/screens/cancel_request_screen.dart';
import 'package:e_taxi/features/home/ride/screens/navigation_screen.dart';
import 'package:e_taxi/features/home/ride/screens/customer_otp_verify_screen.dart';
import 'package:e_taxi/features/home/ride/screens/trip_confirmation_screen.dart';
import 'package:e_taxi/features/incentive/screens/incentive_screen.dart';
import 'package:e_taxi/features/onboarding/binding.dart';
import 'package:e_taxi/features/splash/screens/splash_screen.dart';
import 'package:e_taxi/features/subscription/screens/subscription_history_screen.dart';
import 'package:e_taxi/features/subscription/screens/subscription_screen.dart';
import 'package:e_taxi/features/trip_activity/screens/trip_activity_details.dart';
import 'package:e_taxi/features/trip_activity/screens/trip_support.dart';
import 'package:e_taxi/features/wallet/screens/add_bank_account.dart';
import 'package:e_taxi/features/wallet/screens/earning_transaction_details_screen.dart';
import 'package:e_taxi/features/wallet/screens/earning_transaction_screen.dart';
import 'package:e_taxi/features/wallet/screens/wallet_report.dart';
import 'package:e_taxi/features/wallet/screens/wallet_transaction_details_screen.dart';
import 'package:e_taxi/features/wallet/screens/wallet_transaction_screen.dart';

mixin Routes {
  // Cupertino auto-mirrors its slide direction under RTL Directionality,
  // unlike rightToLeft/leftToRight which are hardcoded offset tweens — needed
  // since the app supports Arabic.
  static const defaultTransition = Transition.cupertino;

  static const String splash = '/splash';
  static const String onboardingScreen = '/OnboardingScreen';
  static const String registerScreen = '/RegisteSrcreen';
  static const String otpVerifyScreen = '/OtpVerifyScreen';
  static const String setPasswordScreen = '/SetPasswordScreen';
  static const String locationSetScreen = '/LocationSetScreen';
  static const String manualLocationScreen = '/ManualLocationScreen';
  static const String profileSetUpScreen = '/ProfileSetUpScreen';
  static const String vehicleSetupScreen = '/VehicleSetupScreen';
  static const String accountReview = '/AccountReviewScreen';
  static const String documentScreen = '/DocumentScreen';
  static const String uploadScreen = '/UploadScreen';
  static const String tripActivityScreen = '/TripActivityScreen';
  static const String homeScreen = '/HomeScreen';
  static const String accountDeActiveScreen = '/AccountDeactiveScreen';
  static const String tripActivityDetailScreen = '/TripActivityDetails';
  static const String tripSupportScreen = '/TripSupportScreen';
  static const String earningScreen = '/EarningScreen';
  static const String accountScreen = '/AccountScreen';
  // No redirection code navigates to this route currently.
  static const String cancelRequestScreen = '/CancelRequestscreen';
  static const String mapNavigationScreen = '/MapNavigationScreen';
  static const String customerOtpVerify = '/CustomerOtpVerify';
  static const String cashCollectScreen = '/CashCollectScreen';
  static const String reviewScreen = '/ReviewScreen';
  static const String tripConfirmationScreen = '/TripConfirmationScreen';
  static const String editProfileScreen = '/EditProfileScreen';
  static const String changePasswordScreen = '/ChangePasswordScreen';
  static const String referEarnScreen = '/ReferEarnScreen';
  static const String languageScreen = '/LanguageScreen';
  static const String documentProfileScreen = '/DocumentProfileScreen';
  static const String bankAccountAddScreen = '/BankAccountAddScreen';
  static const String walletTransactionScreen = '/WalletTransactionScreen';
  static const String earningTransactionScreen = '/EarningTransactionScreen';
  static const String earningDetailsScreen = '/EarningDetailsScreen';
  static const String walletDetailsScreen = '/WalletDetailsScreen';
  static const String walletReportScreen = '/WalletReportScreen';
  static const String searchAddressScreen = '/SearchAddressScreen';
  static const String saveLocationScreen = '/SaveLocationScreen';
  static const String helpCenterScreen = '/HelpCenterScreen';
  // No redirection code navigates to this route currently.
  static const String driverPreference = '/DriverPreference';
  static const String preferenceScreen = '/PreferenceScreen';
  static const String notificationScreen = '/NotificationScreen';
  static const String chatScreen = '/ChatScreen';
  static const String forgotPasswordScreen = '/ForgotPasswordScreen';
  static const String incentiveScreen = '/IncentiveScreen';
  static const String raiseTickerScreen = '/RaiseTickerScreen';
  static const String subscriptionScreen = '/SubscriptionScreen';
  static const String subscriptionHistoryScreen = '/SubscriptionHistoryScreen';

  static List<GetPage<dynamic>> pages = [
    GetPage<dynamic>(
      name: splash,
      page: () => const SplashScreen(),
    ),
    GetPage<dynamic>(
      name: onboardingScreen,
      page: () => const OnboardingScreen(),
      bindings: [OnboardingBinding()],
    ),
    GetPage<dynamic>(
      name: registerScreen,
      page: () => const RegisterScreen(),
      bindings: [AuthBinding()],
    ),
    GetPage<dynamic>(
      name: otpVerifyScreen,
      page: () => const OtpVerifyScreen(),
    ),
    GetPage<dynamic>(
      name: setPasswordScreen,
      page: () => const SetPasswordScreen(),
    ),
    GetPage<dynamic>(
      name: locationSetScreen,
      page: () => const LocationSetScreen(),
    ),
    GetPage<dynamic>(
      name: manualLocationScreen,
      page: () => const ManualLocationScreen(),
    ),
    GetPage<dynamic>(
      name: profileSetUpScreen,
      page: () => const ProfileSetupScreen(),
    ),
    GetPage<dynamic>(
      name: vehicleSetupScreen,
      page: () => const VehicleSetupScreen(),
    ),
    GetPage<dynamic>(
      name: uploadScreen,
      page: () => const UploadingScreen(),
    ),

    GetPage<dynamic>(
      name: documentScreen,
      page: () => const DocumentScreen(),
    ),

    GetPage<dynamic>(
      name: accountReview,
      page: () => const AccountReviewScreen(),
    ),
    GetPage<dynamic>(
      name: tripActivityScreen,
      page: () => const TripActivityScreen(),
    ),

    GetPage<dynamic>(
      name: homeScreen,
      page: () => const HomeScreen(),
    ),

    GetPage<dynamic>(
      name: accountDeActiveScreen,
      page: () => const AccountDeactiveScreen(),
    ),
    GetPage<dynamic>(
      name: tripActivityDetailScreen,
      page: () => const TripActivityDetails(),
    ),
    GetPage<dynamic>(
      name: tripSupportScreen,
      page: () => const TripSupportScreen(),
    ),
    GetPage<dynamic>(
      name: earningScreen,
      page: () => const EarningScreen(),
    ),

    GetPage<dynamic>(
      name: accountScreen,
      page: () => const AccountScreen(),
    ),
    GetPage<dynamic>(
      name: cancelRequestScreen,
      page: () => const CancelRequestscreen(),
    ),

    GetPage<dynamic>(
      name: mapNavigationScreen,
      page: () => const MapNavigationScreen(),
    ),
    GetPage<dynamic>(
      name: customerOtpVerify,
      page: () => const CustomerOtpVerify(),
    ),
    GetPage<dynamic>(
      name: cashCollectScreen,
      page: () => const CashCollectScreen(),
    ),
    GetPage<dynamic>(
      name: reviewScreen,
      page: () => const ReviewScreen(),
    ),
    GetPage<dynamic>(
      name: tripConfirmationScreen,
      page: () => const TripConfirmationScreen(),
    ),
    GetPage<dynamic>(
      name: editProfileScreen,
      page: () => const EditProfileScreen(),
    ),
    GetPage<dynamic>(
      name: changePasswordScreen,
      page: () => const ChangePasswordScreen(),
    ),
    GetPage<dynamic>(
      name: referEarnScreen,
      page: () => const ReferEarnScreen(),
    ),
    GetPage<dynamic>(
      name: languageScreen,
      page: () => const LanguageScreen(),
    ),
    GetPage<dynamic>(
      name: documentProfileScreen,
      page: () => const DocumentProfileScreen(),
    ),
    GetPage<dynamic>(
      name: bankAccountAddScreen,
      page: () => const BankAccountAddScreen(),
    ),
    GetPage<dynamic>(
      name: walletTransactionScreen,
      page: () => const WalletTransactionScreen(),
    ),
    GetPage<dynamic>(
      name: earningTransactionScreen,
      page: () => const EarningTransactionScreen(),
    ),
    GetPage<dynamic>(
      name: earningDetailsScreen,
      page: () => const EarningDetailsScreen(),
    ),
    GetPage<dynamic>(
      name: walletDetailsScreen,
      page: () => const WalletDetailsScreen(),
    ),
    GetPage<dynamic>(
      name: walletReportScreen,
      page: () => WalletReportScreen(
        bookingId: Get.parameters['bookingId'] ?? "",
        tranactionId: Get.parameters['transactionId'] ?? "",
      ),
    ),

    GetPage<dynamic>(
      name: searchAddressScreen,
      page: () => const SearchAddressScreen(),
    ),

    GetPage<dynamic>(
      name: saveLocationScreen,
      page: () => const SaveLocationScreen(),
    ),
    GetPage<dynamic>(
      name: helpCenterScreen,
      page: () => const HelpCenterScreen(),
    ),
    GetPage<dynamic>(
      name: driverPreference,
      page: () => const DriverPreference(),
    ),
    GetPage<dynamic>(
      name: preferenceScreen,
      page: () => const PreferenceScreen(),
    ),
    GetPage<dynamic>(
      name: notificationScreen,
      page: () => const NotificationScreen(),
    ),

    GetPage<dynamic>(
      name: chatScreen,
      page: () => ChatScreen(bookingId: Get.parameters['bookingId'] ?? ""),
    ),

    GetPage<dynamic>(
      name: forgotPasswordScreen,
      page: () => ForgotPasswordScreen(),
    ),

    GetPage<dynamic>(
      name: incentiveScreen,
      page: () => IncentiveScreen(),
    ),

    GetPage<dynamic>(
      name: subscriptionScreen,
      page: () => const SubscriptionScreen(),
    ),

    GetPage<dynamic>(
      name: subscriptionHistoryScreen,
      page: () => const SubscriptionHistoryScreen(),
    ),

    GetPage<dynamic>(
      name: raiseTickerScreen,
      page: () => RaiseTickerScreen(
        title: Get.parameters['title'] ?? "",
        subject: Get.parameters['subject'] ?? "",
      ),
    ),
  ];
}
