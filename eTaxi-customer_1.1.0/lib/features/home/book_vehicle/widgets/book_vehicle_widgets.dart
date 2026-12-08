import 'dart:math' as math;

import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/features/home/common/widgets/map_sheet_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// Floating bar over the map: back button and a pill with the destination
/// name and the trip's duration and distance.
class BookVehicleTopBar extends StatelessWidget {
  const BookVehicleTopBar({
    super.key,
    required this.onBack,
    required this.destination,
    this.tripInfo,
  });

  final VoidCallback onBack;
  final String destination;

  /// e.g. "18 min · 7.4 km"; hidden while unknown.
  final String? tripInfo;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 4.h, 20.w, 0),
      child: Row(
        spacing: 10.w,
        children: [
          MapFloatingButton(
            onTap: onBack,
            child: CustomImage(image: IconAsset.back, ht: 19.w, wt: 19.w),
          ),
          Expanded(
            child: Container(
              height: 36.w,
              padding: EdgeInsets.symmetric(horizontal: 14.w),
              decoration: BoxDecoration(
                color: AppColors.whiteColor,
                borderRadius: BorderRadius.circular(99),
                boxShadow: mapFloatingShadow(0.24),
              ),
              child: Row(
                spacing: 8.w,
                children: [
                  Expanded(
                    child: CommonText(
                      string: destination,
                      fontSize: 12.5.sp,
                      fontWeight: FontWeight.w500,
                      color: AppColors.woodsmoke,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if ((tripInfo ?? "").isNotEmpty)
                    CommonText(
                      string: tripInfo!,
                      fontSize: 11.5.sp,
                      color: AppColors.manatee,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tinted row showing the applied promo code and savings, or a prompt to
/// apply one.
class PromoCodeRow extends StatelessWidget {
  const PromoCodeRow({
    super.key,
    required this.onTap,
    this.code,
    this.savedAmount,
  });

  final VoidCallback onTap;

  /// Applied promo code; null when none is applied.
  final String? code;

  /// Formatted saving, e.g. "₹40".
  final String? savedAmount;

  @override
  Widget build(BuildContext context) {
    final applied = (code ?? "").isNotEmpty;
    final color = AppColors.primaryDark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 48.h,
        padding: EdgeInsets.symmetric(horizontal: 14.w),
        decoration: BoxDecoration(
          color: AppColors.primaryContainer,
          borderRadius: BorderRadius.circular(14.r),
        ),
        child: Row(
          spacing: 9.w,
          children: [
            CustomImage(
              image: IconAsset.gift,
              ht: 16.w,
              wt: 16.w,
              color: AppColors.mainPrimaryColor,
            ),
            Expanded(
              child: CommonText(
                string: !applied
                    ? AppString.applyPromoCode.tr
                    : (savedAmount ?? "").isEmpty
                    ? AppString.promoApplied.trParams({'code': code!})
                    : AppString.promoAppliedYouSave.trParams({
                        'code': code!,
                        'amount': savedAmount!,
                      }),
                fontSize: 12.5.sp,
                fontWeight: FontWeight.w500,
                color: color,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            CommonText(
              string: applied ? AppString.change.tr : AppString.apply.tr,
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ],
        ),
      ),
    );
  }
}

/// Grey row with the selected payment method; tapping opens the picker.
class PaymentMethodRow extends StatelessWidget {
  const PaymentMethodRow({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 52.h,
        padding: EdgeInsets.symmetric(horizontal: 14.w),
        decoration: BoxDecoration(
          color: AppColors.surfaceGrey,
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Row(
          spacing: 11.w,
          children: [
            Container(
              width: 30.w,
              height: 22.w,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.woodsmoke,
                borderRadius: BorderRadius.circular(5.r),
              ),
              child: CustomImage(image: IconAsset.card, ht: 14.w, wt: 14.w),
            ),
            Expanded(
              child: CommonText(
                string: label,
                fontSize: 13.5.sp,
                fontWeight: FontWeight.w500,
                color: AppColors.woodsmoke,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            CustomImage(image: IconAsset.chevronRight, ht: 15.w, wt: 15.w),
          ],
        ),
      ),
    );
  }
}

/// Dark "Confirm <ride> · <price>" button that fires [onConfirmed] only after
/// being held for [holdDuration]; a primary-color fill shows the progress.
/// Letting go early shakes the button and calls [onHoldTooShort].
class HoldToConfirmButton extends StatefulWidget {
  const HoldToConfirmButton({
    super.key,
    required this.title,
    required this.price,
    required this.onConfirmed,
    this.onHoldTooShort,
    this.holdDuration = const Duration(milliseconds: 900),
  });

  final String title;
  final String price;
  final VoidCallback onConfirmed;
  final VoidCallback? onHoldTooShort;
  final Duration holdDuration;

  @override
  State<HoldToConfirmButton> createState() => _HoldToConfirmButtonState();
}

class _HoldToConfirmButtonState extends State<HoldToConfirmButton>
    with TickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: widget.holdDuration,
  )..addStatusListener(_onStatus);

  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 400),
  );

  /// Whether the current press already confirmed.
  bool _confirmed = false;

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _confirmed = true;
    HapticFeedback.mediumImpact();
    _progress.value = 0;
    // Run outside the status listener: exceptions thrown inside listeners
    // are only logged, which made failures look like "nothing happened".
    Future.microtask(widget.onConfirmed);
  }

  void _start() {
    _confirmed = false;
    _progress.forward();
  }

  void _release() {
    if (_confirmed) return;
    _progress.reverse();
    HapticFeedback.lightImpact();
    _shake.forward(from: 0);
    widget.onHoldTooShort?.call();
  }

  void _cancel() {
    if (_progress.isAnimating) _progress.reverse();
  }

  @override
  void dispose() {
    _progress.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _start(),
      onTapUp: (_) => _release(),
      onTapCancel: _cancel,
      child: AnimatedBuilder(
        animation: _shake,
        builder: (context, child) {
          final t = _shake.value;
          return Transform.translate(
            offset: Offset(math.sin(t * math.pi * 4) * 8 * (1 - t), 0),
            child: child,
          );
        },
        child: Container(
          height: 62.h,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.woodsmoke,
            borderRadius: BorderRadius.circular(18.r),
            boxShadow: [
              BoxShadow(
                color: AppColors.woodsmoke.withValues(alpha: 0.6),
                offset: Offset(0, 16),
                blurRadius: 34,
                spreadRadius: -14,
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _progress,
                  builder: (context, _) => FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: _progress.value,
                    child: ColoredBox(color: AppColors.mainPrimaryColor),
                  ),
                ),
              ),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 10.w,
                  children: [
                    Flexible(child: _label(widget.title, AppColors.whiteColor)),
                    if (widget.price.isNotEmpty) ...[
                      _label("·", AppColors.whiteColor.withValues(alpha: 0.55)),
                      _label(widget.price, AppColors.whiteColor),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text, Color color) => CommonText(
    string: text,
    fontSize: 16.sp,
    fontWeight: FontWeight.w600,
    color: color,
    overflow: TextOverflow.ellipsis,
  );
}
