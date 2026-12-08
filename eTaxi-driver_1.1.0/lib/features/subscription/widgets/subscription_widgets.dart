import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:e_taxi/features/subscription/models/subscription_model.dart';

/// Formats a subscription date (`Y-m-d H:i:s`, server local time) for
/// display without converting it: the server's timezone isn't known to the
/// app, so the wall-clock time is shown as sent.
String formatSubscriptionDate(String raw) {
  final date = DateTime.tryParse(raw);
  if (date == null) return raw;
  return DateFormat('dd MMM yy, hh:mm a').format(date);
}

String formatCommission(num rate) => AppString.commissionRate.tr.replaceAll(
  '@rate',
  rate % 1 == 0 ? rate.toInt().toString() : rate.toString(),
);

class SubscriptionStatusChip extends StatelessWidget {
  const SubscriptionStatusChip({required this.subscription, super.key});

  final Subscription subscription;

  @override
  Widget build(BuildContext context) {
    final (Color text, Color background) =
        switch (subscription.subscriptionStatus) {
          SubscriptionStatus.active => (
            AppColors.successColor,
            AppColors.successContainer,
          ),
          SubscriptionStatus.upcoming => (
            AppColors.mainPrimaryColor,
            AppColors.primaryContainer,
          ),
          SubscriptionStatus.cancelled => (
            AppColors.errorColor,
            AppColors.errorBgColor,
          ),
          SubscriptionStatus.expired || null => (
            AppColors.textCaptionColor,
            AppColors.whiteGrey,
          ),
        };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: CommonText(
        string: subscription.statusLabel.isNotEmpty
            ? subscription.statusLabel
            : subscription.status.capitalizeFirst ?? "",
        color: text,
        fontSize: 12.sp,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}

/// The driver's current (active or upcoming) plan on the Subscription screen.
class CurrentPlanCard extends StatelessWidget {
  const CurrentPlanCard({required this.subscription, super.key});

  final Subscription subscription;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: AppColors.whiteColor,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: AppColors.mainPrimaryColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8.h,
        children: [
          Row(
            spacing: 8.w,
            children: [
              Expanded(
                child: CommonText(
                  string: AppString.currentPlan.tr,
                  color: AppColors.textCaptionColor,
                ),
              ),
              SubscriptionStatusChip(subscription: subscription),
            ],
          ),
          CommonText(
            string: subscription.planName,
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
          ),
          CommonText(
            string: formatCommission(subscription.commissionRate),
            color: AppColors.successColor,
            fontWeight: FontWeight.w500,
          ),
          CommonText(
            string:
                "${AppString.validUntil.tr.trim()}: "
                "${formatSubscriptionDate(subscription.endsAt)}",
          ),
          CommonText(
            string: AppString.daysLeft.tr.replaceAll(
              '@days',
              subscription.remainingDays.toString(),
            ),
            fontWeight: FontWeight.w500,
          ),
          CommonText(
            string: AppString.buyAfterPlanEnds.tr,
            softWrap: true,
            color: AppColors.textCaptionColor,
            fontSize: 12.sp,
          ),
        ],
      ),
    );
  }
}

class PlanCard extends StatelessWidget {
  const PlanCard({
    required this.plan,
    required this.isSelected,
    required this.onTap,
    super.key,
  });

  final SubscriptionPlan plan;
  final bool isSelected;

  /// Null when plans can't be bought right now (a plan is already active).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.translucent,
      child: Opacity(
        opacity: onTap == null ? 0.6 : 1,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: AppColors.whiteColor,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
              color: isSelected
                  ? AppColors.mainPrimaryColor
                  : AppColors.textFieldBorderColor,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12.w,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4.h,
                  children: [
                    CommonText(
                      string: plan.name,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                    ),
                    if (plan.description.isNotEmpty)
                      CommonText(
                        string: plan.description,
                        softWrap: true,
                        color: AppColors.textCaptionColor,
                      ),
                    CommonText(
                      string: formatCommission(plan.commissionRate),
                      color: AppColors.successColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 4.h,
                children: [
                  CommonText(
                    string: Utils.formatCurrency(
                      plan.price.toString(),
                      symbol: plan.currencySymbol,
                    ),
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w600,
                  ),
                  CommonText(
                    string: AppString.daysCount.tr.replaceAll(
                      '@days',
                      plan.durationDays.toString(),
                    ),
                    color: AppColors.textCaptionColor,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SubscriptionHistoryTile extends StatelessWidget {
  const SubscriptionHistoryTile({required this.subscription, super.key});

  final Subscription subscription;

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    AppSnackBar.showErrorSnackBar(
      message: AppString.copyClipboard.tr,
      isError: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final transactionId = subscription.transaction?.transactionId ?? "";
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: AppColors.whiteColor,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: AppColors.textFieldBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6.h,
        children: [
          Row(
            spacing: 8.w,
            children: [
              Expanded(
                child: CommonText(
                  string: subscription.planName,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SubscriptionStatusChip(subscription: subscription),
            ],
          ),
          CommonText(
            string:
                "${formatSubscriptionDate(subscription.startsAt)} - "
                "${formatSubscriptionDate(subscription.endsAt)}",
            softWrap: true,
            color: AppColors.textCaptionColor,
          ),
          if (transactionId.isNotEmpty)
            GestureDetector(
              onTap: () => _copy(transactionId),
              behavior: HitTestBehavior.translucent,
              child: Row(
                spacing: 6.w,
                children: [
                  Flexible(
                    child: CommonText(
                      string: AppString.transactionIdLabel.tr.replaceAll(
                        '@id',
                        transactionId,
                      ),
                      softWrap: true,
                      color: AppColors.textCaptionColor,
                    ),
                  ),
                  CustomImage(
                    image: IconAsset.copy,
                    ht: 16.h,
                    wt: 16.h,
                    color: AppColors.textCaptionColor,
                  ),
                ],
              ),
            ),
          Row(
            spacing: 8.w,
            children: [
              Expanded(
                child: CommonText(
                  string: subscription.paymentMethod.capitalizeFirst ?? "",
                  color: AppColors.textCaptionColor,
                ),
              ),
              CommonText(
                string: Utils.formatCurrency(
                  subscription.price.toString(),
                  symbol: subscription.currencySymbol,
                ),
                fontWeight: FontWeight.w600,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
