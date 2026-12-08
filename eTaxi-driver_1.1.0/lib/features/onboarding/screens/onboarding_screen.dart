import 'package:e_taxi/features/onboarding/controller/onboarding_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = Get.find<OnBoardingController>();

  List imageList = [
    ImagesAsset.onboard1,
    ImagesAsset.onboard2,
    ImagesAsset.onboard3,
  ];
  List titleList = [AppString.onboard1, AppString.onboard2, AppString.onboard3];

  List subTitleList = [
    AppString.onBoarSub1,
    AppString.onBoarSub2,
    AppString.onBoarSub3,
  ];

  void setOnboarding() async {
    AppPreference.setBoolean(AppPreference.onboardingDone, value: true);
    Navigation.replace(Routes.registerScreen);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteGrey,
      body: SafeArea(
        bottom: Utils().checkPlatForm,

        child: Padding(
          padding: EdgeInsetsGeometry.symmetric(horizontal: 16.w),
          child: Stack(
            children: [
              PageView.builder(
                itemCount: 3,
                controller: _controller.pageController,
                onPageChanged: (value) {
                  _controller.pageIndex.value = value;
                },
                itemBuilder: (context, index) {
                  return Obx(
                    () => Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Spacer(),
                        CustomImage(
                          image: imageList[_controller.pageIndex.value],
                        ),
                        32.verticalSpace,
                        CommonText(
                          string: titleList[_controller.pageIndex.value]
                              .toString()
                              .tr,
                          fontWeight: FontWeight.w500,
                          fontSize: 22.sp,
                        ),
                        12.verticalSpace,
                        CommonText(
                          string: subTitleList[_controller.pageIndex.value]
                              .toString()
                              .tr,
                          softWrap: true,
                          textAlign: TextAlign.center,
                          fontWeight: FontWeight.w500,
                          fontSize: 14.sp,
                          color: AppColors.bodyText,
                        ),

                        16.verticalSpace,
                        Obx(
                          () => Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(3, (index) {
                              return AnimatedContainer(
                                duration: Duration(milliseconds: 130),
                                margin: EdgeInsets.only(right: 4),
                                height: _controller.pageIndex.value == index
                                    ? 8.w
                                    : 4.w,
                                width: _controller.pageIndex.value == index
                                    ? 8.w
                                    : 4.w,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _controller.pageIndex.value == index
                                      ? AppColors.mainPrimaryColor
                                      : AppColors.hintTextColor,
                                ),
                              );
                            }),
                          ),
                        ),

                        Spacer(),
                      ],
                    ),
                  );
                },
              ),
              Positioned(
                bottom: 24.h,
                left: 0,
                right: 0,
                child: Center(
                  child: Obx(
                    () => CustomButton(
                      text: _controller.pageIndex.value == 2
                          ? AppString.getStart.tr
                          : AppString.continueString.tr,
                      sufixIconWidget: _controller.pageIndex.value == 2
                          ? false
                          : true,
                      onTap: () {
                        if (_controller.pageIndex.value < 2) {
                          _controller.pageIndex.value++;
                          _controller.pageController.animateToPage(
                            _controller.pageIndex.value,
                            duration: Duration(milliseconds: 200),
                            curve: Curves.bounceInOut,
                          );
                        } else {
                          setOnboarding();
                        }
                      },
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: GestureDetector(
                  onTap: () {
                    setOnboarding();
                  },
                  behavior: HitTestBehavior.translucent,
                  child: Container(
                    height: 56.h,
                    child: Align(
                      alignment: AlignmentGeometry.centerRight,
                      child: Obx(
                        () => _controller.pageIndex.value == 2
                            ? SizedBox.shrink()
                            : CommonText(
                                string: AppString.skip.tr,
                                color: AppColors.mainPrimaryColor,
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w500,
                              ),
                      ),
                    ),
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
