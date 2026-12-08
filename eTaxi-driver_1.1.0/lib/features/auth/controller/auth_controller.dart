import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:country_pickers/country.dart';
import 'package:country_pickers/utils/utils.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'package:e_taxi/core/notification/firebase_notification_new.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/utils/api_params.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/api/common_api_caller.dart';
import 'package:e_taxi/core/api/exception/app_exception.dart';
import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/features/account/models/user_model.dart';
import 'package:e_taxi/features/splash/controller/settings_controller.dart';
import 'package:e_taxi/features/auth/models/user_login_model.dart';
import 'package:e_taxi/features/auth/repositories/auth_service.dart';

class AuthController extends GetxController with LoadingMixin, LoadingApiMixin {
  final RxString countryCode = "+91".obs;

  final Rx<Country> selectedDialogCountry =
      CountryPickerUtils.getCountryByPhoneCode("91").obs;

  String email = "";
  String password = "";

  TextEditingController phoneController = TextEditingController();

  Timer? timer;
  RxInt timeSec = 60.obs;

  void startTimer() async {
    if (timer?.isActive ?? false) timer?.cancel();

    timeSec.value = 60;
    timer = Timer.periodic(Duration(seconds: 1), (timers) {
      if (timeSec.value > 0) {
        timeSec.value--;
      } else {
        timeSec.value = 0;
        timers.cancel();
      }
    });
  }

  /// Active OTP provider from settings (`firebase` | `msg91` | `whatsapp`).
  String get otpProvider {
    final fromConstants = Constants().otpProvider.trim().toLowerCase();
    if (fromConstants == 'msg91' ||
        fromConstants == 'whatsapp' ||
        fromConstants == 'firebase') {
      return fromConstants;
    }
    final cached = AppPreference.getString(
      AppPreference.otpProvider,
    ).trim().toLowerCase();
    if (cached == 'msg91') return 'msg91';
    if (cached == 'whatsapp') return 'whatsapp';
    return 'firebase';
  }

  /// Backend-sent OTP (MSG91 / WhatsApp) — same send-otp + login/otp APIs.
  bool get isBackendOtp => otpProvider == 'msg91' || otpProvider == 'whatsapp';

  /// Entry point for Continue / Resend — routes by `otpPurpose` and
  /// `otpProvider`.
  Future<void> requestOtp({bool resend = false}) async {
    if (isBackendOtp) {
      if (otpPurpose == PhoneOtpPurpose.setPassword) {
        await sendPasswordOtp(resend: resend);
      } else {
        await sendOtp(resend: resend);
      }
    } else {
      await firebaseOtpSend(isResend: resend);
    }
  }

  /// Entry point for OTP Verify — routes by `otpPurpose` and `otpProvider`.
  Future<void> verifyLoginOtp(String otp) async {
    if (otpPurpose == PhoneOtpPurpose.setPassword) {
      await verifySetPasswordOtp(otp);
    } else if (isBackendOtp) {
      await verifyMsg91Otp(otp);
    } else {
      await firebaseOtpVerify(otp);
    }
  }

  // ── Phone + password ──────────────────────────────────────────────────

  TextEditingController passwordController = TextEditingController();

  /// Registered driver with a password: show the password field instead of
  /// sending an OTP.
  final RxBool isPasswordStep = false.obs;

  PhoneOtpPurpose otpPurpose = PhoneOtpPurpose.login;

  /// Proof of phone ownership for `password/reset` — the OTP itself for
  /// MSG91/WhatsApp, or the Firebase ID token after Firebase verification.
  String _resetOtp = "";
  String _resetFirebaseIdToken = "";

  @override
  void onInit() {
    super.onInit();
    ever(countryCode, (_) => resetPhonePasswordStep());
  }

  /// Called whenever the phone number / login method changes so a stale
  /// password step isn't reused for a different number.
  void resetPhonePasswordStep() {
    isPasswordStep.value = false;
    passwordController.clear();
    otpPurpose = PhoneOtpPurpose.login;
  }

