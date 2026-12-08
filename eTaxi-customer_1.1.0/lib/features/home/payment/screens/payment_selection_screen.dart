import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/wallet/controller/wallet_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';
import 'package:e_taxi/commons/widgets/radio_dot.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/features/profile/controller/profile_controller.dart';

class PaymentSelectScreen extends StatefulWidget {
  const PaymentSelectScreen({super.key});

  @override
  State<PaymentSelectScreen> createState() => _PaymentSelectScreenState();
}

class _PaymentSelectScreenState extends State<PaymentSelectScreen> {
  var arg = {};
  bool _isProcessingPayment = false;

  @override
  void initState() {
    super.initState();
    if (Get.arguments != null) {
      arg = Get.arguments;

      if (arg['method'] != null) {
        final method = arg['method'].toString().toLowerCase();
        if (method == 'wallet') {
          selectWallet.value = true;
          selectedIndex.value = -1;
        } else {
          final index = checkName.indexWhere((element) => element == method);
          if (index != -1 && index < 3) {
            selectedIndex.value = index;
          }
        }
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (homeController.isCurrentBookingPaymentSettled()) {
        homeController.navigateAfterPaymentSuccess();
      }
    });
  }

  RxInt selectedIndex = (-1).obs;

  List imageList = [IconAsset.wallet, IconAsset.razorPay, IconAsset.stripe];

  List paymentName = [AppString.cash, AppString.razorpay, AppString.stripe];

  List checkName = ["cash", "razorpay", "stripe", "wallet"];
  final homeController = Get.find<HomeController>();
  final profileController = Get.find<ProfileController>();
  final walletController = Get.find<WalletController>();

  RxBool selectWallet = false.obs;

  TextEditingController tipController = TextEditingController();

  RxInt selectedTip = (-1).obs;

  /// Wallet balance; 0 while it's unknown.
  double get _walletBalance =>
      double.tryParse(
        "${walletController.walletModel.value?.data?.walletInfo?.availableBalance ?? ''}",
      ) ??
      0;

  /// [_chargeAmount] as a number.
  double get _chargeValue =>
      double.tryParse(_chargeAmount.replaceAll(',', '')) ?? 0;

  bool get _walletCoversCharge => _chargeValue <= _walletBalance;

