import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/notification/firebase_notification_service.dart';
import 'package:e_taxi/core/api/api_constants.dart';
import 'package:sms_autofill/sms_autofill.dart';

import 'package:e_taxi/features/auth/models/register_model.dart';
import 'package:e_taxi/features/auth/models/uer_login_model.dart';

class AuthService {
  static Future sendOtp(String phoneNumber, String countryCode) async {
    final codeSignature = await SmsAutoFill().getAppSignature;
    final fcm = FireBaseNotification().fcmToken;
    return Api().postJson(
      ApiConstants.otpSend,
      bodyData: {
        "phone": phoneNumber,
        "country_code": countryCode,
        "signature": codeSignature,
        if (fcm.isNotEmpty) "device_token": fcm,
      },
    );
  }

  static Future<UserLoginModel> verifyOtp({
    required String otp,
    required String phone,
    required String fcm,
    required String countryCode,
  }) {
    return _login(ApiConstants.verifyOtp, {
      "phone": phone,
      "otp": otp,
      "device_token": fcm,
      "country_code": countryCode,
    });
  }

  static Future<UserLoginModel> firebasePhone({
    required String phone,
    required String fcm,
    required String countryCode,
    required String fUid,
  }) {
    return _login(ApiConstants.verifyOtp, {
      "phone": phone,
      "device_token": fcm,
      "country_code": countryCode,
      "firebase_uid": fUid,
    });
  }

  /// `data.is_register` / `data.has_password` decide the next phone login step.
  static Future checkPhone({
    required String phone,
    required String countryCode,
  }) {
    return Api().postJson(
      ApiConstants.checkPhone,
      includeAuthToken: false,
      bodyData: {"phone": phone, "country_code": countryCode},
    );
  }

  static Future<UserLoginModel> phonePasswordLogin({
    required String phone,
    required String countryCode,
    required String password,
    required String fcm,
  }) {
    return _login(ApiConstants.phonePasswordLogin, {
      "phone": phone,
      "country_code": countryCode,
      "password": password,
      "device_token": fcm,
    });
  }

  /// Forgot / set password OTP (MSG91 / WhatsApp only; Firebase sends its own).
  static Future sendPasswordOtp(String phoneNumber, String countryCode) async {
    final codeSignature = await SmsAutoFill().getAppSignature;
    return Api().postJson(
      ApiConstants.passwordSendOtp,
      includeAuthToken: false,
      bodyData: {
        "phone": phoneNumber,
        "country_code": countryCode,
        "signature": codeSignature,
      },
    );
  }

  /// Pass [otp] for MSG91 / WhatsApp, [firebaseIdToken] for Firebase.
  static Future resetPassword({
    required String phone,
    required String countryCode,
    required String password,
    String otp = "",
    String firebaseIdToken = "",
  }) {
    return Api().postJson(
      ApiConstants.passwordReset,
      includeAuthToken: false,
      bodyData: {
        "phone": phone,
        "country_code": countryCode,
        if (otp.isNotEmpty) "otp": otp,
        if (firebaseIdToken.isNotEmpty) "firebase_id_token": firebaseIdToken,
        "password": password,
        "password_confirmation": password,
      },
    );
  }

  static Future<UserLoginModel> emailLogin({
    required String email,
    required String pass,
    required String fcmToken,
    required String loginType,
    required String fUid,
  }) {
    return _login(ApiConstants.emailLogin, {
      "email": email,
      "password": pass,
      "device_token": fcmToken,
      "auth_provider": loginType,
      "firebase_uid": fUid,
    });
  }

  static Future<UserLoginModel> googleLogin({
    required String fUid,
    required String email,
    required String fcmToken,
    required String type,
    String name = "",
    String id = "",
    String profileImage = "",
  }) {
    return _login(ApiConstants.emailLogin, {
      "email": email,
      "device_token": fcmToken,
      "auth_provider": type,
      "name": name,
      "id": id,
      "firebase_uid": fUid,
      if (profileImage.isNotEmpty) "profile_image": profileImage,
    });
  }

  static Future<RegisterModel> registerUser({
    required String fullName,
    required String email,
    required String phone,
    required String gender,
    required String referral,
    required String fcmToken,
    required String password,
    required String countryCode,
  }) async {
    final data = await Api().postJson(
      ApiConstants.registerUser,
      bodyData: {
        "full_name": fullName,
        "email": email,
        "phone": phone,
        "gender": gender,
        "referral_code": referral,
        "device_token": fcmToken,
        "country_code": countryCode,
        if (password.isNotEmpty) "password": password,
      },
    );
    return RegisterModel.fromJson(data);
  }

  static Future emailCheck({required String email}) {
    return Api().postJson(
      ApiConstants.emailCheck,
      bodyData: {"email": email, "role_id": 3},
    );
  }

  /// Login APIs are public: no token, so a 401 (e.g. wrong password) is a
  /// normal error and doesn't trigger the forced logout.
  static Future<UserLoginModel> _login(
    String url,
    Map<String, dynamic> body,
  ) async {
    return UserLoginModel.fromJson(
      await Api().postJson(url, bodyData: body, includeAuthToken: false),
    );
  }
}
