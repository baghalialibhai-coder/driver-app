import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:e_taxi/core/theme/app_colors.dart';

/// One wallet/earning transaction row: description + time on the left and
/// the signed-colour amount on the right.
class TransactionTile extends StatelessWidget {
  const TransactionTile({
    required this.title,
    required this.time,
    required this.amount,
    required this.isPositive,
    this.onTap,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    super.key,
  });

  final String title;
  final String time;
  final dynamic amount;
  final bool isPositive;
  final VoidCallback? onTap;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.translucent,
      child: Row(
        crossAxisAlignment: crossAxisAlignment,
        spacing: 6.w,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4.h,
              children: [
                CommonText(
                  string: title,
                  fontWeight: FontWeight.w600,
                  softWrap: true,
                ),
                CommonText(
                  string: time,
                  fontSize: 12.sp,
                  color: AppColors.textCaptionColor,
                ),
              ],
            ),
          ),
          CommonText(
            string: Utils.formatCurrency("${amount ?? ""}"),
            color: isPositive ? AppColors.successColor : AppColors.errorColor,
            fontSize: 16.sp,
            fontWeight: FontWeight.w500,
          ),
        ],
      ),
    );
  }
}

/// Card grouping one day's transactions under a "date — daily total" header.
class DailyTransactionGroup extends StatelessWidget {
  const DailyTransactionGroup({
    required this.date,
    required this.total,
    required this.itemCount,
    required this.itemBuilder,
    super.key,
  });

  final String date;

  /// Already formatted for display.
  final String total;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: AppColors.textFieldBorderColor),
        color: AppColors.whiteColor,
      ),
      child: Column(
        spacing: 12.h,
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12.r),
              color: AppColors.whiteGrey,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CommonText(string: date, fontWeight: FontWeight.w600),
                CommonText(string: total, fontWeight: FontWeight.w600),
              ],
            ),
          ),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            separatorBuilder: (_, _) => 16.verticalSpace,
            itemCount: itemCount,
            itemBuilder: itemBuilder,
          ),
        ],
      ),
    );
  }
}
