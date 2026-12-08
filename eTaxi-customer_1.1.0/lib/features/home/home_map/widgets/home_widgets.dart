import 'package:e_taxi/commons/widgets/cachenetworkimage.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/features/home/common/widgets/map_sheet_widgets.dart';
import 'package:e_taxi/features/home/search/models/address_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// White rounded control floating over the map (menu, wallet, bell, ...).
class HomeFloatingButton extends StatelessWidget {
  const HomeFloatingButton({
    super.key,
    required this.child,
    required this.onTap,
    this.padding,
  });

  final Widget child;
  final VoidCallback onTap;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 44.w,
        constraints: BoxConstraints(minWidth: 44.w),
        padding: padding,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.whiteColor,
          borderRadius: BorderRadius.circular(16.r),
          boxShadow: mapFloatingShadow(),
        ),
        child: child,
      ),
    );
  }
}

class HomeTopBar extends StatelessWidget {
  const HomeTopBar({
    super.key,
    required this.walletBalance,
    required this.onMenuTap,
    required this.onWalletTap,
    required this.onNotificationTap,
  });

  final String walletBalance;
  final VoidCallback onMenuTap;
  final VoidCallback onWalletTap;
  final VoidCallback onNotificationTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        HomeFloatingButton(
          onTap: onMenuTap,
          child: CustomImage(image: IconAsset.menu, ht: 20.w, wt: 20.w),
        ),
        Row(
          spacing: 9.w,
          children: [
            HomeFloatingButton(
              onTap: onWalletTap,
              padding: EdgeInsets.symmetric(horizontal: 14.w),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8.w,
                children: [
                  Container(
                    height: 8.w,
                    width: 8.w,
                    decoration: BoxDecoration(
                      color: AppColors.mainPrimaryColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  CommonText(
                    string: walletBalance,
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.w500,
                    color: AppColors.woodsmoke,
                  ),
                ],
              ),
            ),
            HomeFloatingButton(
              onTap: onNotificationTap,
              child: CustomImage(image: IconAsset.bell, ht: 19.w, wt: 19.w),
            ),
          ],
        ),
      ],
    );
  }
}

class HomeBottomSheet extends StatelessWidget {
  const HomeBottomSheet({
    super.key,
    required this.userName,
    required this.profilePhoto,
    required this.addresses,
    required this.onSearchTap,
    required this.onAddressTap,
    this.footer,
  });

  final String userName;
  final String profilePhoto;
  final List<AddressModel> addresses;
  final VoidCallback onSearchTap;
  final ValueChanged<AddressModel> onAddressTap;

  /// Extra content below the services row (promo banners).
  final Widget? footer;

  String get _greeting {
    final hour = DateTime.now().hour;
    final key = hour < 12
        ? AppString.goodMorning
        : hour < 17
        ? AppString.goodAfternoon
        : AppString.goodEvening;
    final name = userName.trim().split(' ').first;
    return name.isEmpty ? key.tr : '${key.tr}, $name';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.whiteColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30.r)),
        boxShadow: mapSheetShadow(0.22),
      ),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 20.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12.h,
          children: [
            const SheetHandle(),
            Padding(
              padding: EdgeInsets.only(top: 4.h),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 12.w,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2.h,
                      children: [
                        CommonText(
                          string: _greeting,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w300,
                          color: AppColors.manatee,
                          overflow: TextOverflow.ellipsis,
                        ),
                        CommonText(
                          string: AppString.whereAreYouOffTo.tr,
                          fontSize: 23.sp,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.575,
                          color: AppColors.woodsmoke,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  ClipOval(
                    child: NetworkImageWidget(
                      image: profilePhoto,
                      displayName: userName,
                      ht: 38.w,
                      wt: 38.w,
                    ),
                  ),
                ],
              ),
            ),
            _SearchBar(onTap: onSearchTap),
            if (addresses.isNotEmpty)
              SizedBox(
                height: 38.h,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: addresses.length,
                  separatorBuilder: (_, _) => 8.horizontalSpace,
                  itemBuilder: (_, index) => _SavedPlaceChip(
                    address: addresses[index],
                    onTap: () => onAddressTap(addresses[index]),
                  ),
                ),
              ),
            ?footer,
          ],
        ),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 60.h,
        padding: EdgeInsetsDirectional.only(start: 16.w, end: 8.w, top: 2.h),
        decoration: BoxDecoration(
          color: AppColors.surfaceGrey,
          borderRadius: BorderRadius.circular(18.r),
        ),
        child: Row(
          spacing: 12.w,
          children: [
            CustomImage(image: IconAsset.homeSearch, ht: 19.w, wt: 19.w),
            Expanded(
              child: CommonText(
                string: AppString.whereTo.tr,
                fontSize: 16.sp,
                color: AppColors.woodsmoke,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              height: 40.h,
              padding: EdgeInsets.symmetric(horizontal: 13.w),
              decoration: BoxDecoration(
                color: AppColors.whiteColor,
                borderRadius: BorderRadius.circular(14.r),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.woodsmoke.withValues(alpha: .08),
                    offset: const Offset(0, 2),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 5.w,
                children: [
                  CustomImage(image: IconAsset.clock, ht: 15.w, wt: 15.w),
                  CommonText(
                    string: AppString.now.tr,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w500,
                    color: AppColors.woodsmoke,
                  ),
                  CustomImage(image: IconAsset.chevronDown, ht: 13.w, wt: 13.w),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SavedPlaceChip extends StatelessWidget {
  const _SavedPlaceChip({required this.address, required this.onTap});

  final AddressModel address;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w),
        decoration: BoxDecoration(
          color: AppColors.whiteColor,
          borderRadius: BorderRadius.circular(99.r),
          border: Border.all(color: AppColors.athensGray),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 7.w,
          children: [
            Container(
              height: 6.w,
              width: 6.w,
              decoration: BoxDecoration(
                color: AppColors.mainPrimaryColor,
                shape: BoxShape.circle,
              ),
            ),
            CommonText(
              string: address.name ?? '',
              fontSize: 13.sp,
              fontWeight: FontWeight.w500,
              color: AppColors.woodsmoke,
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 110.w),
              child: CommonText(
                string: address.address ?? '',
                fontSize: 11.5.sp,
                fontWeight: FontWeight.w300,
                color: AppColors.manatee,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reports its child's size after layout, so the map can pad for the sheet.
class MeasureSize extends SingleChildRenderObjectWidget {
  const MeasureSize({super.key, required this.onChange, super.child});

  final ValueChanged<Size> onChange;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureSize(onChange);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderMeasureSize renderObject,
  ) {
    renderObject.onChange = onChange;
  }
}

class _RenderMeasureSize extends RenderProxyBox {
  _RenderMeasureSize(this.onChange);

  ValueChanged<Size> onChange;
  Size? _oldSize;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _oldSize) return;
    _oldSize = size;
    WidgetsBinding.instance.addPostFrameCallback((_) => onChange(size));
  }
}
