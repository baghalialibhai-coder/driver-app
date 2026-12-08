import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/common/widgets/map_sheet_widgets.dart';
import 'package:e_taxi/features/profile/controller/profile_controller.dart';
import 'package:e_taxi/features/wallet/controller/wallet_controller.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// "Pay with" bottom sheet for picking a ride's payment method.
///
/// Resolves to the picked method ("wallet", "cash", "razorpay", "stripe"),
/// or null when dismissed without a change.
class PayWithSheet extends StatefulWidget {
  const PayWithSheet({
    super.key,
    required this.amount,
    this.currentMethod,
    this.bookingId,
  });

  /// Fare the method has to cover; wallet is refused when it can't.
  final String amount;
  final String? currentMethod;

  /// Set when changing the method of an existing booking; the new method is
  /// then saved on the booking before the sheet closes.
  final String? bookingId;

  static Future<String?> show({
    required String amount,
    String? currentMethod,
    String? bookingId,
  }) {
    return showModalBottomSheet<String>(
      context: Get.context!,
      isScrollControlled: true,
      backgroundColor: AppColors.transparent,
      builder: (_) => PayWithSheet(
        amount: amount,
        currentMethod: currentMethod,
        bookingId: bookingId,
      ),
    );
  }

  @override
  State<PayWithSheet> createState() => _PayWithSheetState();
}

class _PayWithSheetState extends State<PayWithSheet> {
  static const _wallet = 'wallet';
  static const _online = ['razorpay', 'stripe'];
  static const _cash = 'cash';

  late String? _selected = _initialSelection();
  bool _isSaving = false;

  List<String> get _methods {
    final available =
        Get.find<ProfileController>().userModel.value?.availablePayment ?? [];
    return [
      _wallet,
      ..._online.where(available.contains),
      if (available.contains(_cash)) _cash,
    ];
  }

  String? _initialSelection() {
    final method = widget.currentMethod?.trim().toLowerCase();
    return _methods.contains(method) ? method : null;
  }

  double? get _walletBalance {
    if (!Get.isRegistered<WalletController>()) return null;
    final balance = Get.find<WalletController>()
        .walletModel
        .value
        ?.data
        ?.walletInfo
        ?.availableBalance;
    return balance == null ? null : double.tryParse("$balance");
  }

  double get _amount => double.tryParse(widget.amount.replaceAll(',', '')) ?? 0;

  bool get _walletCoversFare => (_walletBalance ?? 0) >= _amount;

  String _subtitle(String method) {
    switch (method) {
      case _wallet:
        return AppString.balanceAmount.trParams({
          'amount': Utils.formatCurrency("${_walletBalance ?? 0}"),
        });
      case _cash:
        return AppString.payDriverDirectly.tr;
      default:
        return AppString.payOnline.tr;
    }
  }

  String _icon(String method) {
    switch (method) {
      case _wallet:
        return IconAsset.payWallet;
      case _cash:
        return IconAsset.payCash;
      default:
        return IconAsset.payCard;
    }
  }

  Future<void> _onDone() async {
    final method = _selected;
    final current = widget.currentMethod?.trim().toLowerCase();
    if (method == null || method == current) {
      Get.back();
      return;
    }
    final bookingId = widget.bookingId;
    if (bookingId != null) {
      if (method == _wallet && !_walletCoversFare) {
        AppSnackBar.showErrorSnackBar(
          message: AppString.notEnoughBalance.tr,
          isError: true,
        );
        return;
      }
      setState(() => _isSaving = true);
      await Get.find<HomeController>().savePendingBookingPaymentMethod(
        bookingId,
        method,
      );
      if (!mounted) return;
    }
    Get.back(result: method);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20.w,
        12.h,
        20.w,
        26.h + MediaQuery.viewPaddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: AppColors.whiteColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 14.h,
        children: [
          const SheetHandle(),
          Padding(
            padding: EdgeInsets.only(top: 2.h),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: CommonText(
                string: AppString.payWith.tr,
                fontSize: 19.sp,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.38,
                color: AppColors.woodsmoke,
              ),
            ),
          ),
          Column(
            spacing: 8.h,
            children: [
              for (final method in _methods)
                _PaymentOptionTile(
                  icon: _icon(method),
                  title: Utils.localizedPaymentMethod(method),
                  subtitle: _subtitle(method),
                  subtitleColor: method == _wallet && !_walletCoversFare
                      ? AppColors.errorColor
                      : null,
                  selected: _selected == method,
                  onTap: () => setState(() => _selected = method),
                ),
            ],
          ),
          CustomButton(
            text: AppString.done.tr,
            height: 54.h,
            buttonColor: AppColors.woodsmoke,
            textColor: AppColors.whiteColor,
            fontSize: 15.sp,
            fontWeight: FontWeight.w600,
            borderRadius: BorderRadius.circular(16.r),
            isLoader: _isSaving,
            onTap: _onDone,
          ),
        ],
      ),
    );
  }
}

class _PaymentOptionTile extends StatelessWidget {
  const _PaymentOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.subtitleColor,
  });

  final String icon;
  final String title;
  final String subtitle;
  final Color? subtitleColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryContainer : AppColors.whiteColor,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: selected ? AppColors.mainPrimaryColor : AppColors.athensGray,
          ),
        ),
        child: Row(
          spacing: 12.w,
          children: [
            Container(
              width: 38.w,
              height: 38.w,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? AppColors.whiteColor : AppColors.surfaceGrey,
                borderRadius: BorderRadius.circular(13.r),
              ),
              child: CustomImage(
                image: icon,
                ht: 18.w,
                wt: 18.w,
                color: selected
                    ? AppColors.mainPrimaryColor
                    : AppColors.woodsmoke,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2.h,
                children: [
                  CommonText(
                    string: title,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                    color: AppColors.woodsmoke,
                    overflow: TextOverflow.ellipsis,
                  ),
                  CommonText(
                    string: subtitle,
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w300,
                    color: subtitleColor ?? AppColors.manatee,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            _RadioDot(selected: selected),
          ],
        ),
      ),
    );
  }
}

class _RadioDot extends StatelessWidget {
  const _RadioDot({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    if (!selected) {
      return Container(
        width: 24.w,
        height: 24.w,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.mischka, width: 2),
        ),
      );
    }
    return Container(
      width: 24.w,
      height: 24.w,
      padding: EdgeInsets.all(2.w),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.mainPrimaryColor,
      ),
      child: Container(
        padding: EdgeInsets.all(3.w),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.whiteColor,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.mainPrimaryColor,
          ),
        ),
      ),
    );
  }
}
