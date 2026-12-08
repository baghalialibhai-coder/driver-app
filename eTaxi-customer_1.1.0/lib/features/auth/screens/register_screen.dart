import 'package:e_taxi/features/auth/controller/auth_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/utils/validation_utils.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/utils/app_country_picker.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';
import 'package:e_taxi/commons/widgets/custome_dropdown.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _authController = Get.put<AuthController>(AuthController());
  List<String> genderList = [AppString.male, AppString.female, AppString.other];

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: AppColors.whiteGrey,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppColors.whiteGrey,
        body: SafeArea(
          bottom: Utils().checkPlatForm,
          child: Padding(
            padding: EdgeInsetsGeometry.symmetric(horizontal: 16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 64.h,
                  child: GestureDetector(
                    onTap: () {
                      Get.back();
                    },
                    behavior: HitTestBehavior.translucent,
                    child: Container(
                      height: 48.h,
                      width: 48.h,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.whiteGrey,
                        boxShadow: [
                          BoxShadow(
                            blurRadius: 8,
                            spreadRadius: 0,
                            offset: Offset(0, 1),
                            color: AppColors.blackColor.withValues(alpha: .4),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: CustomImage(image: IconAsset.arrowLeftIcon),
                    ),
                  ),
                ),
                16.verticalSpace,
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CommonText(
                          string: AppString.createYourProfile.tr,
                          fontSize: 22.sp,
                          fontWeight: FontWeight.w500,
                        ),
                        8.verticalSpace,
                        CommonText(
                          string: AppString.signUpFewSimpleStep.tr,
                          softWrap: true,
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondaryColor,
                        ),
                        34.verticalSpace,

                        CustomTextField(
                          controller: _authController.fullNameController,
                          hintText: AppString.enterYourFullName.tr,
                          title: AppString.fullName.tr,

                          textinputformate: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[a-zA-Z ]'),
                            ),
                          ],
                        ),
                        16.verticalSpace,

                        CustomTextField(
                          controller: _authController.rEmailController,
                          hintText: AppString.enterYourEmail.tr,
                          title: AppString.email.tr,
                          readOnly: _authController.loginType != "phone",
                        ),
                        16.verticalSpace,
                        CommonText(
                          string: AppString.mobileNumber.tr,
                          fontWeight: FontWeight.w500,
                          fontSize: 12.sp,
                        ),
                        4.verticalSpace,
                        IgnorePointer(
                          ignoring: _authController.loginType == "phone",
                          child: PhoneNumberField(
                            controller: _authController.phoneController,
                            country: _authController.selectedDialogCountry,
                            onCountryPicked: _authController.onCountryPicked,
                            fillColor: AppColors.whiteColor,
                          ),
                        ),
                        16.verticalSpace,

                        if (_authController.loginType == "phone") ...[
                          CustomTextField(
                            controller: _authController.passwordController,
                            hintText: AppString.enterYourPassword.tr,
                            title: AppString.password.tr,
                            isPasswordField: true,
                          ),
                          16.verticalSpace,
                          CustomTextField(
                            controller:
                                _authController.confirmPasswordController,
                            hintText: AppString.reEnterYourPassword.tr,
                            title: AppString.confirmPassword.tr,
                            isPasswordField: true,
                          ),
                          16.verticalSpace,
                        ],

                        CommonText(
                          string: AppString.gender.tr,
                          fontWeight: FontWeight.w500,
                          fontSize: 12.sp,
                        ),
                        4.verticalSpace,
                        CutomeDropDownButton1(
                          value: _authController.gender,
                          hintValue: AppString.male.tr,
                          listData: genderList,
                          onChange: (event) {
                            _authController.gender.value = event ?? "";
                          },
                        ),

                        16.verticalSpace,

                        CustomTextField(
                          controller: _authController.referralController,
                          hintText: "25TY522",
                          title: AppString.referralCode.tr,
                        ),
                        75.verticalSpace,
                        CustomButton(
                          text: AppString.joinNow.tr,
                          onTap: () async {
                            if (_authController.fullNameController.text
                                .trim()
                                .textDataIsNotValid(
                                  AppString.fullNameRequired.tr,
                                )) {
                              LogUtils.printAction("HERE");
                              return;
                            }

                            if (_authController.loginType != "phone" &&
                                !_authController.rEmailController.text
                                    .trim()
                                    .isValidEmail()) {
                              return;
                            }

                            if (!_authController.phoneController.text
                                .phoneValid(
                                  _authController.phoneController.text.trim(),
                                  _authController.countryCode.value,
                                )) {
                              return;
                            }

                            if (_authController.loginType == "phone") {
                              final password = _authController
                                  .passwordController
                                  .text
                                  .trim();
                              if (!password.isValidPassword() ||
                                  !_authController
                                      .confirmPasswordController
                                      .text
                                      .trim()
                                      .isValidConfirmPassword(password)) {
                                return;
                              }
                            }

                            _authController.userRegister();
                          },
                        ),
                        15.verticalSpace,
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
