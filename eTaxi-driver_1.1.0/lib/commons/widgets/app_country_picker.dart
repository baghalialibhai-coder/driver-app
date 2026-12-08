import 'dart:developer';

import 'package:country_pickers/country.dart';
import 'package:country_pickers/country_pickers.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/features/auth/controller/auth_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';

import 'custome_img.dart';

/// Thin wrapper around [CountryPickerWidget1] that wires the picked
/// country straight into [AuthController], so callers that don't need a
/// custom callback can omit `onTap`.
class CountryPickerWidget extends StatelessWidget {
  CountryPickerWidget({
    super.key,
    required this.phoneController,
    required this.country,
  });

  final TextEditingController phoneController;
  final Country country;
  final AuthController _authController = Get.find();

  @override
  Widget build(BuildContext context) {
    return CountryPickerWidget1(
      phoneController: phoneController,
      country: country,
      onTap: (dynamic value) {
        final Country pickedCountry = value as Country;
        _authController.countryCode("+${pickedCountry.phoneCode}");
        _authController.selectedDialogCountry.value =
            CountryPickerUtils.getCountryByPhoneCode(pickedCountry.phoneCode);
        log("selectedDialogCountry ${pickedCountry.phoneCode}");
      },
    );
  }
}

class CountryPickerWidget1 extends StatelessWidget {
  CountryPickerWidget1({
    super.key,
    required this.phoneController,
    required this.country,
    required this.onTap,
    this.padding,
  });

  final TextEditingController phoneController;
  final Country country;
  final double? padding;

  final Function(dynamic) onTap;

  @override
  Widget build(BuildContext context) {
    return getTextFieldPrefix(context);
  }

  Widget getTextFieldPrefix(BuildContext context) {
    return InkWell(
      onTap: () async {
        _openCountryPickerDialog(context);
      },
      child: Padding(
        padding: EdgeInsets.only(left: padding ?? 20.w),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: CountryPickerUtils.getDefaultFlagImage(country),
            ),
            4.horizontalSpace,
            CustomImage(image: IconAsset.arrowDown, ht: 16.w, wt: 16.w),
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
      onValuePicked: (Country country) {
        phoneController.text = "+${country.phoneCode}";
        onTap(country);
        log("selectedDialogCountry ${country.phoneCode}");
      },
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
