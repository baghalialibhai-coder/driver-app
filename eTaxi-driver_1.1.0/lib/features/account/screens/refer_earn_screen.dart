import 'dart:io';

import 'package:dotted_border/dotted_border.dart';
import 'package:e_taxi/features/account/controller/account_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';

class ReferEarnScreen extends StatefulWidget {
  const ReferEarnScreen({super.key});

  @override
  State<ReferEarnScreen> createState() => _ReferEarnScreenState();
}

class _ReferEarnScreenState extends State<ReferEarnScreen> {
  final accountController = Get.find<AccountController>();
  bool _isSharing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      accountController.getReferralStats();
    });
  }

  Future<void> _shareReferralCode() async {
    if (_isSharing) return;
    _isSharing = true;
    try {
      final box = context.findRenderObject() as RenderBox?;
      final link = Platform.isAndroid
          ? Constants().androidLink
          : Constants().iosLink;
      await SharePlus.instance.share(
        ShareParams(
          text:
              "${Constants().appName}, Referral Code : ${accountController.userModel.value?.referralCode ?? ""}\n\n$link",
          sharePositionOrigin: box!.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } finally {
      _isSharing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteGrey,
      appBar: CustomAppBar(title: AppString.referEarn.tr, centerTitle: false),
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          child: Obx(() {
            final stats = accountController.referralStats.value?.data;
            final referrerReward =
                num.tryParse(stats?.driverReferrerReward?.trim() ?? "") ?? 0;
            final referredReward =
                num.tryParse(stats?.driverReferredReward?.trim() ?? "") ?? 0;
            final discountPercent =
                stats?.driverFriendDiscountPercent?.trim() ?? "";
            final discountValue = num.tryParse(discountPercent) ?? 0;

            final showReferrerReward = referrerReward > 0;
            final showDiscount = discountValue > 0;
            final showReferredReward = !showDiscount && referredReward > 0;

            final rewardAmount = Utils.formatCurrency(
              stats?.driverReferrerReward,
            );
            final referredAmount = Utils.formatCurrency(
              stats?.driverReferredReward,
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                40.verticalSpace,
                Center(
                  child: CustomImage(image: ImagesAsset.referEarn, ht: 280.h),
                ),
                23.verticalSpace,
                if (showReferrerReward)
                  CommonText(
                    string: AppString.referFriendsEarn.tr.replaceAll(
                      '@amount',
                      rewardAmount,
                    ),
                    softWrap: true,
                    textAlign: TextAlign.center,
                    fontWeight: FontWeight.w500,
                    fontSize: 16.sp,
                  ),
                if (showDiscount) ...[
                  8.verticalSpace,
                  CommonText(
                    string: AppString.referFriendDiscount.tr.replaceAll(
                      '@percent',
                      discountPercent,
                    ),
                    softWrap: true,
                    textAlign: TextAlign.center,
                    color: AppColors.textCaptionColor,
                  ),
                ] else if (showReferredReward) ...[
                  8.verticalSpace,
                  CommonText(
                    string: AppString.referFriendReward.tr.replaceAll(
                      '@amount',
                      referredAmount,
                    ),
                    softWrap: true,
                    textAlign: TextAlign.center,
                    color: AppColors.textCaptionColor,
                  ),
                ],
                33.verticalSpace,
                Align(
                  alignment: Alignment.centerLeft,
                  child: CommonText(
                    string: AppString.yourReferCode.tr,
                    fontSize: 16.sp,
                  ),
                ),
                12.verticalSpace,
                DottedBorder(
                  options: RectDottedBorderOptions(
                    dashPattern: [5, 5],
                    strokeWidth: 1,
                    color: AppColors.textFieldBorderColor,
                  ),
                  child: Container(
                    color: AppColors.whiteColor,
                    padding: EdgeInsets.all(12.w),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        CommonText(
                          string:
                              "${accountController.userModel.value?.referralCode}",
                        ),
                        GestureDetector(
                          onTap: () {
                            Clipboard.setData(
                              ClipboardData(
                                text:
                                    "${accountController.userModel.value?.referralCode}",
                              ),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(AppString.copyClipboard.tr),
                              ),
                            );
                          },
                          child: Container(
                            height: 28.h,
                            width: 28.h,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12.r),
                              color: AppColors.whiteGrey,
                            ),
                            alignment: Alignment.center,
                            child: CustomImage(
                              image: IconAsset.copy,
                              ht: 20.h,
                              wt: 20.h,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                16.verticalSpace,
                CustomButton(
                  onTap: _shareReferralCode,
                  text: AppString.shareCode.tr,
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}
