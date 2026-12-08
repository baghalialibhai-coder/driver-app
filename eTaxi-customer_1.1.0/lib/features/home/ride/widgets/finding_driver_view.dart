import 'dart:math' as math;

import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// Full-screen "Finding your driver" overlay shown over the map while the
/// booking waits for a driver to accept.
class FindingDriverView extends StatefulWidget {
  const FindingDriverView({
    super.key,
    required this.rideName,
    required this.pickupName,
    required this.onCancel,
  });

  final String rideName;
  final String pickupName;
  final VoidCallback onCancel;

  @override
  State<FindingDriverView> createState() => _FindingDriverViewState();
}

class _FindingDriverViewState extends State<FindingDriverView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _subtitle {
    final ride = widget.rideName.trim();
    final pickup = widget.pickupName.trim();
    if (ride.isEmpty || pickup.isEmpty) {
      return AppString.weAreLookingForDriver.tr;
    }
    return AppString.matchingClosestRideNear.trParams({
      'ride': ride,
      'place': pickup,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: AppColors.woodsmoke.withValues(alpha: 0.88)),
          ColoredBox(color: AppColors.whiteColor.withValues(alpha: 0.07)),
          Positioned(
            top: 196.h,
            left: 0,
            right: 0,
            child: Center(child: _SearchPulse(animation: _controller)),
          ),
          Positioned(
            top: 454.h,
            left: 40.w,
            right: 40.w,
            child: Column(
              spacing: 8.5.h,
              children: [
                _BouncingDots(animation: _controller),
                Padding(
                  padding: EdgeInsets.only(top: 5.5.h),
                  child: CommonText(
                    string: AppString.findingYourDriver.tr,
                    fontSize: 24.sp,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.6,
                    color: AppColors.whiteColor,
                    textAlign: TextAlign.center,
                  ),
                ),
                CommonText(
                  string: _subtitle,
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w300,
                  height: 1.55,
                  softWrap: true,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  color: AppColors.whiteColor.withValues(alpha: 0.55),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          Positioned(
            top: 582.h,
            left: 40.w,
            right: 40.w,
            child: _SearchProgressBar(animation: _controller),
          ),
          Positioned(
            left: 20.w,
            right: 20.w,
            bottom: 10.h + MediaQuery.paddingOf(context).bottom,
            child: Column(
              spacing: 10.h,
              children: [
                _VerifiedDriversNote(),
                _CancelButton(onTap: widget.onCancel),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Primary car badge with orange rings rippling outward from it.
class _SearchPulse extends StatelessWidget {
  const _SearchPulse({required this.animation});

  final Animation<double> animation;

  static const int _ringCount = 3;

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.mainPrimaryColor;
    final badgeSize = 76.w;
    final maxRingSize = 460.w;

    return SizedBox.square(
      dimension: 200.w,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          AnimatedBuilder(
            animation: animation,
            builder: (context, _) => Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < _ringCount; i++)
                  _ring(
                    progress: (animation.value + i / _ringCount) % 1,
                    from: badgeSize,
                    to: maxRingSize,
                    color: primary,
                  ),
              ],
            ),
          ),
          Container(
            width: badgeSize,
            height: badgeSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: primary,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: primary.withValues(alpha: 0.9),
                  offset: const Offset(0, 20),
                  blurRadius: 50,
                  spreadRadius: -12,
                ),
              ],
            ),
            child: CustomImage(
              image: IconAsset.findingDriverCar,
              wt: 34.w,
              ht: 34.w,
            ),
          ),
        ],
      ),
    );
  }

  Widget _ring({
    required double progress,
    required double from,
    required double to,
    required Color color,
  }) {
    final size = from + (to - from) * progress;
    final fade = math.pow(1 - progress, 2).toDouble();
    return OverflowBox(
      maxWidth: size,
      maxHeight: size,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color.withValues(alpha: 0.5 * fade)),
        ),
      ),
    );
  }
}

/// Three 6px primary dots that bounce and brighten in a wave.
class _BouncingDots extends StatelessWidget {
  const _BouncingDots({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.mainPrimaryColor;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 6.w,
        children: [
          for (var i = 0; i < 3; i++)
            Builder(
              builder: (context) {
                // Two bounces per controller cycle, each dot a third behind.
                final phase = (animation.value * 2 - i / 3) % 1;
                final wave = math.max(0.0, math.sin(phase * 2 * math.pi));
                return Transform.translate(
                  offset: Offset(0, -3.h * wave),
                  child: Container(
                    width: 6.w,
                    height: 6.w,
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.22 + 0.7 * wave),
                      shape: BoxShape.circle,
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// Thin white track with a primary segment sweeping across it.
class _SearchProgressBar extends StatelessWidget {
  const _SearchProgressBar({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        height: 3.h,
        child: ColoredBox(
          color: AppColors.whiteColor.withValues(alpha: 0.12),
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, _) => FractionallySizedBox(
              widthFactor: 0.3,
              alignment: Alignment(
                -1.6 + 3.2 * Curves.easeInOut.transform(animation.value),
                0,
              ),
              child: ColoredBox(color: AppColors.mainPrimaryColor),
            ),
          ),
        ),
      ),
    );
  }
}

class _VerifiedDriversNote extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: 52.h),
      padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: AppColors.whiteColor.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Row(
        spacing: 11.w,
        children: [
          CustomImage(
            image: IconAsset.shieldCheck,
            wt: 17.w,
            ht: 17.w,
            color: AppColors.mainPrimaryColor,
          ),
          Expanded(
            child: CommonText(
              string: AppString.everyDriverIsVerified.trParams({
                'app': AppConstant().appName,
              }),
              fontSize: 12.5.sp,
              fontWeight: FontWeight.w300,
              softWrap: true,
              color: AppColors.whiteColor.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}

class _CancelButton extends StatelessWidget {
  const _CancelButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16.r);
    return Material(
      color: AppColors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: AppColors.whiteColor.withValues(alpha: 0.16)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashColor: AppColors.whiteColor.withValues(alpha: 0.08),
        child: SizedBox(
          width: double.infinity,
          height: 52.h,
          child: Center(
            child: CommonText(
              string: AppString.cancel.tr,
              fontSize: 14.5.sp,
              fontWeight: FontWeight.w500,
              color: AppColors.whiteColor.withValues(alpha: 0.8),
            ),
          ),
        ),
      ),
    );
  }
}
