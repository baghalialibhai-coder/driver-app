import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/common/models/socket_data_model.dart';
import 'package:e_taxi/features/home/common/widgets/app_dialog.dart';
import 'package:e_taxi/features/home/common/widgets/ride_widgets.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';

/// Receipt & rating shown when the trip ends: amount paid, fare breakdown,
/// star rating for the driver and an optional comment.
class RateDriverScreen extends StatefulWidget {
  const RateDriverScreen({super.key});

  @override
  State<RateDriverScreen> createState() => _RateDriverScreenState();
}

class _RateDriverScreenState extends State<RateDriverScreen> {
  final RxInt userRating = 0.obs;

  final TextEditingController commentController = TextEditingController();

  HomeController get homeController => Get.find<HomeController>();

  @override
  void dispose() {
    commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteColor,
      body: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) {
            return;
          }
          Navigation.popUntilRoute(Routes.dashboardScreen);
        },
        child: SafeArea(
          bottom: Utils().checkPlatForm,
          child: Obx(() {
            final data = riderBookingModel.value?.data;
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20.w, 14.h, 20.w, 16.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ReceiptHeader(
                    amount: Utils.formatCurrency(resolveTotalAmount(data)),
                    summary: _tripSummary(data),
                  ),
                  30.verticalSpace,
                  _FareCard(data: data),
                  20.verticalSpace,
                  _ratingSection(data?.driver?.name ?? ""),
                  24.verticalSpace,
                  PrimaryGlowButton(
                    label: AppString.submit.tr,
                    onTap: _onSubmit,
                    height: 54.h,
                    radius: 17.r,
                    fontSize: 15.5.sp,
                    shadowOffsetY: 16,
                    shadowBlur: 32,
                    shadowSpread: -14,
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }

  /// "18 min · 7.4 km · Paid with Cash", from the finished trip when known.
  String _tripSummary(SocketDataModel? data) {
    final booking = data?.booking;
    final duration = Utils.firstNonEmpty([
      data?.invoice?.tripDetails?.duration,
      data?.tripDetails?.duration,
      booking?.actualDuration,
      booking?.duration,
    ]);
    final distance = Utils.firstNonEmpty([
      data?.invoice?.tripDetails?.distance,
      data?.tripDetails?.distance,
      booking?.actualDistance,
      booking?.distance,
    ]);
    final method = (booking?.paymentMethod ?? "").trim();
    return [
      ...Utils.tripDurationDistance(duration, distance),
      if (method.isNotEmpty)
        AppString.paidWith.trParams({
          'method': Utils.localizedPaymentMethod(method),
        }),
    ].join(" · ");
  }

  Widget _ratingSection(String driverName) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4.h,
      children: [
        CommonText(
          string: driverName.isEmpty
              ? AppString.howWasYourTrip.tr
              : AppString.howWasName.trParams({'name': driverName}),
          fontSize: 17.sp,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.34,
          color: AppColors.woodsmoke,
          softWrap: true,
        ),
        CommonText(
          string: AppString.tapAStarToRate.tr,
          fontSize: 12.5.sp,
          fontWeight: FontWeight.w300,
          color: AppColors.manatee,
        ),
        Padding(
          padding: EdgeInsets.only(top: 9.h),
          child: Obx(
            () => Row(
              spacing: 9.w,
              children: List.generate(5, (index) {
                return _StarButton(
                  selected: index < userRating.value,
                  onTap: () => userRating.value = index + 1,
                );
              }),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: 12.h),
          child: TextField(
            controller: commentController,
            minLines: 3,
            maxLines: 5,
            style: TextStyle(
              fontSize: 13.5.sp,
              color: AppColors.woodsmoke,
              fontFamily: Constants.fontFamily,
            ),
            decoration: InputDecoration(
              hintText: AppString.enterYourComment.tr,
              hintStyle: TextStyle(
                fontSize: 13.5.sp,
                color: AppColors.manatee,
                fontFamily: Constants.fontFamily,
              ),
              filled: true,
              fillColor: AppColors.surfaceGrey,
              contentPadding: EdgeInsets.all(14.w),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14.r),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _onSubmit() async {
    if (userRating.value == 0) {
      _askForRatingDialog();
      return;
    }

    final data = await homeController.ratingDriver(
      bookingId: int.parse(riderBookingModel.value?.data?.booking?.id ?? "0"),
      comment: commentController.text.trim(),
      rating: userRating.value.toDouble(),
    );

    if (data.isNotEmpty) {
      ratingDoneDialog();
    }
  }

  void _askForRatingDialog() {
    AppDialog.commonDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16.r)),
      ),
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
            onTap: () async {
              Navigation.pop();
              final bookingId =
                  (riderBookingModel.value?.data?.booking?.id ??
                          riderBookingModel.value?.data?.bookingId ??
                          AppConstant().bookingId)
                      .toString()
                      .trim();

              await markBookingReviewSubmittedAndClear(bookingId: bookingId);

              // Pop until dashboard by route name (not
              // Get.currentRoute), so rate screen is gone.
              Get.until((route) {
                final name = route.settings.name;
                return name == Routes.dashboardScreen || route.isFirst;
              });

              if (Get.currentRoute != Routes.dashboardScreen) {
                Navigation.replaceAll(Routes.dashboardScreen);
              }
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
  }

  void ratingDoneDialog() {
    AppDialog.commonDialog(
      barrierDismissible: false,
      childs: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomImage(image: ImagesAsset.done),
          16.verticalSpace,
          CommonText(
            string: AppString.thankYou.tr,
            fontSize: 16.sp,
            fontWeight: FontWeight.w500,
          ),
          12.verticalSpace,
          CommonText(
            string: AppString.weAppreciateYourTrip.tr,
            color: AppColors.textCaptionColor,
            softWrap: true,
            textAlign: TextAlign.center,
          ),
          16.verticalSpace,
          CustomButton(
            text: AppString.backToHome.tr,
            onTap: () {
              Navigation.pop();
              Navigation.popUntilRoute(Routes.dashboardScreen);
            },
          ),
        ],
      ),
    );
  }
}

/// Primary check badge, "You've arrived", the amount paid and the trip
/// summary line.
class _ReceiptHeader extends StatelessWidget {
  const _ReceiptHeader({required this.amount, required this.summary});

  final String amount;
  final String summary;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 76.w,
          height: 76.w,
          decoration: BoxDecoration(
            color: AppColors.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: CustomImage(
            image: IconAsset.receiptCheck,
            wt: 76.w,
            ht: 76.w,
            color: AppColors.mainPrimaryColor,
          ),
        ),
        16.verticalSpace,
        CommonText(
          string: AppString.youveArrived.tr,
          fontSize: 13.sp,
          fontWeight: FontWeight.w300,
          color: AppColors.manatee,
        ),
        1.verticalSpace,
        CommonText(
          string: amount,
          fontSize: 44.sp,
          fontWeight: FontWeight.w600,
          letterSpacing: -1.76,
          height: 1.1,
          color: AppColors.woodsmoke,
        ),
        if (summary.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(top: 8.h),
            child: CommonText(
              string: summary,
              fontSize: 12.5.sp,
              color: AppColors.manatee,
              textAlign: TextAlign.center,
              softWrap: true,
            ),
          ),
      ],
    );
  }
}

