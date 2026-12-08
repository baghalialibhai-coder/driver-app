import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/notification/firebase_notification_new.dart';
import 'package:e_taxi/core/constants/api_constants.dart';
import 'package:e_taxi/utils/api_params.dart';
import 'package:sms_autofill/sms_autofill.dart';

import 'package:e_taxi/features/auth/models/req_doc_model.dart';
import 'package:e_taxi/features/auth/models/ride_type_list_model.dart';
import 'package:e_taxi/features/auth/models/user_login_model.dart';

class AuthService {
  static Future sendOtp(String phoneNumber, String countryCode) async {
    final codeSignature = await SmsAutoFill().getAppSignature;
    final fcm = FireBaseNotification().FcmToken;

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
  }) async => UserLoginModel.fromJson(
    await Api().postJson(
      ApiConstants.verifyOtp,
      bodyData: {
        "phone": phone,
        "otp": otp,
        "device_token": fcm,
        "country_code": countryCode,
      },
    ),
  );

  static Future<UserLoginModel> FirebaseVerifyOtp({
    required String phone,
    required String fcm,
    required String countryCode,
    required String fUid,
  }) async => UserLoginModel.fromJson(
    await Api().postJson(
      ApiConstants.verifyOtp,
      bodyData: {
        "phone": phone,
        "device_token": fcm,
        "country_code": countryCode,
        "firebase_uid": fUid,
      },
    ),
  );

  static Future<UserLoginModel> emailLogin({
    required String email,
    required String pass,
    required String fcmToken,
    required String loginType,
    required String fUid,
  }) async => UserLoginModel.fromJson(
    await Api().postJson(
      ApiConstants.emailLogin,
      bodyData: {
        "email": email,
        "password": pass,
        "device_token": fcmToken,
        "auth_provider": loginType,
        fUid: fUid,
      },
    ),
  );

  static Future checkPhone({
    required String phone,
    required String countryCode,
  }) => Api().postJson(
    ApiConstants.checkPhone,
    bodyData: {ApiParams.phone: phone, ApiParams.countryCode: countryCode},
  );

  static Future<UserLoginModel> phonePasswordLogin({
    required String phone,
    required String countryCode,
    required String password,
    required String fcm,
  }) async => UserLoginModel.fromJson(
    await Api().postJson(
      ApiConstants.phonePasswordLogin,
      bodyData: {
        ApiParams.phone: phone,
        ApiParams.countryCode: countryCode,
        ApiParams.password: password,
        ApiParams.deviceToken: fcm,
      },
    ),
  );

  static Future sendPasswordOtp({
    required String phone,
    required String countryCode,
  }) => Api().postJson(
    ApiConstants.passwordSendOtp,
    bodyData: {ApiParams.phone: phone, ApiParams.countryCode: countryCode},
  );

  /// Sets/resets the password. Pass [otp] for MSG91/WhatsApp, or
  /// [firebaseIdToken] when the OTP was verified via Firebase.
  static Future resetPassword({
    required String phone,
    required String countryCode,
    required String password,
    String otp = "",
    String firebaseIdToken = "",
  }) => Api().postJson(
    ApiConstants.passwordReset,
    bodyData: {
      ApiParams.phone: phone,
      ApiParams.countryCode: countryCode,
      ApiParams.password: password,
      ApiParams.passwordConfirmation: password,
      if (otp.isNotEmpty) ApiParams.otp: otp,
      if (firebaseIdToken.isNotEmpty)
        ApiParams.firebaseIdToken: firebaseIdToken,
    },
  );

  static Future emailCheck({required String email}) => Api().postJson(
    ApiConstants.emailCheck,
    bodyData: {"email": email, "role_id": 2},
  );

  static Future<UserLoginModel> googleLogin({
    required String email,
    required String fcmToken,
    required String type,
    String id = "",
    String name = "",
    String profileImage = "",
    required String fUid,
  }) async => UserLoginModel.fromJson(
    await Api().postJson(
      ApiConstants.emailLogin,
      bodyData: {
        "email": email,
        "device_token": fcmToken,
        "auth_provider": type,
        "id": id,
        "name": name,
        "profile_image": profileImage,
        fUid: fUid,
      },
    ),
  );

  static Future registerZero({required double lat, required double long}) =>
      Api().postJson(
        ApiConstants.register,
        bodyData: {"step": 0, "latitude": lat, "longitude": long},
      );

  static Future registerFirst({
    required String name,
    required String phone,
    required String dob,
    String email = "",
    String referCode = "",
    String imagePath = "",
    String password = "",
    required String countryCode,
  }) => Api().multiPartJson(
    ApiConstants.register,
    [imagePath],
    fieldName: "driver_profile_image",
    mapBodyData: {
      "referral_code": referCode,
      "step": '1',
      "name": name,
      "phone": phone,
      "email": email,
      "date_of_birth": dob,
      "country_code": countryCode,
      if (password.isNotEmpty) ApiParams.password: password,
    },
  );

  static Future registerSecound({
    required int rideType,
    required String noPlate,
  }) => Api().postJson(
    ApiConstants.register,
    bodyData: {
      "step": 2,
      "ride_type_id": rideType,
      "registration_number": noPlate,
    },
  );

  static Future registerGovIdUpload({required List<String> imageList}) =>
      Api().multiPartJson(
        ApiConstants.register,
        imageList,
        fieldNames: ["government_id_front", "government_id_back"],
        mapBodyData: {"step": "3"},
      );

  static Future registerThird({
    required List<String> imageList,
    required String make,
    required String model,
    required String year,
    required List<String> imageFileName,
  }) => Api().multiPartJson(
    ApiConstants.register,
    imageList,
    fieldNames: imageFileName,
    mapBodyData: {
      "step": "3",
      if (make.isNotEmpty) 'make': make,
      if (model.isNotEmpty) 'model': model,
      if (year.isNotEmpty) 'year': year,
    },
  );

  static Future<RideTypeListModel> getRideTypeList() async =>
      RideTypeListModel.fromJson(
        await Api().getJson(ApiConstants.rideTypeList),
      );

  static Future<RequiredDocModel> getRequiredDoc() async =>
      RequiredDocModel.fromJson(
        await Api().getJson(ApiConstants.requiredDocument),
      );
}
