import 'dart:io';

import 'package:e_taxi/features/home/common/widgets/app_dialog.dart';
import 'package:e_taxi/features/profile/controller/profile_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:e_taxi/utils/utils.dart';

import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/cachenetworkimage.dart';
import 'package:e_taxi/commons/widgets/webview_screen.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/splash/repositories/settings_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final profileController = Get.find<ProfileController>();
  bool _isSharing = false;

  Future<void> _shareApp() async {
    if (_isSharing) return;

    setState(() => _isSharing = true);
    try {
      final link = Platform.isAndroid
          ? AppConstant().androidLink
          : AppConstant().iosLink;
      await Utils.shareText(
        context,
        "${AppConstant().appName}, Referral Code : ${profileController.userModel.value?.referralCode ?? ""}\n\n$link",
      );
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteGrey,
      appBar: CustomAppBar(
        title: AppString.profile.tr,
        centerTitle: false,
        leading: SizedBox(width: 16.w),
        leadingSize: 16.w,
        titleTextSize: 20.sp,
      ),
      body: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w),
        child: RefreshIndicator(
          onRefresh: () async {
            await profileController.getUserData(isRedirect: true);
          },
          child: SingleChildScrollView(
            physics: AlwaysScrollableScrollPhysics(),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                12.verticalSpace,
                Obx(
                  () => Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 14.w,
                      vertical: 8.h,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8.r),
                      color: AppColors.whiteColor,
                      border: Border.all(color: AppColors.mainPrimaryColor),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(100.r),

                          child: NetworkImageWidget(
                            image:
                                profileController
                                    .userModel
                                    .value
                                    ?.profilePhoto ??
                                "",
                            displayName:
                                profileController.userModel.value?.name ?? "",
                            ht: 62.w,
                            wt: 62.w,
                          ),
                        ),
                        10.horizontalSpace,
                        Expanded(
                          child: Obx(
                            () => Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CommonText(
                                  string:
                                      profileController.userModel.value?.name ??
                                      "",
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w500,
                                ),
                                8.verticalSpace,
                                CommonText(
                                  string:
                                      profileController
                                          .userModel
                                          .value
                                          ?.phone ??
                                      "",
                                  fontSize: 14.sp,
                                ),
                              ],
                            ),
                          ),
                        ),
                        10.horizontalSpace,
                        GestureDetector(
                          onTap: () {
                            Navigation.pushNamed(Routes.editProfileScreen);
                          },
                          child: Container(
                            padding: EdgeInsets.all(8.w),
                            decoration: BoxDecoration(
                              color: AppColors.whiteGrey,
                              borderRadius: BorderRadius.circular(16.r),
                            ),
                            child: CustomImage(image: IconAsset.edit),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                12.verticalSpace,

                Obx(
                  () => Column(
                    spacing: 12.h,
                    children: [
                      for (final (image, title, onTap) in _menuItems())
                        commonWidget(image: image, title: title, onTap: onTap),
                    ],
                  ),
                ),
                16.verticalSpace,
                CustomButton(
                  text: AppString.logOut.tr,
                  prefixIconWidget: CustomImage(image: IconAsset.logout),
                  spaceBetweenIconAndText: 8.w,
                  onTap: () {
                    AppDialog.commonDialog(
                      childs: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CustomImage(
                            image: ImagesAsset.logoutImage,
                            ht: 168.h,
                          ),
                          16.verticalSpace,
                          CommonText(
                            string: AppString.dontLeaveHanging.tr,
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w500,
                          ),
                          12.verticalSpace,
                          CommonText(
                            string: AppString.logOutString.tr,
                            fontSize: 14.sp,
                            color: AppColors.textCaptionColor,
                          ),
                          16.verticalSpace,
                          CustomButton(
                            text: AppString.cancelIStay.tr,
                            onTap: () async {
                              Navigation.pop();
                            },
                          ),
                          16.verticalSpace,
                          CustomButton(
                            text: AppString.yesLogOut.tr,
                            buttonColor: AppColors.whiteColor,
                            borderColor: AppColors.titleTextColor,
                            onTap: () async {
                              Navigation.pop();
                              await profileController.logOutAccount();
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
                20.verticalSpace,
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Rows of the profile menu: icon, title and tap action.
  List<(String, String, VoidCallback)> _menuItems() {
    void openPage(String url) => Get.to(() => WebviewScreen(webUrl: url));
    return [
      (
        IconAsset.notification,
        AppString.notification.tr,
        () => Navigation.pushNamed(Routes.notificationScreen),
      ),
      (
        IconAsset.safety,
        AppString.safety.tr,
        () => Navigation.pushNamed(Routes.safetyScreen),
      ),
      (
        IconAsset.refer,
        AppString.referEarn.tr,
        () => Navigation.pushNamed(Routes.referScreen),
      ),
      (
        IconAsset.language,
        AppString.language.tr,
        () => Navigation.pushNamed(Routes.languageScreen),
      ),
      (
        IconAsset.rate,
        AppString.rateApp.tr,
        () => InAppReview.instance.openStoreListing(
          appStoreId: AppConstant().appStoreId,
        ),
      ),
      (IconAsset.share, AppString.shareApp.tr, _isSharing ? () {} : _shareApp),
      (
        IconAsset.contact,
        AppString.contactUS.tr,
        () => openPage(AppConstant().contactUs),
      ),
      (
        IconAsset.about,
        AppString.aboutUs.tr,
        () => openPage(AppConstant().aboutUs),
      ),
      (
        IconAsset.safety,
        AppString.privacyPolicy.tr,
        () => openPage(AppConstant().privacyPolicy),
      ),
      (
        IconAsset.term,
        AppString.termsCondition.tr,
        () => openPage(AppConstant().termsCondition),
      ),
      if (profileController.userModel.value?.loginDevice == "phone")
        (
          IconAsset.lock,
          AppString.changePassword.tr,
          () => Navigation.pushNamed(Routes.changePasswordScreen),
        ),
      (IconAsset.delete, AppString.deleteAccount.tr, _confirmDeleteAccount),
    ];
  }

  void _confirmDeleteAccount() {
    AppDialog.commonDialog(
      childs: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CustomImage(image: ImagesAsset.deleteImage, ht: 168.h),
          16.verticalSpace,
          CommonText(
            string: AppString.waitDeleteAccount.tr,
            fontSize: 16.sp,
            fontWeight: FontWeight.w500,
          ),
          12.verticalSpace,
          CommonText(
            string: AppString.deleteAccountText.tr,
            fontSize: 14.sp,
            color: AppColors.textCaptionColor,
          ),
          16.verticalSpace,
          CustomButton(
            text: AppString.noTakeMeBack.tr,
            onTap: () {
              Navigation.pop();
            },
          ),
          16.verticalSpace,
          CustomButton(
            text: AppString.yesDeleteEverything.tr,
            buttonColor: AppColors.whiteColor,
            borderColor: AppColors.titleTextColor,
            onTap: () async {
              Navigation.pop();
              final res = await profileController.deleteAccount();
              if (res.isNotEmpty) {
                await SettingsService.clearSessionAndResetLanguage();
                Get.delete<HomeController>(force: true);
                Navigation.replaceAll(Routes.loginScreen);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget commonWidget({
    required String image,
    required String title,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.translucent,
      child: Container(
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8.r),
          border: Border.all(color: AppColors.textFieldBorderColor),
          color: AppColors.whiteColor,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: EdgeInsets.all(6.h),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8.r),
                color: AppColors.whiteGrey,
              ),
              alignment: Alignment.center,
              child: CustomImage(
                image: image,
                ht: 24.h,
                wt: 24.h,
                fit: BoxFit.cover,
                color: AppColors.blackColor,
              ),
            ),
            10.horizontalSpace,
            CommonText(string: title, fontSize: 16.sp),
          ],
        ),
      ),
    );
  }
}
