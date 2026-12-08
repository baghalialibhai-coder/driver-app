import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/dialog.dart';

class CashCollectScreen extends StatefulWidget {
  const CashCollectScreen({super.key});

  @override
  State<CashCollectScreen> createState() => _CashCollectScreenState();
}

class _CashCollectScreenState extends State<CashCollectScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    _tabController = TabController(length: 2, vsync: this)
      ..addListener(() {
        if (_tabController.index == 0) {
          firstIndex.value = 0;
        } else {
          firstIndex.value = 1;
        }
      });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bookingId = homeController.activeBookingId();
      if (bookingId.isNotEmpty &&
          AppPreference.isRideBookingSettled(bookingId)) {
        final pending =
            AppPreference.getString(AppPreference.pendingReviewData);
        if (pending.isNotEmpty) {
          Navigation.popAndPushNamed(Routes.reviewScreen);
        }
        return;
      }
      if (Constants.transactionId.value.trim().isEmpty) {
        homeController.recoverCustomerPaymentFromProfile();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  RxInt firstIndex = 0.obs;
  final homeController = Get.find<HomeController>();

  RxBool isPop = false.obs;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        appBarSize: 120.h,
        centerTitle: false,
        automaticallyImplyLeading: false,
        title: "    ${AppString.collectPayment.tr}",
        bottom: PreferredSize(
          preferredSize: Size(double.infinity, 56.h),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            decoration: BoxDecoration(
              color: AppColors.whiteColor,
              border: Border(
                top: BorderSide(color: AppColors.textFieldBorderColor),
              ),
            ),
            child: TabBar(
              controller: _tabController,
              indicatorSize: TabBarIndicatorSize.tab,
              indicatorColor: AppColors.mainPrimaryColor,
              labelColor: AppColors.mainPrimaryColor,
              unselectedLabelColor: AppColors.textCaptionColor,
              dividerColor: AppColors.transparent,
              unselectedLabelStyle: TextStyle(
                fontWeight: FontWeight.w400,
                fontSize: 14.sp,
                color: AppColors.textCaptionColor,
              ),
              labelStyle: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w500,
              ),
              tabs: [
                Tab(text: AppString.cashCollect.tr),
                Tab(text: AppString.onlinePayment.tr),
              ],
            ),
          ),
        ),
      ),
      body: Obx(
        () => PopScope(
          canPop: isPop.value,
          onPopInvokedWithResult: (didPop, result) async {
            if (didPop == false) {
              final result = await AppDialog.commonDialog(
                barrierDismiss: false,
                childs: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CommonText(
                      string: "E-Taxi",
                      fontWeight: FontWeight.w600,
                      fontSize: 26.sp,
                    ),
                    16.verticalSpace,
                    CommonText(
                      string: "Are you sure you want to back",
                      fontSize: 16.sp,
                      softWrap: true,
                    ),
                    24.verticalSpace,
                    CustomButton(
                      text: "NO",
                      onTap: () {
                        Get.back(result: false);
                      },
                    ),
                    16.verticalSpace,
                    CustomButton(
                      text: "Yes",
                      buttonColor: AppColors.transparent,
                      borderColor: AppColors.blackColor,
                      onTap: () {
                        Get.back(result: true);
                      },
                    ),
                  ],
                ),
              );
              if (result) {
                isPop.value = true;
                homeController.prepareForNextRide();
                Navigation.popUntilRoute(Routes.homeScreen);
              }
            }
          },
          child: SafeArea(
            child: TabBarView(
              controller: _tabController,
              children: [
                Container(
                  margin: EdgeInsets.all(24.w),
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: AppColors.whiteColor,
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Align(
                          alignment: Alignment.center,
                          child: CommonText(
                            string: AppString.willPay.tr.replaceAll(
                              '@name',
                              homeController.rideCompleteModel.value?.booking
                                      ?.user?.name ??
                                  "",
                            ),
                            fontSize: 16.sp,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        Align(
                          alignment: AlignmentGeometry.center,
                          child: CommonText(
                            string: Utils.formatCurrency(
                              homeController
                                  .rideCompleteModel
                                  .value
                                  ?.fare
                                  ?.totalAmount,
                            ),
                            fontSize: 20.sp,
                          ),
                        ),

                        const Divider(),
                        CommonText(
                          string: AppString.prizeBrackDown.tr,
                          fontSize: 20.sp,
                          fontWeight: FontWeight.w600,
                        ),
                        rowWidget(
                          title: AppString.baseFare.tr,
                          price:
                              '${homeController.rideCompleteModel.value?.fare?.baseFare}',
                        ).paddingOnly(top: 8.h),
                        rowWidget(
                          title: AppString.distanceFare.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.distanceFare}",
                        ).paddingOnly(top: 8.h),
                        rowWidget(
                          title: AppString.timeFare.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.timeFare}",
                        ).paddingOnly(top: 8.h),
                        rowWidget(
                          title: AppString.waitingCharge.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.waitingCharge}",
                        ).paddingOnly(top: 8.h, bottom: 4.h),
                        rowWidget(
                          title: AppString.nightCharge.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.nightCharge}",
                        ).paddingOnly(top: 4.h, bottom: 4.h),
                        rowWidget(
                          title: AppString.surgeCharge.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.surgeAmount}",
                        ).paddingOnly(top: 4.h, bottom: 4.h),
                        rowWidget(
                          title: AppString.taxFare.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.taxAmount}",
                        ).paddingOnly(top: 4.h, bottom: 4.h),

                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                CommonText(
                                  string: AppString.debtAmount.tr,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.bodyText,
                                  fontSize: 14.sp,
                                ).paddingOnly(top: 2.w),
                                SizedBox(width: 6),
                                SizedBox(
                                  height: 15.w,
                                  width: 15.w,
                                  child: Tooltip(
                                    message: AppString.debtAmountNotInEarnings.tr,
                                    triggerMode: TooltipTriggerMode.tap,
                                    showDuration: Duration(seconds: 5),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 8.w,
                                      vertical: 6.w,
                                    ),
                                    margin: EdgeInsets.all(16),
                                    verticalOffset: 20,
                                    preferBelow: false,
                                    decoration: BoxDecoration(
                                      color: AppColors.mainPrimaryColor,
                                      borderRadius: BorderRadius.circular(8),
                                    ),

                                    textAlign: TextAlign.center,
                                    textStyle: TextStyle(
                                      color: AppColors.whiteColor,
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    child: Icon(
                                      Icons.info_outline,
                                      color: AppColors.blackColor,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            CommonText(
                              string:
                                  "${Utils.formatCurrency("${homeController.rideCompleteModel.value?.fare?.debtAmount}".replaceAll("-", ""))}",
                              fontWeight: FontWeight.w500,
                              color: AppColors.bodyText,
                              fontSize: 14.sp,
                            ),
                          ],
                        ),

                        const Divider(),
                        rowWidget(
                          title: AppString.totalFare.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.totalAmount}",
                          isGreen: true,
                        ).paddingOnly(top: 8.h),

                        rowWidget(
                          title: AppString.discountAmount.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.discountAmount ?? "0.00"}",
                          isMinus: true,
                        ).paddingOnly(top: 8.h, bottom: 4.h),
                      ],
                    ),
                  ),
                ),
                Container(
                  margin: EdgeInsets.all(24.w),
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: AppColors.whiteColor,
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Align(
                          alignment: Alignment.center,
                          child: CommonText(
                            string: AppString.willPay.tr.replaceAll(
                              '@name',
                              homeController.rideCompleteModel.value?.booking
                                      ?.user?.name ??
                                  "",
                            ),
                            fontSize: 16.sp,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        Align(
                          alignment: AlignmentGeometry.center,
                          child: CommonText(
                            string: Utils.formatCurrency(
                              homeController
                                  .rideCompleteModel
                                  .value
                                  ?.fare
                                  ?.totalAmount,
                            ),
                            fontSize: 20.sp,
                          ),
                        ),

                        const Divider(),
                        CommonText(
                          string: AppString.prizeBrackDown.tr,
                          fontSize: 20.sp,
                          fontWeight: FontWeight.w600,
                        ),
                        rowWidget(
                          title: AppString.baseFare.tr,
                          price:
                              '${homeController.rideCompleteModel.value?.fare?.baseFare}',
                        ).paddingOnly(top: 8.h),
                        rowWidget(
                          title: AppString.distanceFare.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.distanceFare}",
                        ).paddingOnly(top: 8.h),
                        rowWidget(
                          title: AppString.timeFare.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.timeFare}",
                        ).paddingOnly(top: 8.h),
                        rowWidget(
                          title: AppString.waitingCharge.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.waitingCharge}",
                        ).paddingOnly(top: 8.h, bottom: 4.h),
                        rowWidget(
                          title: AppString.nightCharge.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.nightCharge}",
                        ).paddingOnly(top: 4.h, bottom: 4.h),
                        rowWidget(
                          title: AppString.surgeCharge.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.surgeAmount}",
                        ).paddingOnly(top: 4.h, bottom: 4.h),
                        rowWidget(
                          title: AppString.taxFare.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.taxAmount}",
                        ).paddingOnly(top: 4.h, bottom: 4.h),

                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                CommonText(
                                  string: AppString.debtAmount.tr,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.bodyText,
                                  fontSize: 14.sp,
                                ).paddingOnly(top: 2.w),
                                SizedBox(width: 6),
                                SizedBox(
                                  height: 15.w,
                                  width: 15.w,
                                  child: Tooltip(
                                    message: AppString.debtAmountNotInEarnings.tr,
                                    triggerMode: TooltipTriggerMode.tap,
                                    showDuration: Duration(seconds: 5),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 8.w,
                                      vertical: 6.w,
                                    ),
                                    margin: EdgeInsets.all(16),
                                    verticalOffset: 20,
                                    preferBelow: false,
                                    decoration: BoxDecoration(
                                      color: AppColors.mainPrimaryColor,
                                      borderRadius: BorderRadius.circular(8),
                                    ),

                                    textAlign: TextAlign.center,
                                    textStyle: TextStyle(
                                      color: AppColors.whiteColor,
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    child: Icon(
                                      Icons.info_outline,
                                      color: AppColors.blackColor,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            CommonText(
                              string:
                                  "${Utils.formatCurrency("${homeController.rideCompleteModel.value?.fare?.debtAmount}".replaceAll("-", ""))}",
                              fontWeight: FontWeight.w500,
                              color: AppColors.bodyText,
                              fontSize: 14.sp,
                            ),
                          ],
                        ),
                        const Divider(),
                        rowWidget(
                          title: AppString.totalFare.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.totalAmount}",
                          isGreen: true,
                        ).paddingOnly(top: 8.h),

                        rowWidget(
                          title: AppString.discountAmount.tr,
                          price:
                              "${homeController.rideCompleteModel.value?.fare?.discountAmount ?? "0.00"}",
                        ).paddingOnly(top: 8.h, bottom: 4.h),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        bottom: Utils().checkPlatForm,

        child: Obx(
          () => Constants.transactionId.value.isEmpty
              ? CustomButton(
                  text: "",
                  prefixIconWidget: Row(
                    children: [
                      CommonText(string: AppString.customerIsDoingPayment.tr),
                    ],
                  ),
                ).paddingOnly(left: 16.w, right: 16.w, bottom: 24.h)
              : CustomButton(
                  text: firstIndex.value == 0
                      ? AppString.cashCollect.tr
                      : AppString.onlineConfirm.tr,
                  onTap: () {
                    homeController.driverConfirmCashPayment(
                      status: "completed",
                      transactionId: Constants.transactionId.value,
                    );
                  },
                ).paddingOnly(left: 16.w, right: 16.w, bottom: 24.h),
        ),
      ),
    );
  }

  Widget rowWidget({
    required String title,
    required String price,
    bool isGreen = false,
    bool isMinus = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,

      children: [
        CommonText(
          string: title,
          fontWeight: FontWeight.w500,
          color: isGreen ? AppColors.greenColor : AppColors.bodyText,
          fontSize: isGreen ? 16.sp : 14.sp,
        ),
        CommonText(
          string:
              "${isMinus ? "-" : ""}${Utils.formatCurrency(price.replaceAll("-", ""))}",
          fontWeight: FontWeight.w500,
          color: isGreen ? AppColors.greenColor : AppColors.bodyText,
          fontSize: isGreen ? 16.sp : 14.sp,
        ),
      ],
    );
  }
}
