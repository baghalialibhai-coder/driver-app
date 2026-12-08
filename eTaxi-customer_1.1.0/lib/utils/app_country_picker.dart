import 'package:country_pickers/country.dart';
import 'package:country_pickers/country_pickers.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';

import '../commons/widgets/custome_img.dart';

/// Bordered 56px phone input: a country flag picker followed by a digits-only
/// number field. [country] is observed, so the flag updates once
/// [onCountryPicked] stores the new country.
class PhoneNumberField extends StatelessWidget {
  const PhoneNumberField({
    super.key,
    required this.controller,
    required this.country,
    required this.onCountryPicked,
    this.fillColor,
  });

  final TextEditingController controller;
  final Rx<Country> country;
  final ValueChanged<Country> onCountryPicked;
  final Color? fillColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56.h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(6.r)),
        border: Border.all(color: AppColors.textFieldBorderColor),
        color: fillColor,
      ),
      child: Row(
        children: [
          Obx(
            () => _CountryPickerField(
              country: country.value,
              onPicked: onCountryPicked,
            ).paddingOnly(right: 10.w),
          ),
          Expanded(
            child: TextFormField(
              cursorColor: AppColors.mainPrimaryColor,
              controller: controller,
              style: TextStyle(
                fontSize: 14.sp,
                color: AppColors.textPrimaryColor,
              ),
              decoration: InputDecoration(
                contentPadding: EdgeInsets.symmetric(vertical: 18.h),
                hintStyle: TextStyle(
                  color: AppColors.hintTextColor,
                  fontSize: 14.sp,
                ),
                hintText: "9988776655",
                border: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CountryPickerField extends StatelessWidget {
  const _CountryPickerField({required this.country, required this.onPicked});

  final Country country;
  final ValueChanged<Country> onPicked;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _openCountryPickerDialog(context),
      child: Padding(
        padding: EdgeInsets.only(left: 20.w),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: CountryPickerUtils.getDefaultFlagImage(country),
            ),
            4.horizontalSpace,
            CustomImage(image: IconAsset.arrowDownIcon, ht: 16.w, wt: 16.w),
            12.horizontalSpace,
            Container(
              width: 2,
              height: 15,
              color: AppColors.textFieldBorderColor,
            ),
          ],
        ),
      ),
    );
  }

  void _openCountryPickerDialog(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => CountryPickerDialog(
      titlePadding: const EdgeInsets.all(6.0),
      searchCursorColor: AppColors.textPrimaryColor,
      searchInputDecoration: InputDecoration(
        fillColor: AppColors.whiteColor,
        filled: true,
        disabledBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
          borderSide: BorderSide(color: AppColors.whiteColor),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
          borderSide: BorderSide(color: AppColors.whiteColor),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
          borderSide: BorderSide(color: AppColors.whiteColor),
        ),
        hintText: AppString.searchCountry.tr,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      isSearchable: true,
      title: Padding(
        padding: const EdgeInsets.only(bottom: 8.0),
        child: Text(
          AppString.selectCountry.tr,
          style: TextStyle(
            color: AppColors.textPrimaryColor,
            fontStyle: FontStyle.normal,
            fontWeight: FontWeight.w500,
            fontSize: 14.sp,
          ),
        ),
      ),
      onValuePicked: onPicked,
      itemBuilder: _buildDialogItem,
    ),
  );

  Widget _buildDialogItem(Country country) => Row(
    children: <Widget>[
      CountryPickerUtils.getDefaultFlagImage(country),
      const SizedBox(width: 8.0),
      Text(
        "+${country.phoneCode}",
        style: TextStyle(
          color: AppColors.textPrimaryColor,
          fontStyle: FontStyle.normal,
          fontWeight: FontWeight.w500,
          fontSize: 12.sp,
        ),
      ),
      const SizedBox(width: 10.0),
      Flexible(
        child: Text(
          country.name,
          style: TextStyle(
            color: AppColors.textPrimaryColor,
            fontStyle: FontStyle.normal,
            fontWeight: FontWeight.w500,
            fontSize: 12.sp,
          ),
        ),
      ),
    ],
  );
}
