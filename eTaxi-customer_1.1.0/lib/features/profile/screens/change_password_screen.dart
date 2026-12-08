import 'package:e_taxi/features/auth/controller/auth_controller.dart';
import 'package:e_taxi/features/profile/controller/profile_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/validation_utils.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';
import 'package:country_pickers/utils/utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/routes/navigation.dart';

/// Logged-in phone users change their password with the current one.
/// "Forgot password" runs the OTP → set password flow for their number.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final profileController = Get.find<ProfileController>();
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

  Future<void> _forgotPassword() async {
    final user = profileController.userModel.value;
    final countryCode = (user?.countryCode ?? "").isEmpty
        ? "+91"
        : user!.countryCode!;
    final authController = Get.put(AuthController());
    authController.phoneController.text = user?.phone ?? "";
    authController.countryCode.value = countryCode;
    authController.selectedDialogCountry.value =
        CountryPickerUtils.getCountryByPhoneCode(countryCode.split("+").last);
    await authController.startSetPassword(isLoggedIn: true);
  }

  Future<void> _submit() async {
    final current = currentPasswordController.text.trim();
    final newPassword = newPasswordController.text.trim();
    if (current.textDataIsNotValid(AppString.enterCurrentPassword.tr) ||
        !newPassword.isValidPassword() ||
        !confirmPasswordController.text.trim().isValidConfirmPassword(
          newPassword,
        )) {
      return;
    }

    final message = await profileController.changePassword(
      currentPassword: current,
      newPassword: newPassword,
    );
    if (message == null) return;
    // Pop before the snackbar: Get.back() closes an open snackbar first.
    Navigation.pop();
    if (message.isNotEmpty) AppSnackBar.showErrorSnackBar(message: message);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: AppColors.whiteGrey,
      appBar: CustomAppBar(
        centerTitle: false,
        title: AppString.changePassword.tr,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomTextField(
              controller: currentPasswordController,
              hintText: AppString.enterCurrentPassword.tr,
              title: AppString.currentPassword.tr,
              isPasswordField: true,
              textInputAction: TextInputAction.next,
            ),
            4.verticalSpace,
            Align(
              alignment: AlignmentGeometry.centerRight,
              child: GestureDetector(
                onTap: _forgotPassword,
                child: CommonText(
                  string: AppString.forgotPassword.tr,
                  color: AppColors.mainPrimaryColor,
                ),
              ),
            ),
            16.verticalSpace,
            CustomTextField(
              controller: newPasswordController,
              hintText: AppString.enterNewPassword.tr,
              title: AppString.newPassword.tr,
              isPasswordField: true,
              textInputAction: TextInputAction.next,
            ),
            16.verticalSpace,
            CustomTextField(
              controller: confirmPasswordController,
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
            text: AppString.changePassword.tr,
            onTap: _submit,
          ),
        ),
      ),
    );
  }
}
