import 'dart:convert';

import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/home_map/screens/home_screen.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/cacheNetworkImage.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/dialog.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  double userRating = 0.0;
  late final HomeController homeController;
  RxBool isPop = false.obs;
  bool _isSubmitting = false;

  String userComment = "";
  Map<String, dynamic> _pendingReview = {};

  @override
  void initState() {
    super.initState();

    homeController = Get.isRegistered<HomeController>()
        ? Get.find<HomeController>()
        : Get.put(HomeController());

    final raw = AppPreference.getString(AppPreference.pendingReviewData);
    if (raw.isNotEmpty) {
      try {
        _pendingReview = (jsonDecode(raw) as Map).cast<String, dynamic>();
      } catch (_) {
        _pendingReview = {};
      }
    }
  }

  String get _reviewCustomerName =>
      rideDataModel.value?.customer?.customerName ??
      (_pendingReview["customerName"]?.toString() ?? "");

  String get _reviewCustomerPhoto =>
      rideDataModel.value?.customerProfilePhoto ??
      (_pendingReview["customerPhoto"]?.toString() ?? "");

  String get _reviewTotalAmount {
    final fromModel = homeController.rideCompleteModel.value?.fare?.totalAmount;
    if (fromModel != null) return fromModel.toString();
    return _pendingReview["totalAmount"]?.toString() ?? "";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteColor,
      body: PopScope(
        canPop: isPop.value,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop == false) {
            final result = await AppDialog.commonDialog(
              barrierDismiss: false,
              childs: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  CommonText(
                    string: "E-Taxi",
                    fontWeight: FontWeight.w600,
                    fontSize: 26.sp,
                  ),
                  16.verticalSpace,
                  CommonText(
                    string: "Are you sure you want to back",
                    fontSize: 16.sp,
                    softWrap: true,
                  ),
                  24.verticalSpace,
                  CustomButton(
                    text: "NO",
                    onTap: () {
                      Get.back(result: false);
                    },
                  ),
                  16.verticalSpace,
                  CustomButton(
                    text: "Yes",
                    buttonColor: AppColors.transparent,
                    borderColor: AppColors.blackColor,
                    onTap: () {
                      Get.back(result: true);
                    },
                  ),
                ],
              ),
            );
            if (result) {
              isPop.value = true;
              homeController.isRideAvailable.value = -1;
              AppPreference.removeKey(AppPreference.pendingReviewData);
              homeController.prepareForNextRide();
              Navigation.replaceAll(Routes.homeScreen);
            }
          }
        },
        child: SafeArea(
          bottom: Utils().checkPlatForm,

          child: Column(
            children: [
              Container(
                width: double.maxFinite,
                alignment: Alignment.center,
                padding: EdgeInsets.all(16.w),
                color: AppColors.whiteColor,

                child: Container(
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: AppColors.successContainer,
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    children: [
                      CustomImage(image: IconAsset.paymentDone),
                      8.horizontalSpace,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CommonText(
                              string: AppString.paymentCollected.tr,
                              color: AppColors.successColor,
                              fontWeight: FontWeight.w600,
                            ),
                            CommonText(
                              string:
                                  "${Utils.formatCurrency(_reviewTotalAmount)} ${AppString.isSuccessFullyProcess.tr}",
                              color: AppColors.successColor,
                              fontSize: 12.sp,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              24.verticalSpace,
              Expanded(
                child: ColoredBox(
                  color: AppColors.whiteGrey,
                  child: SingleChildScrollView(
                    child: Container(
                      margin: EdgeInsets.only(
                        left: 16.w,
                        right: 16.w,
                        top: 24.w,
                      ),
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: AppColors.whiteColor,
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          CommonText(
                            string: AppString.rateYourRider.tr,
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w500,
                          ),
                          CommonText(
                            string:
                                "${AppString.tellUsHowRideWent.tr} ${_reviewCustomerName}",
                            color: AppColors.bodyText,
                          ),
                          8.verticalSpace,
                          NetworkImageWidget(
                            image: _reviewCustomerPhoto,
                            ht: 48.h,
                            wt: 48.h,
                            radius: 50.r,
                          ),
                          16.verticalSpace,

                          RatingBar.builder(
                            direction: Axis.horizontal,
                            glow: true,
                            allowHalfRating: false,
                            wrapAlignment: WrapAlignment.spaceBetween,
                            itemCount: 5,
                            initialRating: 0,
                            itemPadding: EdgeInsets.symmetric(horizontal: 8),
                            itemBuilder: (context, _) =>
                                Icon(Icons.star, color: AppColors.amberColor),
                            onRatingUpdate: (rating) {
                              userRating = rating;
                            },
                          ),

                          Divider(
                            color: AppColors.textFieldBorderColor,
                          ).paddingSymmetric(vertical: 4.h),
                          8.verticalSpace,
                          Obx(
                            () => Wrap(
                              runSpacing: 12.w,
                              spacing: 12.w,
                              children: [
                                electionWidget(
                                  title: ratingList[0],
                                  onTap: () {
                                    String data = ratingList[0];
                                    selectedString.contains(data)
                                        ? selectedString.remove(data)
                                        : selectedString.add(data);
                                  },
                                  isSelected: selectedString.contains(
                                    ratingList[0],
                                  ),
                                ),
                                electionWidget(
                                  title: ratingList[1],
                                  onTap: () {
                                    String data = ratingList[1];
                                    selectedString.contains(data)
                                        ? selectedString.remove(data)
                                        : selectedString.add(data);
                                  },
                                  isSelected: selectedString.contains(
                                    ratingList[1],
                                  ),
                                ),
                                electionWidget(
                                  title: ratingList[2],
                                  onTap: () {
                                    String data = ratingList[2];
                                    selectedString.contains(data)
                                        ? selectedString.remove(data)
                                        : selectedString.add(data);
                                  },
                                  isSelected: selectedString.contains(
                                    ratingList[2],
                                  ),
                                ),
                                electionWidget(
                                  title: ratingList[3],
                                  onTap: () {
                                    String data = ratingList[3];
                                    selectedString.contains(data)
                                        ? selectedString.remove(data)
                                        : selectedString.add(data);
                                  },
                                  isSelected: selectedString.contains(
                                    ratingList[3],
                                  ),
                                ),
                                electionWidget(
                                  title: ratingList[4],
                                  onTap: () {
                                    String data = ratingList[4];
                                    selectedString.contains(data)
                                        ? selectedString.remove(data)
                                        : selectedString.add(data);
                                  },
                                  isSelected: selectedString.contains(
                                    ratingList[4],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Divider(
                            color: AppColors.textFieldBorderColor,
                          ).paddingSymmetric(vertical: 8.h),
                          Align(
                            alignment: AlignmentDirectional.topStart,
                            child: CommonText(
                              string: AppString.additionComment.tr,
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w500,
                              color: AppColors.blackColor,
                            ),
                          ),
                          4.verticalSpace,
                          CustomTextField(
                            textfielHeight: 120.h,

                            controller: TextEditingController(),

                            maxLine: 6,
                            minLine: 5,
                            hintText: AppString.shareYourExperiance.tr,
                            onChanged: (v) {
                              userComment = v;
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: CustomButton(
          text: AppString.submit.tr,
          onTap: () async {
            if (_isSubmitting) return;

            if (userRating == 0.0) {
              AppDialog.commonDialog(
                childs: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CommonText(
                      string: AppString.rateYourDriver.tr,
                      fontSize: 22.sp,
                      fontWeight: FontWeight.w500,
                    ),
                    16.verticalSpace,
                    CommonText(
                      string: AppString.pleaseRateYourRideExperience.tr,
                      softWrap: true,
                      textAlign: TextAlign.center,
                    ),
                    22.verticalSpace,

                    CustomButton(
                      text: AppString.goAhead.tr,
                      buttonColor: AppColors.transparent,
                      borderColor: AppColors.mainPrimaryColor,
                      onTap: () {
                        Navigation.pop();
                        AppPreference.removeKey(AppPreference.pendingReviewData);
                        Navigation.pushNamed(Routes.tripConfirmationScreen);
                      },
                    ),
                    16.verticalSpace,
                    CustomButton(
                      text: AppString.giveRating.tr,
                      onTap: () {
                        Navigation.pop();
                      },
                    ),
                  ],
                ),
              );

              return;
            }

            String comment =
                selectedString.map((e) => e.tr).join(", ");

            if (userComment.isNotEmpty) {
              comment = "$comment $userComment";
            }

            final fromController = homeController.activeBookingId().trim();
            final fromPending = _pendingReview["bookingId"]?.toString().trim() ?? "";
            final bookingId = int.tryParse(fromController) ??
                int.tryParse(fromPending) ??
                0;
            if (bookingId == 0) {
              AppSnackBar.showErrorSnackBar(
                message: AppString.tryAgainLater.tr,
                isError: true,
              );
              return;
            }

            setState(() => _isSubmitting = true);
            try {
              await homeController.driverReviewAdd(
                bookingId: bookingId,
                rating: userRating,
                comment: comment,
              );
            } finally {
              if (mounted) setState(() => _isSubmitting = false);
            }
          },
        ).paddingOnly(left: 16.w, right: 16.w, bottom: 24.h),
      ),
    );
  }

  RxList<String> selectedString = <String>[AppString.reviewOnTime].obs;

  Widget electionWidget({
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(8.w),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryContainer : AppColors.whiteColor,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: AppColors.textFieldBorderColor),
        ),
        child: CommonText(string: title.tr),
      ),
    );
  }

  List<String> ratingList = [
    AppString.reviewOnTime,
    AppString.reviewUnclean,
    AppString.reviewPaidIncorrectly,
    AppString.reviewRudeOrAbusive,
    AppString.reviewFriendlyNature,
  ];
}
