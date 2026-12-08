import 'package:e_taxi/features/auth/controller/auth_controller.dart';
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

/// Shown after the phone OTP for forgot password, or for a registered user
/// who has no password yet. Saving logs the user in with the new password.
class SetPasswordScreen extends StatefulWidget {
  const SetPasswordScreen({super.key});

  @override
  State<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends State<SetPasswordScreen> {
  final _authController = Get.put(AuthController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: AppColors.whiteGrey,
      appBar: CustomAppBar(centerTitle: false, title: AppString.setPassword.tr),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CommonText(
              string: AppString.setPasswordSubtitle.tr,
              softWrap: true,
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondaryColor,
            ),
            24.verticalSpace,
            CustomTextField(
              controller: _authController.passwordController,
              hintText: AppString.enterYourPassword.tr,
              title: AppString.password.tr,
              isPasswordField: true,
              textInputAction: TextInputAction.next,
            ),
            16.verticalSpace,
            CustomTextField(
              controller: _authController.confirmPasswordController,
              hintText: AppString.reEnterYourPassword.tr,
              title: AppString.confirmPassword.tr,
              isPasswordField: true,
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 16.w,
            left: 16.w,
            right: 16.w,
          ),
          child: CustomButton(
            text: AppString.setPassword.tr,
            onTap: () async {
              final password = _authController.passwordController.text.trim();
              if (!password.isValidPassword() ||
                  !_authController.confirmPasswordController.text
                      .trim()
                      .isValidConfirmPassword(password)) {
                return;
              }
              await _authController.setPassword();
            },
          ),
        ),
      ),
    );
  }
}
