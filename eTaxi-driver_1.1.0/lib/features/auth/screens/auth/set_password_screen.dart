import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/validation_utils.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/features/auth/controller/auth_controller.dart';

/// Shown after the phone OTP is verified for a driver who has no password
/// yet (or forgot it). Sets it via `password/reset`, then logs in.
class SetPasswordScreen extends StatefulWidget {
  const SetPasswordScreen({super.key});

  @override
  State<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends State<SetPasswordScreen> {
  final _authController = Get.find<AuthController>();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteGrey,
      appBar: CustomAppBar(centerTitle: false, title: AppString.setPassword.tr),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16.h,
          children: [
            CommonText(
              string:
                  "${AppString.setPasswordSubtitle.tr} ${_authController.countryCode.value} ${_authController.phoneController.text.trim()}",
              softWrap: true,
              fontWeight: FontWeight.w500,
              fontSize: 16.sp,
              color: AppColors.textCaptionColor,
            ),
            CustomTextField(
              title: AppString.password.tr,
              controller: passwordController,
              hintText: "Test@123",
              prefixIcon: IconAsset.password,
              isPasswordField: true,
              textInputAction: TextInputAction.next,
            ),
            CustomTextField(
              title: AppString.confirmPassword.tr,
              controller: confirmPasswordController,
              hintText: "Test@123",
              prefixIcon: IconAsset.password,
              isPasswordField: true,
            ),
          ],
        ).paddingAll(16.w),
      ),
      bottomNavigationBar: SafeArea(
        bottom: Utils().checkPlatForm,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 16.w,
            left: 16.w,
            right: 16.w,
          ),
          child: CustomButton(
            text: AppString.submit.tr,
            onTap: () {
              final password = passwordController.text.trim();
              if (!password.isValidPassword() ||
                  !confirmPasswordController.text.trim().isValidConfirmPassword(
                    password,
                  )) {
                return;
              }
              FocusScope.of(context).unfocus();
              _authController.setPhonePassword(password);
            },
          ),
        ),
      ),
    );
  }
}
