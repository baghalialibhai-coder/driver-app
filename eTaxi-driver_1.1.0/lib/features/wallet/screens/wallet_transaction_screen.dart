import 'package:e_taxi/features/wallet/controller/wallet_controller.dart';
import 'package:e_taxi/features/wallet/widgets/tansaction_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/common_widget.dart';
import 'package:e_taxi/commons/widgets/filter_widgets.dart';
import 'package:e_taxi/commons/widgets/no_data_widget.dart';

class WalletTransactionScreen extends StatefulWidget {
  const WalletTransactionScreen({super.key});

  @override
  State<WalletTransactionScreen> createState() =>
      _WalletTransactionScreenState();
}

class _WalletTransactionScreenState extends State<WalletTransactionScreen> {
  final walletController = Get.find<WalletController>();

  static const List<String> _filterList = [
    AppString.date,
    AppString.transactionType,
    AppString.amount,
    AppString.status,
  ];

  @override
  void initState() {
    super.initState();
    walletController.getWalletTransactionList();
  }

  @override
  void dispose() {
    walletController.clearWalletTransaction();
    super.dispose();
  }

  Future<void> _reload() async {
    walletController.clearWalletTransaction();
    await walletController.getWalletTransactionList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        title: AppString.walletTransaction.tr,
        centerTitle: false,
      ),
      body: SafeArea(
        bottom: Utils().checkPlatForm,
        child: Obx(() {
          final isLoading = walletController.walletTransactionLoading.value;
          final days =
              walletController
                  .walletTransactionModel
                  .value
                  ?.data
                  ?.transactions ??
              [];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Skeletonizer(
                enabled: isLoading,
                child: FilterChipBar(
                  labels: _filterList,
                  onTap: isLoading ? null : _filterTap,
                  padding: EdgeInsets.only(left: 16.w),
                ).paddingSymmetric(vertical: 16.w),
              ),
              Expanded(
                child: isLoading
                    ? Container(
                        padding: EdgeInsets.all(16.w),
                        margin: EdgeInsets.all(16.w),
                        decoration: BoxDecoration(
                          color: AppColors.whiteColor,
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: ListView.separated(
                          itemBuilder: (context, index) => Skeletonizer(
                            child: Container(
                              height: 70.h,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: AppColors.whiteGrey,
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                          ),
                          separatorBuilder: (context, index) =>
                              16.verticalSpace,
                          itemCount: 3,
                        ),
                      )
                    : days.isEmpty
                    ? NoDataWidgetss(onTap: _reload)
                    : RefreshIndicator(
                        onRefresh: _reload,
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          separatorBuilder: (context, index) =>
                              16.verticalSpace,
                          padding: EdgeInsets.symmetric(horizontal: 16.w),
                          itemCount: days.length,
                          itemBuilder: (context, index) {
                            final day = days[index];
                            final transactions = day.transactions ?? [];
                            return DailyTransactionGroup(
                              date: day.date ?? "",
                              total: Utils.formatCurrency(
                                day.displayDailyTotal,
                              ),
                              itemCount: transactions.length,
                              itemBuilder: (context, subIndex) {
                                final transaction = transactions[subIndex];
                                return TransactionTile(
                                  title: transaction.description ?? "",
                                  time: transaction.time ?? "",
                                  amount: transaction.amount,
                                  isPositive: transaction.isPositive == 1,
                                  onTap: () => Navigation.pushNamed(
                                    Routes.walletDetailsScreen,
                                    arg: transaction.id,
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
              ),
              16.verticalSpace,
            ],
          );
        }),
      ),
    );
  }

  void _applyFilter() {
    Get.back();
    walletController.walletTransactionFiterOn.value = true;
    walletController.getWalletTransactionList();
  }

  void _filterTap(int index) {
    switch (index) {
      case 0:
        CustomWidget.commonBottomSheetWidget(
          title: AppString.date.tr,
          onTap: _applyFilter,
          child: [
            FilterOptionList(
              selected: walletController.walletDateF,
              labels: const [
                AppString.thisMonth,
                AppString.last30,
                AppString.last90,
                AppString.chooseDate,
              ],
            ),
            Obx(
              () => walletController.walletDateF.value == 3
                  ? DateRangeFilterFields(
                      start: walletController.walletStartDateF,
                      end: walletController.walletEndDateF,
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        );
      case 1:
        CustomWidget.commonBottomSheetWidget(
          title: AppString.paymentSource.tr,
          onTap: _applyFilter,
          child: [
            FilterOptionList(
              selected: walletController.walletTypeF,
              labels: const [
                AppString.credit,
                AppString.debit,
                AppString.referralBonus,
                AppString.AdminCommission,
                AppString.promoCredit,
                AppString.adjustment,
              ],
            ),
          ],
        );
      case 2:
        CustomWidget.commonBottomSheetWidget(
          title: AppString.amount.tr,
          onTap: () {
            if (AmountRangeFilter.validate(
              selected: walletController.walletAmountF.value,
              min: walletController.walletMinAmount,
              max: walletController.walletMaxAmount,
            )) {
              _applyFilter();
            }
          },
          child: [
            AmountRangeFilter(
              selected: walletController.walletAmountF,
              min: walletController.walletMinAmount,
              max: walletController.walletMaxAmount,
              onMinChanged: (v) => walletController.walletMinAmount = v,
              onMaxChanged: (v) => walletController.walletMaxAmount = v,
            ),
          ],
        );
      case 3:
        CustomWidget.commonBottomSheetWidget(
          title: AppString.paymentSource.tr,
          onTap: _applyFilter,
          child: [
            FilterOptionList(
              selected: walletController.walletStatusF,
              labels: const [
                AppString.completed,
                AppString.pending,
                AppString.failed,
              ],
            ),
          ],
        );
    }
  }
}