  String get _chargeAmount {
    final resolved = resolveTotalAmount();
    final parsed = double.tryParse(resolved.replaceAll(',', '')) ?? 0;
    if (parsed > 0) return resolved;
    return '${arg['finalAmount'] ?? riderBookingModel.value?.data?.fare?.totalAmount ?? '0'}';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop == false) {
          Navigation.popUntilRoute(Routes.dashboardScreen);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.whiteGrey,
        appBar: CustomAppBar(
          centerTitle: false,
          title: AppString.payment.tr,
          onBackTap: () {
            Navigation.popUntilRoute(Routes.dashboardScreen);
          },
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CommonText(
                      string: AppString.totalAmount.tr,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                    ),

                    CommonText(
                      string: Utils.formatCurrency(_chargeAmount),
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                    ),
                  ],
                ),
                20.verticalSpace,
                GestureDetector(
                  onTap: () {
                    selectWallet.value = true;
                    if (selectedIndex.value == 0) {
                      selectedIndex.value = -1;
                    }

                    if (_walletCoversCharge) {
                      selectedIndex.value = -1;
                    }
                  },
                  child: Obx(
                    () => Container(
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: selectWallet.value == true
                              ? AppColors.mainPrimaryColor
                              : AppColors.textFieldBorderColor,
                        ),
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CommonText(
                                  string: AppString.wallet.tr,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 16.sp,
                                ),
                                CommonText(
                                  string:
                                      "${AppString.availableBalance.tr}: ${Utils.formatCurrency(walletController.walletModel.value?.data?.walletInfo?.availableBalance.toString())}",
                                  color: _walletCoversCharge
                                      ? AppColors.successColor
                                      : AppColors.errorColor,
                                ),
                              ],
                            ),
                          ),
                          RadioDot(selected: selectWallet.value),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 16.h),

                  child: CommonText(
                    string: AppString.paymentOnline.tr,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                ListView.separated(
                  shrinkWrap: true,
                  physics: NeverScrollableScrollPhysics(),
                  separatorBuilder: (context, index) => 8.verticalSpace,
                  itemCount: _payment.length,
                  itemBuilder: (context, index) {
                    return (profileController.userModel.value?.availablePayment
                                ?.contains(checkName[index]) ??
                            false)
                        ? GestureDetector(
                            onTap: () {
                              selectedIndex.value = index;
                              if (index == 0) {
                                selectWallet.value = false;
                              }

                              if (selectWallet.value && _walletCoversCharge) {
                                selectWallet.value = false;
                              }
                            },
                            child: Obx(
                              () => Container(
                                padding: EdgeInsets.all(12.w),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8.r),
                                  color: AppColors.whiteColor,
                                  border: Border.all(
                                    color: selectedIndex.value == index
                                        ? AppColors.mainPrimaryColor
                                        : AppColors.transparent,
                                  ),
                                ),

                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 24.h,
                                      child: CustomImage(
                                        image: imageList[index],
                                        ht: 24.h,
                                        wt: 24.h,
                                        fit: BoxFit.fill,
                                      ),
                                    ),
                                    40.horizontalSpace,
                                    CommonText(
                                      string: (paymentName[index] as String).tr,
                                      fontSize: 16.sp,
                                    ),
                                    Spacer(),
                                    RadioDot(
                                      selected: selectedIndex.value == index,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : SizedBox.shrink();
                  },
                ),
                16.verticalSpace,

                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CommonText(
                      string: AppString.tipYourDriver.tr,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                    ),
                    12.verticalSpace,
                    Wrap(
                      direction: Axis.horizontal,
                      spacing: 10.w,
                      runSpacing: 10.w,

                      children: [
                        ...List.generate(tipAmountName.length, (index) {
                          return Obx(
                            () => GestureDetector(
                              onTap: () {
                                selectedTip.value = index;
                                if (index != tipAmountName.length - 1) {
                                  tipController.text = tipAmount[index];
                                }
                              },
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 12.w,
                                  vertical: 8.h,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12.r),
                                  border: Border.all(
                                    color: selectedTip.value == index
                                        ? AppColors.mainPrimaryColor
                                        : AppColors.textFieldBorderColor,
                                  ),
                                ),
                                child: CommonText(
                                  string: index == tipAmountName.length - 1
                                      ? AppString.custom.tr
                                      : tipAmountName[index].toString(),
                                  color: selectedTip.value == index
                                      ? AppColors.mainPrimaryColor
                                      : AppColors.textPrimaryColor,
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                    Obx(
                      () => Column(
                        children: [
                          if (selectedTip.value == tipAmountName.length - 1)
                            CustomTextField(
                              controller: tipController,
                              hintText: AppString.tipAmount.tr,
                              textinputformate: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              keyboardType: TextInputType.number,
                            ).paddingOnly(top: 8.h),

                          if (selectedTip.value != -1)
                            GestureDetector(
                              onTap: () {
                                selectedTip.value = -1;
                                tipController.clear();
                              },
                              child: Align(
                                alignment: AlignmentGeometry.centerRight,
                                child: CommonText(
                                  string: AppString.clearTip.tr,
                                  fontSize: 18.sp,
                                  color: AppColors.redColor,
                                ),
                              ).paddingOnly(top: 6.h),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          bottom: Utils().checkPlatForm,
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: CustomButton(
              text: AppString.continueString.tr,
              onTap: () async {
                if (_isProcessingPayment) return;

                if (homeController.isCurrentBookingPaymentSettled()) {
                  homeController.navigateAfterPaymentSuccess();
                } else if (selectedIndex.value == -1) {
                  if (selectWallet.value == false) {
                    AppSnackBar.showErrorSnackBar(
                      message: AppString.selectPaymentMethod.tr,
                      isError: true,
                    );
                    return;
                  }

                  if (selectedTip.value != -1 &&
                      tipController.text.trim().isEmpty) {
                    AppSnackBar.showErrorSnackBar(
                      message: AppString.pleaseAddTipAmount.tr,
                      isError: true,
                    );

                    return;
                  }

                  final tripAmount =
                      _chargeValue +
                      (double.tryParse(tipController.text.trim()) ?? 0);

                  if (tripAmount > _walletBalance) {
                    AppSnackBar.showErrorSnackBar(
                      message: AppString.notEnoughBalance.tr,
                      isError: true,
                    );
                    return;
                  }

                  _isProcessingPayment = true;
                  try {
                    await homeController.paymentInt(
                      bookingId:
                          riderBookingModel.value?.data?.booking?.id ?? "",
                      amount: _chargeValue,
                      method: "wallet",
                      isSplit: false,
                      tip: tipController.text.trim(),
                    );
                  } finally {
                    if (mounted) {
                      _isProcessingPayment = false;
                    }
                  }
                } else {
                  if (selectedTip.value != -1 &&
                      tipController.text.trim().isEmpty) {
                    AppSnackBar.showErrorSnackBar(
                      message: AppString.pleaseAddTipAmount.tr,
                      isError: true,
                    );

                    return;
                  }

                  _isProcessingPayment = true;
                  try {
                    await homeController.paymentInt(
                      bookingId:
                          riderBookingModel.value?.data?.booking?.id ?? "",
                      amount: _chargeValue,
                      method: _payment[selectedIndex.value],
                      isSplit: selectWallet.value,
                      tip: tipController.text.trim(),
                    );
                  } finally {
                    if (mounted) {
                      _isProcessingPayment = false;
                    }
                  }
                }
              },
            ),
          ),
        ),
      ),
    );
  }

  List tipAmountName = [
    Utils.formatCurrency("10"),
    Utils.formatCurrency("20"),
    Utils.formatCurrency("30"),
    AppString.custom,
  ];

  List tipAmount = ["10", "20", "30"];

  List _payment = ["cash", "razorpay", "stripe"];
}
