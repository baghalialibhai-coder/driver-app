import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/features/home/common/widgets/progress_widget.dart';
import 'package:e_taxi/features/incentive/models/incentive_model.dart';

class IncentivDetailsScreen extends StatefulWidget {
  IncentivDetailsScreen({required this.data, super.key});

  final Incentive? data;

  @override
  State<IncentivDetailsScreen> createState() => _IncentivDetailsScreenState();
}

class _IncentivDetailsScreenState extends State<IncentivDetailsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(centerTitle: false, title: AppString.incentive.tr),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: AppColors.whiteColor,

                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: AppColors.textFieldBorderColor),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CommonText(
                          string: widget.data?.title ?? "",
                          fontWeight: FontWeight.w600,
                          fontSize: 18.sp,
                        ),
                        2.verticalSpace,
                        if ((widget.data?.description ?? '').isNotEmpty)
                          CommonText(
                            string: widget.data!.description!,
                            color: AppColors.textCaptionColor,
                            softWrap: true,
                          ),
                        8.verticalSpace,
                        CommonText(
                          string:
                              "Ends at ${Utils().convertFullTime(widget.data?.timeInfo ?? "")}",
                        ),
                      ],
                    ),
                  ),
                  10.horizontalSpace,
                  Container(
                    height: 72.w,
                    width: 72.w,
                    child: CustomCircularProgress(
                      stokevalue: 4,
                      size: 70.w,
                      title: "",
                      progressValue:
                          (widget.data?.progress?.percentage ?? 0) * 0.01,
                      customWidget: CommonText(
                        string: widget.data?.progress?.display ?? "",
                        color: AppColors.mainPrimaryColor,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            16.verticalSpace,

            ...(widget.data?.milestones ?? []).map((e) {
              return Container(
                margin: EdgeInsets.only(bottom: 16.h),
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 12.h),

                decoration: BoxDecoration(
                  color: AppColors.whiteColor,
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: AppColors.textFieldBorderColor),
                ),
                child: Row(
                  children: [
                    Container(
                      height: 40.h,
                      width: 40.h,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16.r),
                        color: AppColors.whiteGrey,
                      ),
                      alignment: Alignment.center,
                      child: CustomImage(
                        image: e.achieved == true
                            ? IconAsset.right
                            : ImagesAsset.drivingCar,
                        ht: 24.h,
                        wt: 24.h,
                        color: AppColors.blackColor,
                      ),
                    ),
                    16.horizontalSpace,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CommonText(
                            string: e.title ?? "",
                            fontWeight: FontWeight.w500,
                            fontSize: 16.sp,
                          ),
                          CommonText(
                            string: e.achieved == true
                                ? "Completed"
                                : "${e.title ?? ""}",
                            color: e.achieved == true
                                ? AppColors.successColor
                                : AppColors.errorColor,
                          ),
                        ],
                      ),
                    ),
                    16.horizontalSpace,
                    CommonText(
                      string: "+${Utils.formatCurrency("${e.reward}")}",
                      color: e.achieved == true
                          ? AppColors.successColor
                          : AppColors.hintTextColor,
                    ),
                  ],
                ),
              );
            }),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: AppColors.whiteColor,

                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: AppColors.textFieldBorderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CommonText(
                    string: AppString.incentiveGuidelines.tr,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                  ),
                  16.verticalSpace,
                  titleShow(
                    AppString.incentiveGuidelineCompletedRides.tr,
                  ),
                  16.verticalSpace,
                  titleShow(
                    AppString.incentiveGuidelineTimeSlots.tr,
                  ),
                  16.verticalSpace,
                  titleShow(
                    AppString.incentiveGuidelineEligibleZones.tr,
                  ),
                  16.verticalSpace,
                  titleShow(
                    AppString.incentiveGuidelineMilestones.tr,
                  ),
                  16.verticalSpace,
                ],
              ),
            ),
          ],
        ),
      ).paddingAll(16.w),
    );
  }

  Widget titleShow(String title) {
    return Row(
      children: [
        Container(
          height: 10.h,
          width: 10.h,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.mainPrimaryColor,
          ),
        ),
        8.horizontalSpace,
        Expanded(
          child: CommonText(
            string: title,
            softWrap: true,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
