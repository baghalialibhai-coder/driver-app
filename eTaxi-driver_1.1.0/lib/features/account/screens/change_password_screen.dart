import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/validation_utils.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/features/account/controller/account_controller.dart';

/// Logged-in phone driver changes their password with the current one
/// (`POST /driver/change-password`).
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _accountController = Get.find<AccountController>();
  final currentPasswordController = TextEditingController();
  final newPasswordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    currentPasswordController.dispose();
    newPasswordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final currentPassword = currentPasswordController.text.trim();
    final newPassword = newPasswordController.text.trim();
    if (currentPassword.isEmpty) {
      showError(AppString.pleaseEnterYourPassword.tr);
      return;
    }
    if (!newPassword.isValidPassword() ||
        !confirmPasswordController.text.trim().isValidConfirmPassword(
          newPassword,
        )) {
      return;
    }
    FocusScope.of(context).unfocus();
    final message = await _accountController.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    if (message == null || !mounted) return;
    // Close the page first: Get.back() closes an open snackbar instead of the
    // route, so showing the message before popping kept the user here.
    Navigator.of(context).pop();
    AppSnackBar.showErrorSnackBar(
      message: message.isNotEmpty
          ? message
          : AppString.passwordChangedSuccessfully.tr,
      isError: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteGrey,
      appBar: CustomAppBar(
        centerTitle: false,
        title: AppString.changePassword.tr,
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16.h,
          children: [
            CustomTextField(
              title: AppString.currentPassword.tr,
              controller: currentPasswordController,
              hintText: "Test@123",
              prefixIcon: IconAsset.password,
              isPasswordField: true,
              textInputAction: TextInputAction.next,
            ),
            CustomTextField(
              title: AppString.newPassword.tr,
              controller: newPasswordController,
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
          child: CustomButton(text: AppString.submit.tr, onTap: _submit),
        ),
      ),
    );
  }
}