  /// Phone "Continue": new driver → OTP login (password is collected later in
  /// register step 1); registered with password → ask for password;
  /// registered without password → OTP then set password.
  Future<void> continueWithPhone() async {
    handleLoading(true);
    dynamic result;
    try {
      result = await AuthService.checkPhone(
        phone: phoneController.text.trim(),
        countryCode: countryCode.value,
      );
    } catch (e, st) {
      LogUtils.printError("CHECK PHONE ERROR ::::::$e, $st");
      handleLoading(false);
      return;
    }
    handleLoading(false);

    final data = result is Map ? result[ApiParams.data] : null;
    final isRegister = data is Map && '${data[ApiParams.isRegister]}' == '1';
    final hasPassword = data is Map && '${data[ApiParams.hasPassword]}' == '1';

    if (!isRegister) {
      otpPurpose = PhoneOtpPurpose.login;
      await requestOtp();
    } else if (hasPassword) {
      isPasswordStep.value = true;
    } else {
      AppSnackBar.showErrorSnackBar(
        message: AppString.setPasswordToContinue.tr,
        isError: false,
      );
      await forgotPhonePassword();
    }
  }

  Future<void> phonePasswordLogin() async {
    final password = passwordController.text.trim();
    if (password.isEmpty) {
      AppSnackBar.showErrorSnackBar(
        message: AppString.pleaseEnterYourPassword.tr,
        isError: true,
      );
      return;
    }
    await _loginWithPhonePassword(password);
  }

  /// [fromLoginScreen] keeps the login screen in the stack (like email
  /// login); after setting a password the set-password screen is replaced.
  Future<void> _loginWithPhonePassword(
    String password, {
    bool fromLoginScreen = true,
  }) async {
    if (FireBaseNotification().FcmToken.isEmpty) {
      try {
        FireBaseNotification().FcmToken =
            (await FirebaseMessaging.instance.getToken()) ?? "";
      } catch (_) {}
    }
    await processApi(
      () => AuthService.phonePasswordLogin(
        phone: phoneController.text.trim(),
        countryCode: countryCode.value,
        password: password,
        fcm: FireBaseNotification().FcmToken,
      ),
      result: (result) {
        AppPreference.setBoolean(AppPreference.onboardingDone, value: true);
        AppPreference.setString(AppPreference.userToken, result.token ?? "");
        _setLoginType(LoginType.phone);
        passwordController.clear();
        redirectUser(result, isOtp: !fromLoginScreen);
      },
      error: (error, stack) {
        handleLoading(false);
        if (error is! AppException) return;
        // The API layer already showed the backend message.
        if (error.errorCode == 403) {
          // Registered but no password yet → OTP + set password.
          forgotPhonePassword();
        } else if (error.errorCode == 404) {
          // Not registered → back to the phone step (OTP / register flow).
          resetPhonePasswordStep();
        }
      },
      loading: handleLoading,
    );
  }

  /// "Forgot password" and "registered without password" both verify the
  /// phone via OTP, then land on the set-password screen.
  Future<void> forgotPhonePassword() async {
    otpPurpose = PhoneOtpPurpose.setPassword;
    _resetOtp = "";
    _resetFirebaseIdToken = "";
    await requestOtp();
  }

  Future<void> sendPasswordOtp({bool resend = false}) async {
    await processApi(
      () => AuthService.sendPasswordOtp(
        phone: phoneController.text.trim(),
        countryCode: countryCode.value,
      ),
      result: (result) {
        startTimer();
        if (resend == false) {
          Navigation.pushNamed(Routes.otpVerifyScreen);
        }
      },
      error: (error, stack) {
        handleLoading(false);
      },
      loading: handleLoading,
    );
  }

