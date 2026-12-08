class ApiConstants {
  static const String domain = "Enter_your_admin_url_here";

  static const String baseUrl = "$domain/api/";

  static const String otpSend = "user/send-otp";
  static const String verifyOtp = "user/login/otp";
  static const String registerUser = "user/register";
  static const String emailLogin = "user/login/password";
  static const String checkPhone = "user/check-phone";
  static const String phonePasswordLogin = "user/login/phone-password";
  static const String passwordSendOtp = "user/password/send-otp";
  static const String passwordReset = "user/password/reset";
  static const String changePassword = "user/change-password";

  static const String userProfile = "user/profile";
  static const String addAddress = "locations/save";
  static const String getAddress = "locations/saved";
  static const String updateProfile = "user/update-profile";

  static const String rideTypeList = "ride-types";

  static const String bookingCreate = "bookings/create";
  static const String bookingPrefix = "bookings/";
  static const String vehicleBook = "bookings/select-ride-type";
  static const String cancelRide = "bookings/cancel";
  static const String paymentModeUpdate = "bookings/update-payment-method";

  static const String getTripList = "trips/trip-info?page=";
  static const String refundRequest = "refunds/request";

  static const String getOfferList = "offers/list?page=";
  static const String promoCodeApply = "offers/apply";
  static const String removePromoCode = "offers/remove";
  static const String referralStats = "promos/referral-stats";

  static const String banner = "banners";

  static const String addEmergency = "emergency-contacts/create";
  static const String getEmergency = "emergency-contacts";
  static const String deleteEmergency = "emergency-contacts/delete/";

  static const String driverRating = "bookings/review-driver";

  static const String onlinePaymentInt = "payments/init-transaction";
  static const String verifyPayment = "payments/verify-transaction";

  static const String getWalletData = "wallet/wallet-info-transactions";

  static const String getNotificationList = "notifications?page=";

  static const String socketAuthentication = "websocket-direct/authenticate";
  static const String supportSocketAuthentication = "support-websocket/auth";
  static const String getChatHistory = "chat/list?booking_id=";
  static const String supportChatHistory = "support/messages_list?booking_id=";

  static const String setting = "settings";
  static const String appLanguage = "app-language";

  static const String deleteAccount = "user/delete-account";
  static const String logOutAccount = "user/logout";

  static const String forMeGetList = "booking-contacts";
  static const String forMeAdd = "booking-contacts/create";
  static const String emailCheck = "user/check-email";

  static const String route = "user/route";
  static const String placesAutocomplete = "user/places/autocomplete";
  static const String placeDetails = "user/places/details";
}
