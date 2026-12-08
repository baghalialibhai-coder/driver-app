import 'package:e_taxi/commons/widgets/common_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/custom_loading_widget.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';

class CustomButton extends StatelessWidget {
  final double? height;
  final VoidCallback? onTap;
  final double? width;
  final double? fontSize;
  final FontWeight? fontWeight;
  final String? text;
  final Color? buttonColor;
  final Color? disableButtonColor;
  final Color? buttonBorderColor;
  final Color? textColor;
  final Color? disableTextColor;
  final bool isDisabled;
  final bool isLoader;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final Color? borderColor;
  final Widget? prefixIconWidget;
  final bool? sufixIconWidget;

  const CustomButton({
    super.key,
    this.height,
    this.width,
    this.text,
    this.buttonBorderColor,
    this.buttonColor,
    this.fontWeight,
    this.fontSize,
    this.textColor,
    this.onTap,
    this.margin,
    this.padding,
    this.borderColor,
    this.isDisabled = false,
    this.isLoader = false,
    this.disableButtonColor,
    this.disableTextColor,
    this.borderRadius,
    this.prefixIconWidget,
    this.sufixIconWidget,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: (isLoader || isDisabled) ? null : onTap,
      child: Container(
        height: height ?? 56.h,
        width: width,
        margin: margin,
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: borderRadius ?? BorderRadius.circular(8.r),
          color: (isDisabled)
              ? (disableButtonColor ?? AppColors.mainPrimaryColor)
              : (buttonColor ?? AppColors.mainPrimaryColor),
          border: Border.all(
            width: 1,
            color: borderColor ?? AppColors.transparent,
          ),
        ),
        child: Center(
          child: isLoader
              ? CustomLoadingWidget(color: AppColors.whiteColor, size: 22.h)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: prefixIconWidget != null
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.end,
                  children: [
                    if (prefixIconWidget != null)
                      prefixIconWidget ?? const SizedBox.shrink(),
                    Text(
                      text ?? "",
                      style: TextStyle(
                        fontSize: fontSize ?? 16.sp,
                        fontWeight: fontWeight ?? FontWeight.w500,
                        color: (isDisabled)
                            ? disableTextColor ??
                                  AppColors.textSecondaryColor
                            : textColor ?? AppColors.titleTextColor,
                      ),
                    ),
                    if (sufixIconWidget ?? false)
                      Padding(
                        padding: EdgeInsets.only(left: 10.w),
                        child: CustomWidget.iconChange(
                          child: CustomImage(
                            image: IconAsset.arrowRight,
                            ht: 24.w,
                            wt: 24.w,
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
