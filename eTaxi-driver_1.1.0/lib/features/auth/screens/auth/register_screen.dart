import 'dart:io';

import 'package:e_taxi/features/auth/controller/auth_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/validation_utils.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/commons/widgets/dotted_widget.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/commons/widgets/app_country_picker.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/webview_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _constants = Constants();

  /// Login methods enabled in admin settings.
  bool get _mobileEnabled => _constants.mobileAuthEnabled;
  bool get _emailEnabled => _constants.emailAuthEnabled;
  bool get _googleEnabled => _constants.googleAuthEnabled;
  bool get _appleEnabled => Platform.isIOS && _constants.appleAuthEnabled;

  bool get _hasCredentialForm => _mobileEnabled || _emailEnabled;
  bool get _canSwitchPhoneEmail => _mobileEnabled && _emailEnabled;
  bool get _hasOtherMethods =>
      _googleEnabled || _appleEnabled || _canSwitchPhoneEmail;

  /// Start on phone unless only email login is enabled.
  late final RxBool isPhone = (_mobileEnabled || !_emailEnabled).obs;
  final _authController = Get.find<AuthController>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteGrey,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                34.verticalSpace,
                CommonText(
                  string: AppString.signInStart.tr,
                  fontSize: 24.sp,
                  fontWeight: FontWeight.w500,
                  softWrap: true,
                ),
                if (_hasCredentialForm) ...[
                  8.verticalSpace,
                  Obx(
                    () => CommonText(
                      string: isPhone.value
                          ? AppString.usePhoneNumberAccount.tr
                          : AppString.useEmailAccount.tr,
                      fontSize: 16.sp,
                      color: AppColors.textCaptionColor,
                      softWrap: true,
                    ),
                  ),
                  32.verticalSpace,

                  Obx(
                    () => isPhone.value
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CommonText(
                                string: AppString.mobileNumber.tr,
                                fontWeight: FontWeight.w500,
                                fontSize: 12.sp,
                              ),
                              4.verticalSpace,
                              Container(
                                height: 56.h,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.all(
                                    Radius.circular(6.r),
                                  ),
                                  border: Border.all(
                                    color: AppColors.textFieldBorderColor,
                                  ),
                                ),

                                child: Row(
                                  children: [
                                    Obx(
                                      () => CountryPickerWidget(
                                        phoneController:
                                            TextEditingController(),
                                        country: _authController
                                            .selectedDialogCountry
                                            .value,
                                      ).paddingOnly(right: 10.w),
                                    ),
                                    Expanded(
                                      child: Theme(
                                        data: ThemeData(
                                          textSelectionTheme:
                                              TextSelectionThemeData(
                                                selectionHandleColor:
                                                    AppColors.mainPrimaryColor,
                                                selectionColor:
                                                    AppColors.transparent,
                                              ),
                                        ),
                                        child: TextFormField(
                                          cursorColor:
                                              AppColors.mainPrimaryColor,
                                          controller:
                                              _authController.phoneController,
                                          style: TextStyle(
                                            fontSize: 14.sp,
                                            color: AppColors.textPrimaryColor,
                                          ),
                                          decoration: InputDecoration(
                                            contentPadding:
                                                EdgeInsets.symmetric(
                                                  vertical: 18.h,
                                                ),
                                            hintStyle: TextStyle(
                                              color: AppColors.hintTextColor,
                                              fontSize: 14.sp,
                                            ),
                                            hintText: "9988776655",
                                            border: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                          ),
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                            LengthLimitingTextInputFormatter(
                                              16,
                                            ),
                                          ],
                                          onChanged: (value) {
                                            if (_authController
                                                .isPasswordStep
                                                .value) {
                                              _authController
                                                  .resetPhonePasswordStep();
                                            }
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (_authController.isPasswordStep.value) ...[
                                16.verticalSpace,
                                CustomTextField(
                                  title: AppString.password.tr,
                                  controller:
                                      _authController.passwordController,
                                  hintText: "Test@123",
                                  prefixIcon: IconAsset.password,
                                  isPasswordField: true,
                                ),
                                2.verticalSpace,
                                GestureDetector(
                                  onTap: () {
                                    _authController.passwordController.clear();
                                    _authController.forgotPhonePassword();
                                  },
                                  child: Align(
                                    alignment: AlignmentGeometry.centerRight,
                                    child: CommonText(
                                      string: AppString.forgotPassword.tr,
                                    ),
                                  ),
                                ),
                              ],
                              32.verticalSpace,
                              CustomButton(
                                text: AppString.verify.tr,
                                textColor: AppColors.textPrimaryColor,
                                onTap: () async {
                                  if (!_authController.phoneController.text
                                      .trim()
                                      .phoneValid(
                                        _authController.phoneController.text
                                            .trim(),
                                        _authController.countryCode.value,
                                      )) {
                                    return;
                                  }
                                  if (_authController.isPasswordStep.value) {
                                    _authController.phonePasswordLogin();
                                  } else {
                                    _authController.continueWithPhone();
                                  }
                                },
                              ),
                            ],
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,

                            children: [
                              CustomTextField(
                                title: AppString.email.tr,
                                controller: TextEditingController(),
                                hintText: "Demo@gmail.com",
                                prefixIcon: IconAsset.email,
                                onChanged: (value) {
                                  _authController.email = value;
                                },
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                              ),
                              16.verticalSpace,
                              CustomTextField(
                                title: AppString.password.tr,
                                controller: TextEditingController(),
                                hintText: "Test@123",
                                prefixIcon: IconAsset.password,
                                isPasswordField: true,
                                onChanged: (value) {
                                  _authController.password = value;
                                },
                              ),
                              2.verticalSpace,
                              GestureDetector(
                                onTap: () {
                                  Navigation.pushNamed(
                                    Routes.forgotPasswordScreen,
                                  );
                                },
                                child: Align(
                                  alignment: AlignmentGeometry.centerRight,
                                  child: CommonText(
                                    string: AppString.forgotPassword.tr,
                                  ),
                                ),
                              ),
                              32.verticalSpace,
                              CustomButton(
                                text: AppString.verify.tr,
                                textColor: AppColors.textPrimaryColor,
                                onTap: () async {
                                  if (!_authController.email.isValidEmail() ||
                                      !_authController.password
                                          .trim()
                                          .isValidPassword()) {
                                    return;
                                  }
                                  _authController.emailLogin();
                                },
                              ),
                            ],
                          ),
                  ),
                ],
                if (_hasCredentialForm && _hasOtherMethods) ...[
                  48.verticalSpace,
                  SizedBox(
                    height: 20.h,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(child: DottedWidget()),
                        24.horizontalSpace,
                        CommonText(
                          string: AppString.orLoginWith.tr,
                          color: AppColors.bodyText,
                        ),
                        24.horizontalSpace,
                        Expanded(child: DottedWidget()),
                      ],
                    ),
                  ),
                  38.verticalSpace,
                ] else
                  32.verticalSpace,
                if (_googleEnabled)
                  CommonLoginButton(
                    image: IconAsset.google,
                    title: AppString.continueWithGoogle.tr,
                    onTap: () {
                      _authController.phoneController.clear();
                      _authController.resetPhonePasswordStep();
                      _authController.password = "";
                      _authController.email = "";

                      _authController.googleLogin();
                    },
                  ),
                if (_appleEnabled)
                  CommonLoginButton(
                    image: IconAsset.apple,
                    title: AppString.continueWithApple.tr,
                    onTap: () async {
                      _authController.phoneController.clear();
                      _authController.resetPhonePasswordStep();
                      _authController.password = "";
                      _authController.email = "";

                      _authController.appleLogin();
                    },
                  ),
                if (_canSwitchPhoneEmail)
                  Obx(
                    () => CommonLoginButton(
                      image: isPhone.value == false
                          ? IconAsset.phone
                          : IconAsset.email,
                      title: isPhone.value
                          ? AppString.continueWithEmail.tr
                          : AppString.continueWithPhone.tr,
                      onTap: () {
                        _authController.phoneController.clear();
                        _authController.resetPhonePasswordStep();
                        _authController.password = "";
                        _authController.email = "";
                        isPhone.value = !isPhone.value;
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        bottom: Utils().checkPlatForm,
        child: Container(
          margin: EdgeInsets.only(bottom: 24.h),
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          child: RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              text: AppString.loginInAgreeOur.tr + "\n",
              style: TextStyle(
                fontSize: 14.sp,
                color: AppColors.titleTextColor,
                height: 1.5,
              ),
              children: [
                TextSpan(
                  text: AppString.termOfService.tr,
                  style: TextStyle(
                    color: AppColors.mainPrimaryColor,
                    fontWeight: FontWeight.w400,
                    fontSize: 14.sp,
                  ),
                  recognizer: TapGestureRecognizer()
                    ..onTap = () {
                      Get.to(
                        () => WebviewScreen(webUrl: Constants().termsCondition),
                      );
                    },
                ),
                TextSpan(text: ' ${AppString.and.tr} '),
                TextSpan(
                  text: AppString.privacyPolicy.tr,
                  style: TextStyle(
                    color: AppColors.mainPrimaryColor,
                    fontWeight: FontWeight.w400,
                  ),
                  recognizer: TapGestureRecognizer()
                    ..onTap = () {
                      Get.to(
                        () => WebviewScreen(webUrl: Constants().privacyPolicy),
                      );
                    },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CommonLoginButton extends StatelessWidget {
  const CommonLoginButton({
    required this.image,
    required this.title,
    required this.onTap,
    super.key,
  });

  final String image;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 56.h,
        margin: EdgeInsets.only(bottom: 8.h),

        decoration: BoxDecoration(
          border: Border.all(color: AppColors.textFieldBorderColor, width: 1),
          borderRadius: BorderRadius.circular(8.r),
        ),
        alignment: Alignment.center,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CustomImage(image: image, fit: BoxFit.cover, ht: 24.w, wt: 24.w),
            16.horizontalSpace,
            CommonText(
              string: title,
              fontSize: 14.sp,
              fontWeight: FontWeight.w400,
            ),
          ],
        ),
      ),
    );
  }
}
