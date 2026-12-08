import 'dart:io';

import 'package:dotted_border/dotted_border.dart';
import 'package:e_taxi/features/profile/controller/profile_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';

class ReferEarnScreen extends StatefulWidget {
  const ReferEarnScreen({super.key});

  @override
  State<ReferEarnScreen> createState() => _ReferEarnScreenState();
}

class _ReferEarnScreenState extends State<ReferEarnScreen> {
  final profileControler = Get.find<ProfileController>();
  bool _isSharing = false;

  @override
  void initState() {
    super.initState();
    profileControler.getReferralStats();
  }

  Future<void> _shareReferralCode() async {
    if (_isSharing) return;

    setState(() => _isSharing = true);
    try {
      final link = Platform.isAndroid
          ? AppConstant().androidLink
          : AppConstant().iosLink;
      await Utils.shareText(
        context,
        AppString.shareReferralMessage.trParams({
          'appName': AppConstant().appName,
          'code': profileControler.userModel.value?.referralCode ?? "",
          'link': link,
        }),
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
      appBar: CustomAppBar(title: AppString.referEarn.tr, centerTitle: false),
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              40.verticalSpace,
              Center(
                child: CustomImage(image: ImagesAsset.referEarn, ht: 280.h),
              ),
              23.verticalSpace,
              Obx(() {
                final stats = profileControler.referralStats.value;
                final reward = stats?.userReferrerReward;
                final percent = stats?.userFriendDiscountPercent;
                final referredReward = stats?.userReferredReward;

                bool hasValue(dynamic value) {
                  if (value == null) return false;
                  final text = value.toString().trim();
                  if (text.isEmpty) return false;
                  final number = num.tryParse(text);
                  if (number != null && number == 0) return false;
                  return true;
                }

                final hasPercent = hasValue(percent);
                final hasReferredReward = hasValue(referredReward);

                String? friendBenefitText;
                if (hasPercent && hasReferredReward) {
                  friendBenefitText = AppString.referFriendDiscountAndReward
                      .trParams({
                        'amount': Utils.formatCurrency('$referredReward'),
                        'percent': '$percent',
                      });
                } else if (hasPercent) {
                  friendBenefitText = AppString.referFriendDiscount.trParams({
                    'percent': '$percent',
                  });
                } else if (hasReferredReward) {
                  friendBenefitText = AppString.referFriendReward.trParams({
                    'amount': Utils.formatCurrency('$referredReward'),
                  });
                }

                return Column(
                  children: [
                    if (hasValue(reward)) ...[
                      CommonText(
                        string: AppString.referYourFriendsEarn.trParams({
                          'amount': Utils.formatCurrency('$reward'),
                        }),
                        fontWeight: FontWeight.w500,
                        fontSize: 16.sp,
                      ),
                    ],
                    if (friendBenefitText != null) ...[
                      8.verticalSpace,
                      CommonText(
                        string: friendBenefitText,
                        softWrap: true,
                        textAlign: TextAlign.center,
                        color: AppColors.textCaptionColor,
                      ),
                    ],
                  ],
                );
              }),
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
                            "${profileControler.userModel.value?.referralCode}",
                      ),
                      GestureDetector(
                        onTap: () {
                          Clipboard.setData(
                            ClipboardData(
                              text:
                                  "${profileControler.userModel.value?.referralCode}",
                            ),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(AppString.copyClipBoard.tr)),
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
                isDisabled: _isSharing,
                onTap: _shareReferralCode,
                text: AppString.shareCode.tr,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
