import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custom_loading_widget.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/commons/widgets/dialog.dart';
import 'package:e_taxi/commons/widgets/no_data_widget.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/features/subscription/controller/subscription_controller.dart';
import 'package:e_taxi/features/subscription/models/subscription_model.dart';
import 'package:e_taxi/features/subscription/widgets/subscription_widgets.dart';

/// Plans, the current plan and buying a plan
/// (`/driver/subscription/plans`, `/purchase`, `/verify-payment`).
class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  final _controller = SubscriptionController.instance;
  final RxInt _selectedPlanIndex = 0.obs;

  @override
  void initState() {
    super.initState();
    Future.microtask(_controller.getPlans);
  }

  SubscriptionPlan? get _selectedPlan {
    final plans = _controller.plansData.value?.plans ?? [];
    if (plans.isEmpty) return null;
    return plans[_selectedPlanIndex.value.clamp(0, plans.length - 1)];
  }

  /// No new plan can be bought while one is active or upcoming (409).
  bool get _canBuy =>
      _controller.isEnabled &&
      _controller.activeSubscription == null &&
      _selectedPlan != null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteGrey,
      appBar: CustomAppBar(
        centerTitle: false,
        title: AppString.subscription.tr,
        actions: [
          IconButton(
            onPressed: () =>
                Navigation.pushNamed(Routes.subscriptionHistoryScreen),
            icon: Icon(Icons.history, color: AppColors.titleTextColor),
          ),
        ],
      ),
      body: SafeArea(
        bottom: Utils().checkPlatForm,
        child: Obx(() {
          final data = _controller.plansData.value;
          if (data == null) {
            if (_controller.plansLoading.value) {
              return const Center(child: CustomLoadingWidget());
            }
            return NoDataWidget(
              icon: ImagesAsset.noData,
              title: AppString.noDataAvailable.tr,
              subTitle: AppString.tryAgain.tr,
              onTap: _controller.getPlans,
            );
          }
          if (!data.isEnabled) {
            return NoDataWidget(
              icon: ImagesAsset.noData,
              title: AppString.subscriptionNotAvailable.tr,
              subTitle: "",
              onTap: _controller.getPlans,
            );
          }
          return RefreshIndicator(
            onRefresh: _controller.getPlans,
            child: _buildContent(data),
          );
        }),
      ),
      bottomNavigationBar: Obx(
        () => _canBuy
            ? SafeArea(
                child: CustomButton(
                  text: AppString.buyPlan.tr,
                  onTap: _showPaymentMethods,
                ).paddingAll(16.w),
              )
            : const SizedBox.shrink(),
      ),
    );
  }

  Widget _buildContent(SubscriptionPlansData data) {
    final current = data.activeSubscription;
    final pendingId = _controller.pendingTransactionId.value;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(16.w),
      children: [
        if (pendingId != null) ...[
          _PendingPaymentCard(
            onCheckAgain: () => _controller.verifyPayment(pendingId),
          ),
          16.verticalSpace,
        ],
        if (current != null) ...[
          CurrentPlanCard(subscription: current),
          24.verticalSpace,
        ],
        CommonText(
          string: AppString.choosePlan.tr,
          fontSize: 16.sp,
          fontWeight: FontWeight.w600,
        ),
        12.verticalSpace,
        if (data.plans.isEmpty)
          CommonText(
            string: AppString.noPlansAvailable.tr,
            color: AppColors.textCaptionColor,
          ).paddingSymmetric(vertical: 24.h)
        else
          ...List.generate(data.plans.length, (index) {
            return Obx(() {
              // Read before the `current` check: if `&&` short-circuits, the
              // Obx has no observable and GetX throws.
              final selectedIndex = _selectedPlanIndex.value;
              return PlanCard(
                plan: data.plans[index],
                isSelected: current == null && selectedIndex == index,
                onTap: current == null
                    ? () => _selectedPlanIndex.value = index
                    : null,
              );
            }).paddingOnly(bottom: 12.h);
          }),
      ],
    );
  }

  void _showPaymentMethods() {
    final plan = _selectedPlan;
    final data = _controller.plansData.value;
    if (plan == null || data == null) return;
    final methods = data.paymentMethods
        .map(SubscriptionPaymentMethod.fromValue)
        .whereType<SubscriptionPaymentMethod>()
        .toList();
    if (methods.isEmpty) return;
    final selected = methods.first.obs;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.whiteColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12.r)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8.h,
            children: [
              CommonText(
                string: AppString.selectPaymentMethod.tr,
                fontWeight: FontWeight.w600,
                fontSize: 16.sp,
              ),
              CommonText(
                string:
                    "${plan.name} · "
                    "${Utils.formatCurrency(plan.price.toString(), symbol: plan.currencySymbol)}",
                color: AppColors.textCaptionColor,
              ),
              const Divider(),
              ...methods.map(
                (method) => Obx(
                  () => _PaymentMethodTile(
                    method: method,
                    walletBalance: Utils.formatCurrency(
                      data.walletBalance.toString(),
                      symbol: data.currencySymbol,
                    ),
                    isSelected: selected.value == method,
                    onTap: () => selected.value = method,
                  ),
                ),
              ),
              8.verticalSpace,
              CustomButton(
                text: AppString.continueString.tr,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _buy(plan, selected.value);
                },
              ),
            ],
          ).paddingAll(16.w),
        );
      },
    );
  }

  Future<void> _buy(
    SubscriptionPlan plan,
    SubscriptionPaymentMethod method,
  ) async {
    final result = await _controller.purchase(
      plan: plan,
      paymentMethod: method.value,
    );
    final payment = result?.payment;
    if (result == null || !result.requiresPayment || payment == null) return;
    if (payment.isExistingPayment && !await _confirmExistingPayment(payment)) {
      // Keep it on screen so the driver can still check it later.
      _controller.pendingTransactionId.value = payment.transactionId;
      return;
    }
    await _controller.completeOnlinePayment(payment);
  }

  /// Purchase returned an earlier pending payment, possibly for a different
  /// plan than the one tapped. Ask before reopening it.
  Future<bool> _confirmExistingPayment(SubscriptionPayment payment) async {
    final confirmed = await AppDialog.commonDialog<bool>(
      childs: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12.h,
        children: [
          CommonText(
            string: AppString.paymentPending.tr,
            fontSize: 16.sp,
            fontWeight: FontWeight.w600,
          ),
          CommonText(
            string: AppString.pendingPaymentForPlan.tr.replaceAll(
              '@plan',
              payment.planName,
            ),
            softWrap: true,
          ),
          // Pop with the dialog's own context: Get.back() would close an
          // open snackbar instead of the dialog.
          Builder(
            builder: (dialogContext) => Row(
              spacing: 12.w,
              children: [
                Expanded(
                  child: CustomButton(
                    text: AppString.cancel.tr,
                    buttonColor: AppColors.whiteColor,
                    borderColor: AppColors.textFieldBorderColor,
                    textColor: AppColors.titleTextColor,
                    onTap: () => Navigator.of(dialogContext).pop(false),
                  ),
                ),
                Expanded(
                  child: CustomButton(
                    text: AppString.completePayment.tr,
                    onTap: () => Navigator.of(dialogContext).pop(true),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }
}

class _PendingPaymentCard extends StatelessWidget {
  const _PendingPaymentCard({required this.onCheckAgain});

  final VoidCallback onCheckAgain;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: AppColors.warningBgColor,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8.h,
        children: [
          CommonText(
            string: AppString.paymentPending.tr,
            color: AppColors.warningColor,
            fontWeight: FontWeight.w600,
          ),
          CommonText(
            string: AppString.paymentPendingMessage.tr,
            softWrap: true,
          ),
          CustomButton(text: AppString.checkAgain.tr, onTap: onCheckAgain),
        ],
      ),
    );
  }
}

class _PaymentMethodTile extends StatelessWidget {
  const _PaymentMethodTile({
    required this.method,
    required this.walletBalance,
    required this.isSelected,
    required this.onTap,
  });

  final SubscriptionPaymentMethod method;
  final String walletBalance;
  final bool isSelected;
  final VoidCallback onTap;

  (String icon, String title) get _iconAndTitle => switch (method) {
    SubscriptionPaymentMethod.wallet => (
      IconAsset.wallet,
      AppString.walletWithBalance.tr.replaceAll('@amount', walletBalance),
    ),
    SubscriptionPaymentMethod.razorpay => (
      IconAsset.razorPay,
      AppString.razorpay.tr,
    ),
    SubscriptionPaymentMethod.stripe => (IconAsset.stripe, AppString.stripe.tr),
    SubscriptionPaymentMethod.paytm => (IconAsset.money, AppString.paytm.tr),
  };

  @override
  Widget build(BuildContext context) {
    final (icon, title) = _iconAndTitle;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.translucent,
      child: Container(
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8.r),
          border: Border.all(
            color: isSelected
                ? AppColors.mainPrimaryColor
                : AppColors.textFieldBorderColor,
          ),
        ),
        child: Row(
          spacing: 16.w,
          children: [
            CustomImage(image: icon, ht: 24.h, wt: 24.h),
            Expanded(child: CommonText(string: title, fontSize: 16.sp)),
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: AppColors.mainPrimaryColor,
            ),
          ],
        ),
      ),
    );
  }
}
