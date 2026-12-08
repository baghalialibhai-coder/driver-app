import 'package:e_taxi/commons/widgets/cachenetworkimage.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Building blocks shared by the ride screens (driver arriving, safety
/// toolkit, driver details, chat).

/// 246 -> "4:06". Negative values show as "0:00".
String formatClock(int seconds) {
  final safe = seconds < 0 ? 0 : seconds;
  final secs = (safe % 60).toString().padLeft(2, '0');
  return "${safe ~/ 60}:$secs";
}

/// Short name for an address: its first comma part that has a letter in it,
/// so "12, Palm Grove Road, Bengaluru" -> "Palm Grove Road".
String shortPlaceName(String? address) {
  final parts = (address ?? "").split(',').map((part) => part.trim());
  return parts.firstWhere(
    (part) => part.contains(RegExp(r'\p{L}', unicode: true)),
    orElse: () => parts.first,
  );
}

/// White tappable box with a 1px Athens Gray border and 16px corners.
class OutlinedTapBox extends StatelessWidget {
  const OutlinedTapBox({
    super.key,
    required this.onTap,
    required this.child,
    this.width = double.infinity,
    this.height,
  });

  final VoidCallback onTap;
  final Widget child;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.whiteColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.r),
        side: const BorderSide(color: AppColors.athensGray),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(width: width, height: height, child: child),
      ),
    );
  }
}

/// Outlined button with an icon and a label (Message, Call, ...). Defaults to
/// 52px tall with an 18px icon and 13px text.
class RideContactButton extends StatelessWidget {
  const RideContactButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.height = 52,
    this.iconSize = 18,
    this.fontSize = 13,
  });

  final String icon;
  final String label;
  final VoidCallback onTap;
  final double height;
  final double iconSize;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return OutlinedTapBox(
      height: height.h,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 6.w),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8.w,
          children: [
            CustomImage(image: icon, wt: iconSize.w, ht: iconSize.w),
            Flexible(
              child: CommonText(
                string: label,
                fontSize: fontSize.sp,
                fontWeight: FontWeight.w500,
                color: AppColors.woodsmoke,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grey chip with a primary star and the rating, e.g. "★ 4.92".
class DriverRatingChip extends StatelessWidget {
  const DriverRatingChip({super.key, required this.rating});

  final String rating;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: AppColors.surfaceGrey,
        borderRadius: BorderRadius.circular(7.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 3.w,
        children: [
          CustomImage(
            image: IconAsset.ratingStar,
            wt: 11.w,
            ht: 11.w,
            color: AppColors.mainPrimaryColor,
          ),
          CommonText(
            string: rating,
            fontSize: 11.5.sp,
            fontWeight: FontWeight.w600,
            color: AppColors.woodsmoke,
          ),
        ],
      ),
    );
  }
}

/// Rounded driver photo (initials when missing) with the primary check badge
/// at the bottom-right. [badgeOverflow] is how far the badge pokes out past
/// the photo on the right and bottom.
class VerifiedDriverAvatar extends StatelessWidget {
  const VerifiedDriverAvatar({
    super.key,
    required this.photo,
    required this.name,
    required this.size,
    required this.radius,
    required this.badgeSize,
    required this.checkSize,
    required this.badgeOverflow,
  });

  final String photo;
  final String name;
  final double size;
  final double radius;
  final double badgeSize;
  final double checkSize;
  final Offset badgeOverflow;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size + badgeOverflow.dx,
      height: size + badgeOverflow.dy,
      child: Stack(
        children: [
          NetworkImageWidget(
            image: photo,
            displayName: name,
            wt: size,
            ht: size,
            radius: radius,
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: badgeSize,
              height: badgeSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.mainPrimaryColor,
                borderRadius: BorderRadius.circular(badgeSize / 2),
                border: Border.all(color: AppColors.whiteColor, width: 2),
              ),
              child: CustomImage(
                image: IconAsset.verifiedCheck,
                wt: checkSize,
                ht: checkSize,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounded-square tappable tile with a centred icon: header back / call
/// buttons (38px by default), driver-card buttons and the chat send button.
/// [glow] adds a drop shadow in [color].
class HeaderIconButton extends StatelessWidget {
  const HeaderIconButton({
    super.key,
    required this.color,
    required this.onTap,
    required this.child,
    this.size,
    this.radius,
    this.glow = false,
  });

  final Color color;
  final VoidCallback onTap;
  final Widget child;

  /// Defaults to 38.w.
  final double? size;

  /// Defaults to 13.r.
  final double? radius;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius ?? 13.r);
    final tile = Material(
      color: color,
      borderRadius: borderRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.square(
          dimension: size ?? 38.w,
          child: Center(child: child),
        ),
      ),
    );
    if (!glow) return tile;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.9),
            offset: const Offset(0, 12),
            blurRadius: 26,
            spreadRadius: -12,
          ),
        ],
      ),
      child: tile,
    );
  }
}

/// Top bar of the ride screens (chat, driver details): [children] in a row
/// with a thin bottom border.
class RideHeaderBar extends StatelessWidget {
  const RideHeaderBar({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 13.h),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.athensGray)),
      ),
      child: Row(spacing: 11.w, children: children),
    );
  }
}

/// Full-width primary button with a primary glow underneath, used across
/// the ride screens.
class PrimaryGlowButton extends StatelessWidget {
  const PrimaryGlowButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.height,
    required this.radius,
    required this.fontSize,
    required this.shadowOffsetY,
    required this.shadowBlur,
    required this.shadowSpread,
  });

  final String label;
  final VoidCallback onTap;
  final double height;
  final double radius;
  final double fontSize;
  final double shadowOffsetY;
  final double shadowBlur;
  final double shadowSpread;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    final primary = AppColors.mainPrimaryColor;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.85),
            offset: Offset(0, shadowOffsetY),
            blurRadius: shadowBlur,
            spreadRadius: shadowSpread,
          ),
        ],
      ),
      child: Material(
        color: primary,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: double.infinity,
            height: height,
            child: Center(
              child: CommonText(
                string: label,
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                color: AppColors.whiteColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Grey [HeaderIconButton] with the back arrow.
class HeaderBackButton extends StatelessWidget {
  const HeaderBackButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return HeaderIconButton(
      color: AppColors.surfaceGrey,
      onTap: onTap,
      child: CustomImage(image: IconAsset.back, wt: 18.w, ht: 18.w),
    );
  }
}

/// 9px rounded square marking a place (pickup in woodsmoke, drop in primary).
class PlaceSquareMarker extends StatelessWidget {
  const PlaceSquareMarker({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9.w,
      height: 9.w,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3.r),
      ),
    );
  }
}
