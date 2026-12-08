import 'package:e_taxi/features/splash/controller/settings_controller.dart';
import 'package:e_taxi/features/splash/models/settings_model.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/cacheNetworkImage.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';

class LanguageScreen extends StatefulWidget {
  const LanguageScreen({super.key});

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  late final SettingsController _settingsController;

  @override
  void initState() {
    super.initState();
    _settingsController = SettingsController.to;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_settingsController.languages.isEmpty) {
        _settingsController.fetchAndApply();
      } else {
        final saved = _settingsController.selectedLanguageCode.value;
        if (saved.isEmpty) {
          _settingsController.fetchAndApply();
        }
      }
    });
  }

  Future<void> _onLanguageTap(LanguageModel language) async {
    await _settingsController.changeLanguage(language);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteGrey,
      appBar: CustomAppBar(title: AppString.language.tr, centerTitle: false),
      body: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CommonText(
              string: AppString.welcome.tr,
              fontSize: 16.sp,
              fontWeight: FontWeight.w500,
            ),
            CommonText(string: AppString.pleaseSelectLang.tr),
            16.verticalSpace,
            Expanded(
              child: Obx(() {
                if (_settingsController.loading.value &&
                    _settingsController.languages.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                final languages = _settingsController.languages;
                if (languages.isEmpty) {
                  return Center(
                    child: CommonText(string: AppString.pleaseSelectLang.tr),
                  );
                }

                return ListView.separated(
                  itemBuilder: (context, index) {
                    final language = languages[index];
                    final isSelected =
                        _settingsController.selectedLanguageCode.value
                            .toLowerCase() ==
                        language.code.toLowerCase();

                    return commonWidget(
                      title: language.displayName,
                      subTitle: language.nativeName,
                      imageUrl: language.imageUrl,
                      fallbackIcon: ImagesAsset.flagPlaceholder,
                      isSelected: isSelected,
                      onTap: () => _onLanguageTap(language),
                    );
                  },
                  separatorBuilder: (context, index) => 12.verticalSpace,
                  itemCount: languages.length,
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget commonWidget({
    required String title,
    required String subTitle,
    required String imageUrl,
    required String fallbackIcon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.translucent,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 12.w),
        decoration: BoxDecoration(
          color: AppColors.whiteColor,
          borderRadius: BorderRadius.circular(4.r),
          border: Border.all(
            color: isSelected
                ? AppColors.mainPrimaryColor
                : AppColors.textFieldBorderColor,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            imageUrl.trim().isNotEmpty
                ? NetworkImageWidget(
                    image: imageUrl,
                    ht: 36.h,
                    wt: 61.w,
                    radius: 4.r,
                    errorImage: fallbackIcon,
                  )
                : CustomImage(image: fallbackIcon, ht: 36.h, wt: 61.w),
            8.horizontalSpace,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CommonText(
                    string: title,
                    fontWeight: FontWeight.w500,
                    fontSize: 14.sp,
                  ),
                  4.verticalSpace,
                  CommonText(
                    string: subTitle,
                    fontWeight: FontWeight.w500,
                    color: AppColors.hintTextColor,
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(
                Icons.check_circle,
                color: AppColors.mainPrimaryColor,
                size: 20.sp,
              ),
          ],
        ),
      ),
    );
  }
}
