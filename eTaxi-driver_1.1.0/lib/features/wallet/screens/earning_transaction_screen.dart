import 'package:e_taxi/features/wallet/controller/wallet_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/common_widget.dart';
import 'package:e_taxi/commons/widgets/filter_widgets.dart';
import 'package:e_taxi/commons/widgets/no_data_widget.dart';
import 'package:e_taxi/features/wallet/models/driver_transaction_model.dart';
import 'package:e_taxi/features/wallet/widgets/tansaction_widget.dart';

class EarningTransactionScreen extends StatefulWidget {
  const EarningTransactionScreen({super.key});

  @override
  State<EarningTransactionScreen> createState() =>
      _EarningTransactionScreenState();
}

class _EarningTransactionScreenState extends State<EarningTransactionScreen> {
  final walletController = Get.find<WalletController>();

  static const List<String> _filterList = [
    AppString.paymentSource,
    AppString.earningType,
    AppString.amount,
  ];

  @override
  void initState() {
    super.initState();
    walletController.getEarningTransactionList();
  }

  @override
  void dispose() {
    walletController.clearEarningFilter();
    super.dispose();
  }

  void _openDetails(Transaction? transaction) {
    final bookingCode = transaction?.bookingCode ?? "";
    final transactionId = "${transaction?.transactionId ?? ""}";
    if (bookingCode.isEmpty && transactionId.isEmpty) return;
    Navigation.pushNamed(
      Routes.earningDetailsScreen,
      arg: EarningDetailsDataModel(
        bookingCode: bookingCode,
        transactionId: transactionId,
        type: bookingCode.isNotEmpty
            ? 1
            : (transaction?.isApprove ?? 0) == 0
            ? 2
            : 3,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(title: AppString.earning.tr, centerTitle: false),
      body: SafeArea(
        bottom: Utils().checkPlatForm,
        child: Obx(
          () => Column(
            children: [
              Skeletonizer(
                enabled: walletController.earingTransactionLoading.value,
                child: FilterChipBar(
                  labels: _filterList,
                  onTap: _filterTap,
                  padding: EdgeInsets.only(left: 16.w),
                ).paddingSymmetric(vertical: 16.w),
              ),
              Expanded(
                child: walletController.earingTransactionLoading.value
                    ? ListView.separated(
                        itemBuilder: (context, index) => Container(
                          height: 100,
                          width: double.infinity,
                          color: AppColors.whiteColor,
                        ),
                        separatorBuilder: (context, index) => 16.verticalSpace,
                        itemCount: 4,
                      )
                    : RefreshIndicator(
                        onRefresh: () =>
                            walletController.getEarningTransactionList(),
                        child: walletController.earningTransactionList.isEmpty
                            ? NoDataWidget(
                                icon: ImagesAsset.noData,
                                title: AppString.noDataAvailable.tr,
                                subTitle: AppString.weNotFindAnything.tr,
                                onTap: walletController
                                    .getEarningTransactionList,
                              )
                            : ListView.separated(
                                physics: const AlwaysScrollableScrollPhysics(),
                                separatorBuilder: (context, index) =>
                                    16.verticalSpace,
                                padding: EdgeInsets.symmetric(horizontal: 16.w),
                                itemCount: walletController
                                    .earningTransactionList
                                    .length,
                                itemBuilder: (context, index) {
                                  final data = walletController
                                      .earningTransactionList[index];
                                  final transactions = data.transactions ?? [];
                                  return DailyTransactionGroup(
                                    date: data.date ?? "",
                                    total: Utils.formatCurrency(
                                      data.dailyTotalEarnings?.toStringAsFixed(
                                        2,
                                      ),
                                    ),
                                    itemCount: transactions.length,
                                    itemBuilder: (context, subIndex) {
                                      final transaction =
                                          transactions[subIndex];
                                      return TransactionTile(
                                        title:
                                            "${transaction.type ?? ""} ${transaction.description ?? ""}",
                                        time: transaction.time ?? "",
                                        amount: transaction.amount,
                                        isPositive:
                                            transaction.isPositive ?? false,
                                        onTap: () => _openDetails(transaction),
                                      );
                                    },
                                  );
                                },
                              ),
                      ),
              ),
              16.verticalSpace,
            ],
          ),
        ),
      ),
    );
  }

  void _applyFilter() {
    Get.back();
    walletController.earningFilterOn.value = true;
    walletController.getEarningTransactionList();
  }

  void _filterTap(int index) {
    switch (index) {
      case 0:
        CustomWidget.commonBottomSheetWidget(
          title: AppString.paymentSource.tr,
          onTap: _applyFilter,
          child: [
            FilterOptionList(
              toggleable: false,
              selected: walletController.earningPaymentF,
              labels: const [
                AppString.walletEarning,
                AppString.cashEarning,
                AppString.incentiveReward,
                AppString.deduction,
              ],
            ),
          ],
        );
      case 1:
        CustomWidget.commonBottomSheetWidget(
          title: AppString.paymentSource.tr,
          onTap: _applyFilter,
          child: [
            FilterOptionList(
              toggleable: false,
              selected: walletController.earningTypeF,
              labels: const [
                AppString.ride,
                AppString.riderTrip,
                AppString.rafralBonus,
                AppString.pickHourBonus,
                AppString.cancelationPanlty,
                AppString.serviceFee,
              ],
            ),
          ],
        );
      case 2:
        CustomWidget.commonBottomSheetWidget(
          title: AppString.amount.tr,
          onTap: () {
            if (AmountRangeFilter.validate(
              selected: walletController.earningAmountF.value,
              min: walletController.earningMinAmount,
              max: walletController.earningMaxAmount,
            )) {
              _applyFilter();
            }
          },
          child: [
            AmountRangeFilter(
              toggleable: false,
              selected: walletController.earningAmountF,
              min: walletController.earningMinAmount,
              max: walletController.earningMaxAmount,
              onMinChanged: (v) => walletController.earningMinAmount = v,
              onMaxChanged: (v) => walletController.earningMaxAmount = v,
            ),
          ],
        );
    }
  }
}

class EarningDetailsDataModel {
  String? bookingCode;
  String? transactionId;
  int? type;

  EarningDetailsDataModel({this.bookingCode, this.transactionId, this.type});
}
