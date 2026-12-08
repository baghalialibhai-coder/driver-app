import 'package:e_taxi/features/splash/controller/settings_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/commons/widgets/cachenetworkimage.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';

class LanguageScreen extends StatefulWidget {
  const LanguageScreen({super.key});

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  late final SettingsController settingsController;

  @override
  void initState() {
    super.initState();
    settingsController = SettingsController.to;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      settingsController.fetchAndApply();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteGrey,
      appBar: CustomAppBar(title: AppString.language.tr, centerTitle: false),
      body: SafeArea(
        bottom: Utils().checkPlatForm,
        child: Padding(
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
                  final languages = settingsController.languages;
                  final selectedCode =
                      settingsController.selectedLanguageCode.value;

                  if (languages.isEmpty &&
                      settingsController.isLoadingLanguages.value) {
                    return const SizedBox.shrink();
                  }

                  return ListView.separated(
                    itemBuilder: (context, index) {
                      final language = languages[index];
                      final isSelected = language.code == selectedCode;
                      return commonWidget(
                        title: language.displayTitle,
                        subTitle: language.displaySubtitle,
                        imageUrl: language.imageUrl,
                        fallbackAsset: ImagesAsset.flagPlaceholder,
                        isSelected: isSelected,
                        onTap: () async {
                          await settingsController.changeLanguage(language);
                          if (mounted) setState(() {});
                        },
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
      ),
    );
  }

  Widget commonWidget({
    required String title,
    required String subTitle,
    required String imageUrl,
    required String fallbackAsset,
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
            _buildFlag(imageUrl: imageUrl, fallbackAsset: fallbackAsset),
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
          ],
        ),
      ),
    );
  }

  Widget _buildFlag({
    required String imageUrl,
    required String fallbackAsset,
  }) {
    if (imageUrl.trim().isNotEmpty) {
      return NetworkImageWidget(
        image: imageUrl,
        ht: 36.h,
        wt: 61.w,
        errorWidget: CustomImage(image: fallbackAsset, ht: 36.h, wt: 61.w),
      );
    }
    return CustomImage(image: fallbackAsset, ht: 36.h, wt: 61.w);
  }
}
