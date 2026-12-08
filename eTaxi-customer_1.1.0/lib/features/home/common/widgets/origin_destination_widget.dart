import 'package:e_taxi/commons/widgets/dotted_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';

class OriginDestinationWidget extends StatelessWidget {
  const OriginDestinationWidget({
    this.controller,
    this.showTextField = false,
    this.onChange,
    this.customImage = false,
    required this.destination,
    required this.origin,
    this.showDotLine = true,
    this.onOriginTap,
    this.originHint = "",
    super.key,
  });

  final String origin;
  final bool customImage;
  final String destination;
  final bool showDotLine;

  final bool showTextField;
  final Function(String?)? onChange;
  final TextEditingController? controller;

  /// Makes the origin row tappable (e.g. to change the pickup).
  final VoidCallback? onOriginTap;

  /// Shown in place of an empty [origin].
  final String originHint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOriginTap,
          child: Row(
            children: [
              CustomImage(
                image: customImage ? IconAsset.originBw : IconAsset.originIcon,
              ),
              10.horizontalSpace,
              Expanded(
                child: CommonText(
                  string: origin.isEmpty ? originHint : origin,
                  fontSize: 14.sp,
                  color: origin.isEmpty ? AppColors.hintTextColor : null,
                  softWrap: true,
                ),
              ),
              if (onOriginTap != null)
                CustomImage(
                  image: IconAsset.arrowRightIcon,
                  ht: 18.w,
                  wt: 18.w,
                ),
            ],
          ),
        ),
        3.verticalSpace,
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            9.horizontalSpace,
            Container(
              height: 30,
              width: 2,
              color: AppColors.textFieldBorderColor,
            ),
            10.horizontalSpace,

            Expanded(
              child: SizedBox(
                height: 30,
                child: showDotLine ? const Center(child: DottedWidget()) : null,
              ),
            ),
          ],
        ),
        3.verticalSpace,

        Row(
          children: [
            CustomImage(
              image: customImage
                  ? IconAsset.destinationBw
                  : IconAsset.destinationIcon,
            ),
            10.horizontalSpace,
            Expanded(
              child: showTextField
                  ? SizedBox(
                      height: 30.h,
                      child: TextField(
                        controller: controller,
                        textAlign: TextAlign.start,
                        autofocus: true,
                        textAlignVertical: TextAlignVertical.center,
                        cursorColor: AppColors.mainPrimaryColor,
                        decoration: InputDecoration(
                          hintText: AppString.enterDestination.tr,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 1.w,
                            vertical: 0,
                          ),
                          isDense: true,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                        ),
                        onChanged: onChange,
                      ),
                    )
                  : CommonText(
                      string: destination == "" ? "Destination" : destination,
                      fontSize: 14.sp,
                      color: destination.isEmpty
                          ? AppColors.hintTextColor
                          : AppColors.titleTextColor,
                      softWrap: true,
                    ),
            ),
          ],
        ),
      ],
    );
  }
}