  /// MSG91/WhatsApp OTPs are validated by `password/reset` itself, so we just
  /// keep the code; Firebase OTPs are verified here and exchanged for an ID
  /// token.
  Future<void> verifySetPasswordOtp(String otp) async {
    if (isBackendOtp) {
      _resetOtp = otp;
      Navigation.replace(Routes.setPasswordScreen);
      return;
    }
    handleLoading(true);
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: otp,
      );
      final userCredential = await _auth.signInWithCredential(credential);
      _resetFirebaseIdToken = await userCredential.user?.getIdToken() ?? "";
      Navigation.replace(Routes.setPasswordScreen);
    } catch (e, st) {
      LogUtils.printError("SET PASSWORD OTP VERIFY ERROR ::::::$e, $st");
      AppSnackBar.showErrorSnackBar(
        message: AppString.enterValidOtp.tr,
        isError: true,
      );
    } finally {
      handleLoading(false);
    }
  }

  /// Sets the password via `password/reset`, then logs straight in with it.
  Future<void> setPhonePassword(String password) async {
    handleLoading(true);
    try {
      await AuthService.resetPassword(
        phone: phoneController.text.trim(),
        countryCode: countryCode.value,
        password: password,
        otp: _resetOtp,
        firebaseIdToken: _resetFirebaseIdToken,
      );
    } catch (e, st) {
      LogUtils.printError("SET PASSWORD ERROR ::::::$e, $st");
      handleLoading(false);
      return;
    }
    _resetOtp = "";
    _resetFirebaseIdToken = "";
    otpPurpose = PhoneOtpPurpose.login;
    await _loginWithPhonePassword(password, fromLoginScreen: false);
  }

  Future<void> sendOtp({bool resend = false}) async {
    await processApi(
      () => AuthService.sendOtp(phoneController.text.trim(), countryCode.value),
      result: (result) {
        LogUtils.showLogs(message: "boddy:::$result");
        LogUtils.printAction(">>>>>>>>>$result");
        final success =
            result is Map &&
            (result['success'] == true || '${result['success']}' == 'true');
        if (!success) {
          AppSnackBar.showErrorSnackBar(
            message:
                '${result is Map ? (result['message'] ?? '') : ''}'
                    .trim()
                    .isNotEmpty
                ? '${result['message']}'
                : AppString.tryAgainLater.tr,
            isError: true,
          );
          return;
        }
        startTimer();
        if (resend == false) {
          Navigation.pushNamed(Routes.otpVerifyScreen);
        }
      },
      error: (error, stack) {
        handleLoading(false);
      },
      loading: handleLoading,
    );
  }

  final FirebaseAuth _auth = FirebaseAuth.instance;
  String? _verificationId;

  Future<void> firebaseOtpSend({bool isResend = false}) async {
    handleLoading(true);
    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: "${countryCode.value}${phoneController.text.trim()}",
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) async {},
        verificationFailed: (FirebaseAuthException e) {
          log("Fail::::::::$e");
          handleLoading(false);
          AppSnackBar.showErrorSnackBar(message: "${e.code}", isError: true);
        },
        codeSent: (String verificationId, int? resendToken) {
          _verificationId = verificationId;
          startTimer();
          handleLoading(false);
          if (isResend == false) {
            Navigation.pushNamed(Routes.otpVerifyScreen);
          }
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
          log("RETRIVE::::::::");
          handleLoading(false);
        },
      );
    } catch (e) {
      log("ERRROR :::$e ");
      handleLoading(false);
    }
  }

  Future<void> verifyMsg91Otp(String otp) async {
    handleLoading(true);
    try {
      if (FireBaseNotification().FcmToken.isEmpty) {
        try {
          FireBaseNotification().FcmToken =
              (await FirebaseMessaging.instance.getToken()) ?? "";
        } catch (_) {}
      }

      final result = await AuthService.verifyOtp(
        otp: otp,
        phone: phoneController.text.trim(),
        fcm: FireBaseNotification().FcmToken,
        countryCode: countryCode.value,
      );

      AppPreference.setBoolean(AppPreference.onboardingDone, value: true);
      AppPreference.setString(AppPreference.userToken, result.token ?? "");
      _setLoginType(LoginType.phone);
      redirectUser(result, isOtp: true);
    } catch (e, st) {
      LogUtils.printError("MSG91 OTP VERIFY ERROR ::::::$e, $st");
      AppSnackBar.showErrorSnackBar(
        message: AppString.enterValidOtp.tr,
        isError: true,
      );
    } finally {
      handleLoading(false);
    }
  }

  Future<void> firebaseOtpVerify(String otp) async {
    handleLoading(true);
    try {
      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: otp,
      );

      await _auth.signInWithCredential(credential);
      if (FireBaseNotification().FcmToken.isEmpty) {
        try {
          FireBaseNotification().FcmToken =
              (await FirebaseMessaging.instance.getToken()) ?? "";
        } catch (e) {}
      }
      final result = await AuthService.FirebaseVerifyOtp(
        phone: phoneController.text.trim(),
        fcm: FireBaseNotification().FcmToken,
        countryCode: countryCode.value,
        fUid: FirebaseAuth.instance.currentUser?.uid ?? "",
      );
      AppPreference.setBoolean(AppPreference.onboardingDone, value: true);
      AppPreference.setString(AppPreference.userToken, result.token ?? "");

      _setLoginType(LoginType.phone);

      redirectUser(result, isOtp: true);
    } catch (e, st) {
      handleLoading(false);
      LogUtils.printError("ERROR ::::::$e, $st");
      AppSnackBar.showErrorSnackBar(
        message: AppString.enterValidOtp.tr,
        isError: true,
      );
    } finally {
      handleLoading(false);
    }
  }

  void _setLoginType(LoginType type) {
    Constants.userLoginType = type.name;
    AppPreference.setString(AppPreference.loginType, type.name);
  }

  void _cacheDriverProfile(Driver? driver) {
    if (driver == null) return;
    try {
      final user = UserModel(
        id: driver.id,
        name: driver.name,
        phone: driver.phone,
        countryCode: driver.countryCode,
        email: driver.email,
        gender: driver.gender,
        role: driver.role,
        profilePhoto: driver.profilePhoto,
        status: driver.status,
        referralCode: driver.referralCode,
        isVerified: driver.isVerified,
        isOnline: driver.isOnline,
        isRegister: driver.isRegister,
        step0: driver.step0,
        step1: driver.step1,
        step2: driver.step2,
        step3: driver.step3,
      );
      AppPreference.setProfileModel(jsonEncode(user.toJson()));
    } catch (e, st) {
      LogUtils.printError("CACHE_LOGIN_PROFILE → failed: $e, $st");
    }
  }

  void _navigateToStep(
    String routeName,
    bool isOtp, {
    dynamic arg,
    RegistrationStep? step,
  }) {
    if (step != null) {
      AppPreference.setInt(AppPreference.userStep, step.value);
    }
    if (isOtp) {
      Navigation.replace(routeName, arguments: arg);
    } else {
      Navigation.pushNamed(routeName, arg: arg);
    }
  }

  void redirectUser(UserLoginModel? result, {isOtp = false}) {
    if (result != null) {
      final successMessage = result.message?.trim() ?? '';
      if (successMessage.isNotEmpty) {
        AppSnackBar.showErrorSnackBar(message: successMessage, isError: false);
      }
      AppPreference.setString(AppPreference.userId, result.driver?.id ?? "");
      _cacheDriverProfile(result.driver);
      unawaited(SettingsController.to.loadLanguageAfterAuth());
      if ((result.driver?.isRegister ?? "0") == "0") {
        Map data = {
          "phone": result.driver?.phone ?? "",
          "countryCode": result.driver?.countryCode ?? "+91",
          "email": result.driver?.email ?? "",
          "name": result.driver?.name ?? "",
        };
        handleLoading(false);
        AppPreference.setString(AppPreference.userInitData, jsonEncode(data));

        if (result.driver?.step0 == "0") {
          _navigateToStep(Routes.locationSetScreen, isOtp, arg: data);
        } else if (result.driver?.step1 == "0") {
          _navigateToStep(
            Routes.profileSetUpScreen,
            isOtp,
            arg: data,
            step: RegistrationStep.profile,
          );
        } else if (result.driver?.step2 == "0") {
          _navigateToStep(
            Routes.vehicleSetupScreen,
            isOtp,
            step: RegistrationStep.vehicle,
          );
        } else if (result.driver?.step3 == "0") {
          _navigateToStep(
            Routes.documentScreen,
            isOtp,
            step: RegistrationStep.document,
          );
        } else if (result.driver?.isVerified == "1") {
          AppPreference.setBoolean(AppPreference.profileApprove, value: true);
          AppPreference.setInt(
            AppPreference.userStep,
            RegistrationStep.home.value,
          );

          Navigation.replaceAll(Routes.homeScreen);
        } else {
          AppPreference.setInt(
            AppPreference.userStep,
            RegistrationStep.home.value,
          );
          Navigation.replaceAll(Routes.accountDeActiveScreen);
        }
      } else {
        AppPreference.setInt(
          AppPreference.userStep,
          RegistrationStep.home.value,
        );
        if (result.driver?.isVerified == "1") {
          log(">><<<${result.driver?.toJson()}");
          AppPreference.setBoolean(AppPreference.profileApprove, value: true);
          Navigation.replaceAll(Routes.homeScreen);
        } else {
          Navigation.replaceAll(Routes.accountDeActiveScreen);
        }
      }
    }
  }

  Future<Map> firbaseEmailLogin({
    required String email,
    required String password,
    required bool isAdmin,
  }) async {
    final FirebaseAuth auth = FirebaseAuth.instance;
    Map res = {'old': true, "done": false};

    try {
      UserCredential userCredential = await auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      LogUtils.printAction("✅ Logged in as ${userCredential.user!.email}");

      res['done'] = true;
      res['old'] = false;
      if (isAdmin == false) {
        AppSnackBar.showErrorSnackBar(
          message: "${AppString.emailVeriflinkSend} $email",
          dismisDuration: 10,
          isError: true,
        );
        FirebaseAuth.instance.currentUser?.sendEmailVerification();
      }

      return res;
    } on FirebaseAuthException catch (e) {
      LogUtils.printAction("ECODE::::::${e.code}");
      if (e.code == 'email-already-in-use') {
        LogUtils.printAction("👤 User not found, creating new account...");
        try {
          UserCredential newUser = await auth.signInWithEmailAndPassword(
            email: email,
            password: password,
          );
          LogUtils.printAction(
            "✅ New account created for ${newUser.user!.email}",
          );

          res['done'] = true;
          return res;
        } on FirebaseAuthException catch (createError) {
          LogUtils.printError("❌ Error creating user: ${createError.message}");
          handleLoading(false);
          AppSnackBar.showErrorSnackBar(
            message: "${createError.code}",
            isError: true,
          );

          return res;
        }
      } else if (e.code == 'wrong-password') {
        LogUtils.printError("❌ Wrong password for this account");
        handleLoading(false);
        AppSnackBar.showErrorSnackBar(
          message: AppString.wrongPassword.tr,
          isError: true,
        );
        return res;
      } else {
        LogUtils.printError("❌ Auth error: ${e.message}");
        handleLoading(false);
        AppSnackBar.showErrorSnackBar(message: "Try Again", isError: true);
        return res;
      }
    }
  }

  Future<dynamic> emailLogin() async {
    var data;
    handleLoading(true);
    try {
      data = await AuthService.emailCheck(email: email);
    } catch (e) {}

    if (data['data']['is_register'] == 1 &&
        data['data']['login_device'] != "email") {
      handleLoading(false);
      AppSnackBar.showErrorSnackBar(
        message: AppString.emailAlreadyRegister.tr,
        isError: true,
      );
      return;
    } else {
      Map result = await firbaseEmailLogin(
        email: email,
        password: password,
        isAdmin: (data['data']['is_demo'] ?? 0) == 1,
      );
      if (result['done']) {
        FirebaseAuth.instance.currentUser?.reload();
        if (FirebaseAuth.instance.currentUser?.emailVerified == false &&
            data['data']['is_demo'] == 0) {
          if (result['old']) {
            FirebaseAuth.instance.currentUser?.sendEmailVerification();
            AppSnackBar.showErrorSnackBar(
              message: AppString.emailnotVerified,
              dismisDuration: 10,
              isError: true,
            );
          }
          handleLoading(false);
          return;
        }

        if (FireBaseNotification().FcmToken.isEmpty) {
          try {
            FireBaseNotification().FcmToken =
                (await FirebaseMessaging.instance.getToken()) ?? "";
          } catch (e) {}
        }
        await processApi(
          () => AuthService.emailLogin(
            email: email,
            pass: password,
            fcmToken: FireBaseNotification().FcmToken,
            loginType: "email",
            fUid: FirebaseAuth.instance.currentUser?.uid ?? "",
          ),
          result: (data) {
            AppPreference.setBoolean(AppPreference.onboardingDone, value: true);

            AppPreference.setString(AppPreference.userToken, data.token ?? "");
            _setLoginType(LoginType.email);

            redirectUser(data);
          },
          error: (error, stack) {
            handleLoading(false);
          },
          loading: handleLoading,
        );
      }
    }
  }

  Future<UserLoginModel> _googleAuthLogin() async {
    try {
      if (FirebaseAuth.instance.currentUser != null) {
        await GoogleSignIn.instance.signOut();
      }
      final GoogleSignInAccount googleUser = await GoogleSignIn.instance
          .authenticate();
      final GoogleSignInAuthentication googleAuth = googleUser.authentication;

      final AuthCredential credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );
      final UserCredential userCredential = await FirebaseAuth.instance
          .signInWithCredential(credential);

      email = userCredential.user?.email ?? "";

      if (FireBaseNotification().FcmToken.isEmpty) {
        try {
          FireBaseNotification().FcmToken =
              (await FirebaseMessaging.instance.getToken()) ?? "";
        } catch (e) {}
      }

      return await AuthService.googleLogin(
        email: userCredential.user?.email ?? "",
        fcmToken: FireBaseNotification().FcmToken,
        type: "google",
        name: userCredential.user?.displayName ?? "",
        profileImage: userCredential.user?.photoURL ?? "",
        fUid: FirebaseAuth.instance.currentUser?.uid ?? "",
      );
    } catch (e, st) {
      LogUtils.printError("ERROR:::$e\n\n$st");
      if (e == "User are close" ||
          (e is GoogleSignInException &&
              e.code == GoogleSignInExceptionCode.canceled) ||
          e.toString() ==
              "PlatformException(sign_in_failed, com.google.GIDSignIn, access_denied, null)") {
      } else {
        AppSnackBar.showErrorSnackBar(message: e.toString(), isError: true);
      }
      rethrow;
    }
  }

  Future googleLogin() async {
    processApi(
      () => _googleAuthLogin(),
      result: (data) {
        LogUtils.showLogs(message: "boddy:::$data");
        AppPreference.setBoolean(AppPreference.onboardingDone, value: true);
        AppPreference.setString(AppPreference.userToken, data.token ?? "");

        _setLoginType(LoginType.google);

        redirectUser(data);
      },
      error: (error, stack) {
        handleLoading(false);
      },
      loading: handleLoading,
    );
  }

  Future<UserLoginModel> _appleUserLogin() async {
    try {
      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );

      String appleToken = appleCredential.identityToken ?? "";
      Map<String, dynamic> decodedToken = JwtDecoder.decode(appleToken);

      String userEmail = decodedToken["email"];
      email = userEmail;
      String userId = decodedToken["sub"];
      String userName = "${appleCredential.givenName ?? ""}";

      if (FireBaseNotification().FcmToken.isEmpty) {
        try {
          FireBaseNotification().FcmToken =
              (await FirebaseMessaging.instance.getToken()) ?? "";
        } catch (e) {}
      }
      return await AuthService.googleLogin(
        email: email,
        fcmToken: FireBaseNotification().FcmToken,
        type: "apple",
        id: userId,
        name: userName,
        fUid: FirebaseAuth.instance.currentUser?.uid ?? "",
      );
    } catch (e) {
      rethrow;
    }
  }

  Future appleLogin() async {
    processApi(
      () => _appleUserLogin(),
      result: (data) {
        AppPreference.setBoolean(AppPreference.onboardingDone, value: true);
        AppPreference.setString(AppPreference.userToken, data.token ?? "");
        _setLoginType(LoginType.apple);
        redirectUser(data);
      },
      error: (error, stack) {
        handleLoading(false);
      },
      loading: handleLoading,
    );
  }
}
