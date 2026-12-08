import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';

class CustomTextField extends StatefulWidget {
  final bool readOnly;
  final TextEditingController controller;
  final int maxLine;
  final int minLine;
  final Function(String)? onChanged;
  final Function(String?)? onSaved;
  final TextInputType keyboardType;
  final int? maxLength;
  final double? radius;
  final bool enabled;
  final FocusNode? focusNode;
  final String? hintText;
  final TextAlign? textAlign;
  final Color? fillColor;
  final VoidCallback? onTap;
  final Color? enableColor;
  final Color? focusedColor;
  final Color? cursorColor;
  final EdgeInsetsGeometry? contentPadding;
  final Widget? prefixWidget;
  final Widget? suffixWidget;
  final String? title;
  final String? prefixIcon;
  final String? suffixIcon;
  final bool isPasswordField;
  final bool titleblack;
  final Widget? titlestarWidget;
  final TextInputAction textInputAction;
  final Function(PointerDownEvent event)? onOutTap;
  final bool showSend;
  final List<TextInputFormatter>? textinputformate;
  final TextStyle? hintTextStyle;
  final VoidCallback? onSendTap;
  final double? textfielHeight;
  final bool autoFocus;
  final TextAlignVertical? textAlignVertical;

  const CustomTextField({
    super.key,
    this.onChanged,
    this.autoFocus = false,
    this.maxLine = 1,
    this.minLine = 1,
    this.maxLength,
    this.radius,
    this.fillColor,
    this.enabled = true,
    this.keyboardType = TextInputType.text,
    this.onSaved,
    this.focusNode,
    this.hintText,
    this.textAlign,
    this.onTap,
    this.enableColor,
    this.focusedColor,
    this.cursorColor,
    required this.controller,
    this.contentPadding,
    this.prefixWidget,
    this.suffixWidget,
    this.prefixIcon,
    this.suffixIcon,
    this.title,
    this.textfielHeight,
    this.readOnly = false,
    this.isPasswordField = false,
    this.titlestarWidget,
    this.titleblack = false,
    this.onOutTap,
    this.textInputAction = TextInputAction.done,

    this.textinputformate,
    this.showSend = false,
    this.hintTextStyle,
    this.onSendTap,
    this.textAlignVertical,
  });

  @override
  State<CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<CustomTextField> {
  final ValueNotifier<bool> _isObscure = ValueNotifier(true);

  @override
  void dispose() {
    _isObscure.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.title?.isNotEmpty ?? false)
          Row(
            children: [
              CommonText(
                string: widget.title ?? "",
                fontSize: 12.sp,
                color: widget.titleblack
                    ? AppColors.titleTextColor
                    : AppColors.titleTextColor,
                fontWeight: FontWeight.w500,
              ),
              widget.titlestarWidget ?? const SizedBox.shrink(),
            ],
          ).paddingOnly(bottom: 4.h),
        Material(
          borderRadius: BorderRadius.circular(widget.radius ?? 6.r),
          child: ValueListenableBuilder(
            valueListenable: _isObscure,
            builder: (context, bool isObscure, _) {
              if (!widget.isPasswordField) {
                isObscure = false;
              }
              return SizedBox(
                height: widget.textfielHeight ?? 56.h,
                child: IntrinsicHeight(
                  child: TextFormField(
                    textAlignVertical: widget.textAlignVertical,
                    readOnly: widget.readOnly,
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 15.sp,
                      color: AppColors.titleTextColor,
                    ),
                    autofocus: widget.autoFocus,
                    onTap: widget.onTap,
                    obscureText: widget.isPasswordField
                        ? _isObscure.value
                        : false,
                    obscuringCharacter: '*',
                    onChanged: widget.onChanged,
                    controller: widget.controller,
                    maxLines: widget.maxLine,
                    minLines: widget.minLine,
                    maxLength: widget.maxLength,
                    keyboardType: widget.keyboardType,
                    focusNode: widget.focusNode,
                    cursorColor: widget.cursorColor ?? AppColors.mainPrimaryColor,
                    textAlign: widget.textAlign ?? TextAlign.start,
                    enabled: widget.enabled,
                    onFieldSubmitted: widget.onSaved,
                    textInputAction: widget.textInputAction,
                    inputFormatters: widget.textinputformate,

                    decoration: InputDecoration(
                      prefix: widget.prefixWidget,
                      contentPadding:
                          widget.contentPadding ??
                          EdgeInsets.symmetric(
                            vertical: 18.h,
                            horizontal: 12.w,
                          ),
                      isDense: true,
                      counterText: "",
                      prefixIcon: (widget.prefixIcon?.isNotEmpty ?? false)
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SvgPicture.asset(
                                  widget.prefixIcon ?? "",
                                  height: 24.h,
                                  width: 24.h,
                                ).paddingOnly(left: 12.w, right: 7.w),
                                Container(
                                  color: AppColors.hintTextColor,
                                  width: 1,
                                  height: 18.h,
                                ).paddingSymmetric(vertical: 14.h),
                              ],
                            )
                          : null,
                      suffixIcon:
                          widget.suffixWidget ??
                          (widget.isPasswordField
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    GestureDetector(
                                      onTap: () {
                                        _isObscure.value = !isObscure;
                                      },
                                      child: Icon(
                                        _isObscure.value
                                            ? CupertinoIcons.eye
                                            : CupertinoIcons.eye_slash,
                                        size: 24.h,
                                      ),
                                    ).paddingOnly(right: 12.w),
                                  ],
                                )
                              : ((widget.suffixIcon?.isNotEmpty ?? false)
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          CustomImage(
                                            image: widget.suffixIcon ?? "",
                                            ht: 40.h,
                                            wt: 40.h,
                                          ).paddingOnly(
                                            left: 10.w,
                                            right: 12.w,
                                          ),
                                        ],
                                      )
                                    : null)),
                      hintText: widget.hintText,
                      hintStyle:
                          widget.hintTextStyle ??
                          TextStyle(
                            color: AppColors.hintTextColor,
                            fontWeight: FontWeight.w500,
                            fontSize: 15.sp,
                          ),
                      filled: true,
                      fillColor: widget.fillColor ?? AppColors.whiteColor,
                      disabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.all(
                          Radius.circular(widget.radius ?? 6.r),
                        ),
                        borderSide: BorderSide(
                          color: AppColors.textFieldBorderColor,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.all(
                          Radius.circular(widget.radius ?? 6.r),
                        ),
                        borderSide: BorderSide(
                          color:
                              widget.enableColor ??
                              AppColors.textFieldBorderColor,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.all(
                          Radius.circular(widget.radius ?? 6.r),
                        ),
                        borderSide: BorderSide(
                          color:
                              widget.focusedColor ??
                              AppColors.textFieldBorderColor,
                        ),
                      ),
                    ),
                    onTapOutside: widget.onOutTap,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