/// Grey card with the fare, the coupon discount (when one was applied) and
/// the total paid.
class _FareCard extends StatelessWidget {
  const _FareCard({required this.data});

  final SocketDataModel? data;

  @override
  Widget build(BuildContext context) {
    final booking = data?.booking;
    final promoCode = (booking?.promoCode ?? "").trim();
    final discount = (booking?.discountAmount ?? "").trim();
    final hasDiscount = (num.tryParse(discount.replaceAll(',', '')) ?? 0) > 0;

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: AppColors.surfaceGrey,
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Column(
        children: [
          _FareRow(
            label: AppString.rideAmount.tr,
            value: Utils.formatCurrency(resolveRideAmount(data)),
          ),
          if (hasDiscount)
            _FareRow(
              label: promoCode.isEmpty
                  ? AppString.coupon.tr
                  : AppString.promoDiscount.trParams({'code': promoCode}),
              value: "−${Utils.formatCurrency(discount)}",
              valueColor: AppColors.mainPrimaryColor,
            ),
          _FareRow(
            label: AppString.totalPaid.tr,
            value: Utils.formatCurrency(resolveTotalAmount(data)),
            isTotal: true,
          ),
        ],
      ),
    );
  }
}

class _FareRow extends StatelessWidget {
  const _FareRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.isTotal = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool isTotal;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6.h),
      child: Row(
        spacing: 12.w,
        children: [
          Expanded(
            child: CommonText(
              string: label,
              fontSize: isTotal ? 14.sp : 13.sp,
              fontWeight: isTotal ? FontWeight.w600 : FontWeight.w400,
              color: isTotal ? AppColors.woodsmoke : AppColors.manatee,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          CommonText(
            string: value,
            fontSize: isTotal ? 15.sp : 13.sp,
            fontWeight: isTotal ? FontWeight.w600 : FontWeight.w500,
            color: valueColor ?? AppColors.woodsmoke,
          ),
        ],
      ),
    );
  }
}

/// 44px grey rounded square with a star; primary when [selected].
class _StarButton extends StatelessWidget {
  const _StarButton({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 44.w,
        height: 44.w,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryContainer : AppColors.surfaceGrey,
          borderRadius: BorderRadius.circular(14.r),
        ),
        child: CustomImage(
          image: IconAsset.rateStar,
          wt: 26.w,
          ht: 26.w,
          color: selected ? AppColors.mainPrimaryColor : null,
        ),
      ),
    );
  }
}
