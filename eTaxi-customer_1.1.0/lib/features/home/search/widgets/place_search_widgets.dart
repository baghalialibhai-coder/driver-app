import 'package:dotted_line/dotted_line.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/features/home/common/widgets/ride_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// Place search header: back button, title and an optional trailing widget
/// (the booking-for chip).
class PlaceSearchHeader extends StatelessWidget {
  const PlaceSearchHeader({
    super.key,
    required this.title,
    required this.onBack,
    this.trailing,
  });

  final String title;
  final VoidCallback onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 6.h, 20.w, 14.h),
      child: Row(
        spacing: 12.w,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onBack,
            child: Container(
              height: 40.w,
              width: 40.w,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.surfaceGrey,
                borderRadius: BorderRadius.circular(14.r),
              ),
              child: CustomImage(image: IconAsset.back, ht: 19.w, wt: 19.w),
            ),
          ),
          Expanded(
            child: CommonText(
              string: title,
              fontSize: 19.sp,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.38,
              color: AppColors.woodsmoke,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Grey rounded card that holds the search inputs.
class PlaceSearchCard extends StatelessWidget {
  const PlaceSearchCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 20.w),
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.surfaceGrey,
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: child,
    );
  }
}

/// Grey card with the pickup row and the destination text field, joined by
/// a dashed route rail.
class RouteInputCard extends StatelessWidget {
  const RouteInputCard({
    super.key,
    required this.origin,
    required this.originHint,
    required this.onOriginTap,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmitted,
  });

  final String origin;
  final String originHint;
  final VoidCallback onOriginTap;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  static double get _fieldGap => 8.h;

  @override
  Widget build(BuildContext context) {
    return PlaceSearchCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12.w,
        children: [
          SizedBox(
            width: 16.w,
            height: PlaceSearchField.height * 2 + _fieldGap,
            child: _RouteRail(),
          ),
          Expanded(
            child: Column(
              spacing: _fieldGap,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onOriginTap,
                  child: _InputBox(
                    child: CommonText(
                      string: origin.isEmpty ? originHint : origin,
                      fontSize: 14.5.sp,
                      fontWeight: FontWeight.w500,
                      color: origin.isEmpty
                          ? AppColors.boulder
                          : AppColors.woodsmoke,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                PlaceSearchField(
                  controller: controller,
                  focusNode: focusNode,
                  hintText: AppString.enterDestination.tr,
                  onChanged: onChanged,
                  onSubmitted: onSubmitted,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// White search text field that gets a primary outline while focused.
class PlaceSearchField extends StatelessWidget {
  const PlaceSearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  static double get height => 40.h;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: focusNode,
      builder: (context, child) =>
          _InputBox(focused: focusNode.hasFocus, child: child!),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: true,
        textInputAction: TextInputAction.search,
        cursorColor: AppColors.mainPrimaryColor,
        style: _inputStyle(AppColors.woodsmoke),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: _inputStyle(AppColors.boulder),
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 2.w),
          border: InputBorder.none,
        ),
        onChanged: onChanged,
        onSubmitted: onSubmitted,
      ),
    );
  }

  TextStyle _inputStyle(Color color) => TextStyle(
    fontSize: 14.5.sp,
    fontWeight: FontWeight.w500,
    color: color,
    fontFamily: Constants.fontFamily,
  );
}

class _InputBox extends StatelessWidget {
  const _InputBox({required this.child, this.focused = false});

  final Widget child;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: PlaceSearchField.height,
      width: double.infinity,
      alignment: AlignmentDirectional.centerStart,
      padding: EdgeInsets.symmetric(horizontal: 13.w),
      decoration: BoxDecoration(
        color: AppColors.whiteColor,
        borderRadius: BorderRadius.circular(12.r),
        border: focused
            ? Border.all(
                color: AppColors.mainPrimaryColor,
                width: 1.5,
                strokeAlign: BorderSide.strokeAlignOutside,
              )
            : null,
      ),
      child: child,
    );
  }
}

/// Pickup square, dashed line, destination dot.
class _RouteRail extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: 15.h),
      child: Column(
        children: [
          const PlaceSquareMarker(color: AppColors.woodsmoke),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 5.h),
              child: DottedLine(
                direction: Axis.vertical,
                lineLength: double.infinity,
                lineThickness: 2,
                dashLength: 4,
                dashGapLength: 3,
                dashColor: AppColors.ghost,
              ),
            ),
          ),
          Container(
            height: 11.w,
            width: 11.w,
            decoration: BoxDecoration(
              color: AppColors.mainPrimaryColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.mainPrimaryColor.withValues(alpha: .2),
                  spreadRadius: 3,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Small uppercase caption above a list section ("RECENT & SAVED").
class PlaceSectionLabel extends StatelessWidget {
  const PlaceSectionLabel({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 18.h, 20.w, 8.h),
      child: CommonText(
        string: text.toUpperCase(),
        fontSize: 10.5.sp,
        fontWeight: FontWeight.w500,
        letterSpacing: 1.26,
        color: AppColors.manatee,
      ),
    );
  }
}

/// One saved place or search suggestion.
class PlaceListTile extends StatelessWidget {
  const PlaceListTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.distance,
  });

  final String icon;
  final String title;
  final String subtitle;
  final String? distance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 12.w),
      child: Material(
        color: AppColors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14.r),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 10.h),
            child: Row(
              spacing: 13.w,
              children: [
                Container(
                  height: 38.w,
                  width: 38.w,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceGrey,
                    borderRadius: BorderRadius.circular(13.r),
                  ),
                  child: CustomImage(image: icon, ht: 18.w, wt: 18.w),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3.h,
                    children: [
                      CommonText(
                        string: title,
                        fontSize: 14.5.sp,
                        fontWeight: FontWeight.w500,
                        color: AppColors.woodsmoke,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (subtitle.isNotEmpty)
                        CommonText(
                          string: subtitle,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w300,
                          color: AppColors.manatee,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                if (distance != null)
                  CommonText(
                    string: distance!,
                    fontSize: 11.5.sp,
                    color: AppColors.manatee,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
