import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'package:country_pickers/country.dart';
import 'package:country_pickers/utils/utils.dart';
import 'package:e_taxi/core/api/exception/app_exception.dart';
import 'package:e_taxi/features/auth/models/uer_login_model.dart';
import 'package:e_taxi/features/auth/repositories/auth_service.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/common_api_caller.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'package:e_taxi/core/notification/firebase_notification_service.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/features/splash/controller/settings_controller.dart';
import 'package:e_taxi/features/auth/models/email_password.dart';

class AuthController extends GetxController with LoadingMixin, LoadingApiMixin {
  final RxString countryCode = "+91".obs;

  final Rx<Country> selectedDialogCountry =
      CountryPickerUtils.getCountryByPhoneCode("91").obs;

  TextEditingController phoneController = TextEditingController();
  TextEditingController emailController = TextEditingController();
  TextEditingController rEmailController = TextEditingController();
  TextEditingController passwordController = TextEditingController();
  TextEditingController confirmPasswordController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    phoneController.addListener(_resetPhonePasswordStep);
  }

  void onCountryPicked(Country picked) {
    phoneNeedsPassword(false);
    countryCode("+${picked.phoneCode}");
    selectedDialogCountry.value = CountryPickerUtils.getCountryByPhoneCode(
      picked.phoneCode,
    );
  }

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

  /// Backend OTP providers (MSG91 / WhatsApp): send-otp + login with otp.
  bool get isBackendOtpProvider => AppConstant().isBackendOtpProvider;

  /// True once check-phone says the number is registered with a password;
  /// the login screen then asks for the password instead of sending an OTP.
  final RxBool phoneNeedsPassword = false.obs;
  String _checkedPhone = "";

  OtpPurpose otpPurpose = OtpPurpose.login;

  /// Proof of the phone OTP, sent with the new password to `password/reset`.
  String _passwordOtp = "";
  String _firebaseIdToken = "";

  /// Set from Change password (already logged in): after the password is set,
  /// go back to the profile instead of logging in again.
  bool _isLoggedInSetPassword = false;

  void _resetPhonePasswordStep() {
    if (phoneNeedsPassword.value &&
        phoneController.text.trim() != _checkedPhone) {
      phoneNeedsPassword(false);
      passwordController.clear();
    }
  }

  /// Phone login button: password login once the password step is showing,
  /// otherwise check-phone decides the next step:
  /// - not registered → OTP login, then register (with password)
  /// - registered with password → show the password field
  /// - registered without password → OTP, then set a password
  Future<void> continueWithPhone() async {
    if (phoneNeedsPassword.value) {
      await phonePasswordLogin();
      return;
    }

    final phone = phoneController.text.trim();
    Map? data;
    await processApi(
      () =>
          AuthService.checkPhone(phone: phone, countryCode: countryCode.value),
      result: (result) => data = result['data'],
      loading: handleLoading,
      error: (error, stack) {},
    );
    if (data == null) return;

    if ("${data!['is_register']}" != "1") {
      otpPurpose = OtpPurpose.login;
      await requestPhoneOtp();
    } else if ("${data!['has_password']}" == "1") {
      _checkedPhone = phone;
      passwordController.clear();
      phoneNeedsPassword(true);
    } else {
      await startSetPassword();
    }
  }

  Future<void> phonePasswordLogin({String? password}) async {
    await FireBaseNotification().ensureToken();
    await processApi(
      () => AuthService.phonePasswordLogin(
        phone: phoneController.text.trim(),
        countryCode: countryCode.value,
        password: password ?? passwordController.text.trim(),
        fcm: FireBaseNotification().fcmToken,
      ),
      result: (result) {
        AppPreference.setBoolean(AppPreference.onboardingDone, value: true);
        AppConstant().userLoginType = LoginType.otp.name;
        emailController.text = "";
        redirectUser(result, loginType: "phone");
      },
      loading: handleLoading,
      error: (error, stack) {
        // 403: no password set; 404: not registered. Hide the password field
        // so the next tap runs check-phone again and picks the right flow.
        if (error is AppException &&
            (error.errorCode == 403 || error.errorCode == 404)) {
          phoneNeedsPassword(false);
          passwordController.clear();
        }
      },
    );
  }

  /// Forgot password, or a registered user who never set one:
  /// OTP → set password screen → `password/reset` → login with it.
  Future<void> startSetPassword({bool isLoggedIn = false}) async {
    _isLoggedInSetPassword = isLoggedIn;
    otpPurpose = OtpPurpose.setPassword;
    _passwordOtp = "";
    _firebaseIdToken = "";
    passwordController.clear();
    confirmPasswordController.clear();
    await requestPhoneOtp();
  }

  Future<void> _verifyPasswordOtp(String otp) async {
    // MSG91 / WhatsApp: the OTP is checked by `password/reset` itself.
    if (isBackendOtpProvider) {
      _passwordOtp = otp;
      Navigation.pushNamed(Routes.setPasswordScreen);
      return;
    }

    handleLoading(true);
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: otp,
      );
      final userCredential = await _auth.signInWithCredential(credential);
      _firebaseIdToken = await userCredential.user?.getIdToken() ?? "";
      handleLoading(false);
      Navigation.pushNamed(Routes.setPasswordScreen);
    } catch (e, st) {
      handleLoading(false);
      LogUtils.printError("ERROR ::::::$e, $st");
      AppSnackBar.showErrorSnackBar(
        message: "Enter the correct verification code",
        isError: true,
      );
    }
  }

  Future<void> setPassword() async {
    final password = passwordController.text.trim();
    String? message;
    await processApi(
      () => AuthService.resetPassword(
        phone: phoneController.text.trim(),
        countryCode: countryCode.value,
        password: password,
        otp: _passwordOtp,
        firebaseIdToken: _firebaseIdToken,
      ),
      result: (result) => message = result['message'] ?? "",
      loading: handleLoading,
      error: (error, stack) {},
    );
    if (message == null) return;

    otpPurpose = OtpPurpose.login;
    if (_isLoggedInSetPassword) {
      _isLoggedInSetPassword = false;
      passwordController.clear();
      confirmPasswordController.clear();
      Navigation.popUntilRoute(Routes.dashboardScreen);
      AppSnackBar.showErrorSnackBar(message: message!);
      return;
    }
    await phonePasswordLogin(password: password);
  }

  /// Continue / Get OTP / Resend — routes by `otpProvider` and [otpPurpose].
  Future<void> requestPhoneOtp({bool isResend = false}) async {
    if (isBackendOtpProvider) {
      final phone = phoneController.text.trim();
      await processApi(
        () => otpPurpose == OtpPurpose.setPassword
            ? AuthService.sendPasswordOtp(phone, countryCode.value)
            : AuthService.sendOtp(phone, countryCode.value),
        result: (result) {
          LogUtils.showLogs(
            message: "${AppConstant().otpProvider} send-otp:::$result",
          );
          startTimer();
          if (!isResend) {
            Navigation.pushNamed(Routes.otpVerifyScreen);
          }
        },
        error: (error, stack) {},
        loading: handleLoading,
      );
      return;
    }

    await firebaseOtpSend(isResend: isResend);
  }

  /// OTP confirm — MSG91/WhatsApp: backend login with otp; Firebase: SDK then login.
  Future<void> verifyPhoneOtp(String otp) async {
    if (otpPurpose == OtpPurpose.setPassword) {
      await _verifyPasswordOtp(otp);
      return;
    }
    if (isBackendOtpProvider) {
      await verifyOtp(otp);
      return;
    }
    await firebaseOtpVerify(otp);
  }

  final FirebaseAuth _auth = FirebaseAuth.instance;
  String? _verificationId;

  Future<void> firebaseOtpSend({bool isResend = false}) async {
    handleLoading(true);
    try {
      String phone = "${countryCode.value}${phoneController.text.trim()}";
      await _auth.verifyPhoneNumber(
        phoneNumber: phone,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) async {},
        verificationFailed: (FirebaseAuthException e) {
          handleLoading(false);
          log("VERIFICTION ERROR ::$e");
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
          handleLoading(false);
        },
      );
    } catch (e) {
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
      await FireBaseNotification().ensureToken();
      final result = await AuthService.firebasePhone(
        phone: phoneController.text.trim(),
        fcm: FireBaseNotification().fcmToken,
        countryCode: countryCode.value,
        fUid: FirebaseAuth.instance.currentUser?.uid ?? "",
      );

      AppPreference.setBoolean(AppPreference.onboardingDone, value: true);
      AppConstant().userLoginType = LoginType.otp.name;

      AppSnackBar.showErrorSnackBar(message: result.message ?? "");
      emailController.text = "";
      loginType = "otp";
      redirectUser(result, isOtp: true, loginType: "phone");
    } catch (e, st) {
      handleLoading(false);
      LogUtils.printError("ERROR ::::::$e, $st");
      AppSnackBar.showErrorSnackBar(
        message: "Enter the correct verification code",
        isError: true,
      );
    }
  }

  clearTextField() {
    fullNameController.clear();
    emailController.clear();
    phoneController.clear();
    referralController.clear();
    passwordController.clear();
    confirmPasswordController.clear();
  }

  Future<void> verifyOtp(String otp) async {
    await FireBaseNotification().ensureToken();

    await processApi(
      () => AuthService.verifyOtp(
        otp: otp,
        phone: phoneController.text.trim(),
        fcm: FireBaseNotification().fcmToken,
        countryCode: countryCode.value,
      ),
      result: (result) {
        AppPreference.setBoolean(AppPreference.onboardingDone, value: true);
        AppConstant().userLoginType = LoginType.otp.name;
        LogUtils.showLogs(message: "boddy:::$result");
        AppSnackBar.showErrorSnackBar(message: result.message ?? "");
        emailController.text = "";
        loginType = "otp";
        redirectUser(result, isOtp: true, loginType: "phone");
      },
      loading: handleLoading,
      error: (error, stack) {},
    );
  }

  Future<Map> firbaseEmailLogin({
    required String email,
    required String password,
  }) async {
    final FirebaseAuth auth = FirebaseAuth.instance;
    Map res = {'old': true, "done": false};
    try {
      UserCredential userCredential = await auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      LogUtils.printWhite("✅ Logged in as ${userCredential.user!.email}");
      AppSnackBar.showErrorSnackBar(
        message: "${AppString.emailVeriflinkSend.tr} $email",
        dismisDuration: 10,
        isError: true,
      );
      res['done'] = true;
      res['old'] = false;
      FirebaseAuth.instance.currentUser?.sendEmailVerification();
      return res;
    } on FirebaseAuthException catch (e) {
      LogUtils.printWhite("ECODE::::::${e.code}");
      if (e.code == 'email-already-in-use') {
        LogUtils.printWhite("👤 User already register Sign in ...");
        try {
          UserCredential newUser = await auth.signInWithEmailAndPassword(
            email: email,
            password: password,
          );
          LogUtils.printWhite(
            "✅ New account created for ${newUser.user!.email}",
          );

          res['done'] = true;
          return res;
        } on FirebaseAuthException catch (createError) {
          LogUtils.printWhite(
            "❌ sign  in  user: ${createError.code}::${createError.message}",
          );
          handleLoading(false);
          AppSnackBar.showErrorSnackBar(
            message: createError.code,
            isError: true,
          );

          return res;
        }
      } else if (e.code == 'wrong-password') {
        LogUtils.printWhite("❌ Wrong password for this account");
        handleLoading(false);
        AppSnackBar.showErrorSnackBar(
          message: AppString.wrongPassword.tr,
          isError: true,
        );
        return res;
      } else {
        LogUtils.printWhite("❌ Auth error: ${e.message}");
        handleLoading(false);
        AppSnackBar.showErrorSnackBar(message: "Try Again", isError: true);
        return res;
      }
    }
  }

  Future<dynamic> emailLogin() async {
    dynamic data;
    handleLoading(true);

    try {
      data = await AuthService.emailCheck(email: emailController.text.trim());
      log(">>>>>>>>$data");
      LogUtils.printSuccess(data.toString());
    } catch (e) {
      LogUtils.printAction("Email check error ::$e");
    }

    if (data == null) {
      handleLoading(false);
      return;
    }

    if (data['data']['is_register'] == 1 &&
        data['data']['login_device'] != "email") {
      handleLoading(false);
      AppSnackBar.showErrorSnackBar(
        message: AppString.emailAlreadyRegister.tr,
        isError: true,
      );
      debugPrint("DATA::::$data");
      return;
    } else {
      Map result = await firbaseEmailLogin(
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
      );

      if (result['done']) {
        FirebaseAuth.instance.currentUser?.reload();
        if (FirebaseAuth.instance.currentUser?.emailVerified == false) {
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

        await FireBaseNotification().ensureToken();
        await processApi(
          () => AuthService.emailLogin(
            email: emailController.text.trim(),
            pass: passwordController.text.trim(),
            fcmToken: FireBaseNotification().fcmToken,
            loginType: "email",
            fUid: FirebaseAuth.instance.currentUser?.uid ?? "",
          ),
          result: (data) {
            LogUtils.showLogs(message: "boddy:::${data.toJson()}");
            AppPreference.setBoolean(AppPreference.onboardingDone, value: true);
            AppConstant().userLoginType = LoginType.email.name;
            phoneController.text = "";
            redirectUser(data, loginType: "email");
          },
          loading: handleLoading,
        );
      }

      handleLoading(false);
    }
  }

  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  bool _googleSignInInitialized = false;

  Future<void> _ensureGoogleSignInInitialized() async {
    if (_googleSignInInitialized) return;
    await _googleSignIn.initialize();
    _googleSignInInitialized = true;
  }

  bool _isGoogleSignInInProgress = false;
  String googleEmail = "";

  Future<UserLoginModel> _googleAuthLogin() async {
    try {
      if (FirebaseAuth.instance.currentUser != null) {
        try {
          await _googleSignIn.signOut();
        } catch (_) {}
        await FirebaseAuth.instance.signOut();
      }

      await _ensureGoogleSignInInitialized();
      final GoogleSignInAccount googleUser;
      try {
        googleUser = await _googleSignIn.authenticate();
      } on GoogleSignInException catch (e) {
        if (e.code == GoogleSignInExceptionCode.canceled) {
          throw "User are close";
        }
        rethrow;
      }
      final GoogleSignInAuthentication googleAuth = googleUser.authentication;

      final GoogleSignInClientAuthorization authorization =
          await googleUser.authorizationClient.authorizationForScopes([
            'email',
          ]) ??
          await googleUser.authorizationClient.authorizeScopes(['email']);

      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: authorization.accessToken,
        idToken: googleAuth.idToken,
      );
      final UserCredential userCredential = await FirebaseAuth.instance
          .signInWithCredential(credential);

      googleEmail = userCredential.user?.email ?? "";
      String name = userCredential.user?.displayName ?? "";

      await FireBaseNotification().ensureToken();
      return await AuthService.googleLogin(
        fUid: FirebaseAuth.instance.currentUser?.uid ?? "",
        email: userCredential.user?.email ?? "",
        fcmToken: FireBaseNotification().fcmToken,
        type: "google",
        name: name,
      );
    } on FirebaseAuthException catch (e, st) {
      LogUtils.printWhite("ERROR:::$e\n\n$st");
      log(">>>>>>>>>>>>>>>>$e, $st");
      if (e.code != 'web-context-already-presented') {
        AppSnackBar.showErrorSnackBar(
          message: e.message ?? e.code,
          isError: true,
        );
      }
      rethrow;
    } catch (e, st) {
      LogUtils.printWhite("ERROR:::$e\n\n$st");
      log(">>>>>>>>>>>>>>>>$e, $st");
      if (e == "User are close") {
      } else if (e.toString() ==
          "PlatformException(sign_in_failed, com.google.GIDSignIn, access_denied, null)") {
      } else {
        AppSnackBar.showErrorSnackBar(message: e.toString(), isError: true);
      }

      rethrow;
    }
  }

  Future googleLogin() async {
    if (_isGoogleSignInInProgress) return;
    _isGoogleSignInInProgress = true;
    try {
      await processApi(
        () => _googleAuthLogin(),
        result: (data) {
          LogUtils.showLogs(message: "boddy:::$data");
          AppPreference.setBoolean(AppPreference.onboardingDone, value: true);
          AppConstant().userLoginType = LoginType.google.name;

          phoneController.text = "";

          redirectUser(data, loginType: "google");
        },
        loading: handleLoading,
      );
    } finally {
      _isGoogleSignInInProgress = false;
    }
  }

  Future<UserLoginModel> _appleUserLogin() async {
    final appleCredential = await SignInWithApple.getAppleIDCredential(
      scopes: [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
    );

    String appleToken = appleCredential.identityToken ?? "";
    Map<String, dynamic> decodedToken = JwtDecoder.decode(appleToken);

    log(">>>>>>>${decodedToken}");

    String userEmail = decodedToken["email"];
    googleEmail = userEmail;
    String userId = decodedToken["sub"];
    String userName = appleCredential.givenName ?? "";

    await FireBaseNotification().ensureToken();

    return await AuthService.googleLogin(
      email: googleEmail,
      fcmToken: FireBaseNotification().fcmToken,
      type: "apple",
      name: userName,
      id: userId,
      fUid: FirebaseAuth.instance.currentUser?.uid ?? "",
    );
  }

  Future appleLogin() async {
    processApi(
      () => _appleUserLogin(),
      result: (data) {
        AppPreference.setBoolean(AppPreference.onboardingDone, value: true);
        AppConstant().userLoginType = LoginType.google.name;
        phoneController.text = "";

        redirectUser(data, loginType: "apple");
      },
      loading: handleLoading,
    );
  }

  String loginType = "";

  Future<void> redirectUser(
    UserLoginModel data, {
    bool isOtp = false,
    required String loginType,
  }) async {
    clearTextField();
    this.loginType = loginType;

    final previousUserId = AppPreference.getString(AppPreference.userId);
    final newUserId = data.user?.id ?? "";
    if (previousUserId.isNotEmpty &&
        newUserId.isNotEmpty &&
        previousUserId != newUserId) {
      AppPreference.removeKey(AppPreference.pendingDriverReview);
    }

    AppPreference.setString(AppPreference.userToken, data.token ?? "");
    AppPreference.setString(AppPreference.userId, newUserId);

    unawaited(SettingsController.to.loadLanguageAfterAuth());

    if (data.user?.isRegister == "1") {
      AppPreference.setBoolean(AppPreference.userLogin, value: true);
      // Location first on home, then notification popup.
      FireBaseNotification.askAfterLogin = true;
      Navigation.replaceAll(Routes.dashboardScreen);
    } else {
      handleLoading(false);
      try {
        rEmailController.text = data.user?.email ?? "";
        phoneController.text = data.user?.phone ?? "";
        fullNameController.text = data.user?.name ?? "";
        String countryCodes = (data.user?.countryCode ?? "").isEmpty
            ? "+91"
            : data.user?.countryCode ?? "";

        String code = countryCodes.split("+").last;

        countryCode.value = countryCodes;
        selectedDialogCountry.value = CountryPickerUtils.getCountryByPhoneCode(
          code,
        );

        AuthPhoneEmailModel model = AuthPhoneEmailModel(
          email: emailController.text.trim(),
          password: passwordController.text.trim(),
          countryCode: data.user?.countryCode ?? "+91",
          phone: data.user?.phone ?? "",
        );
        if (isOtp) {
          Navigation.replace(Routes.registerScreen, arguments: model);
        } else {
          Navigation.pushNamed(Routes.registerScreen, arg: model);
        }
        AppPreference.setString(
          AppPreference.userLoginDetailsModel,
          jsonEncode(model.toJson()),
        );
      } catch (e, st) {
        LogUtils.printWhite("ERROR:::$e, $st");
      }
    }
  }

  // todo: SinUp

  TextEditingController fullNameController = TextEditingController();
  TextEditingController referralController = TextEditingController();
  RxString gender = "Male".obs;

  Future<void> userRegister() async {
    await FireBaseNotification().ensureToken();

    processApi(
      () => AuthService.registerUser(
        gender: gender.value,
        phone: phoneController.text.trim(),
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
        fcmToken: FireBaseNotification().fcmToken,
        fullName: fullNameController.text.trim(),
        referral: referralController.text.trim(),
        countryCode: countryCode.value,
      ),
      result: (result) {
        AppPreference.setUserModel(result.user);

        LogUtils.printSuccess(result.toString());
        AppPreference.setBoolean(AppPreference.userLogin, value: true);
        Navigation.pushNamed(Routes.termServiceScreen);
      },
      loading: handleLoading,
    );
  }
}
