import 'package:auto_size_text/auto_size_text.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/cachenetworkimage.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';
import 'package:e_taxi/commons/widgets/dotted_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/no_data_widget.dart';

class OfferScreen extends StatefulWidget {
  final String vehicleId;
  final String offerCode;

  const OfferScreen({
    required this.offerCode,
    required this.vehicleId,
    super.key,
  });

  @override
  State<OfferScreen> createState() => _OfferScreenState();
}

class _OfferScreenState extends State<OfferScreen> {
  ScrollController offerScrollController = ScrollController();
  final homeController = Get.find<HomeController>();

  @override
  void initState() {
    super.initState();

    Future.microtask(() {
      vehicleId = widget.vehicleId;
      offerController.text = widget.offerCode;
      _refreshOffers();
      offerScrollController.addListener(() {
        if (offerScrollController.position.pixels >=
                offerScrollController.position.maxScrollExtent - 300 &&
            homeController.offerPaginationLoading.value == false &&
            homeController.isMoreOfferList) {
          homeController.offerPaginationLoading(true);
          homeController.getOfferList(isFirst: false, rideType: vehicleId);
        }
      });
    });
  }

  String vehicleId = "";

  TextEditingController offerController = TextEditingController();

  @override
  void dispose() {
    offerScrollController.dispose();
    offerController.dispose();
    super.dispose();
  }

  String get _bookingId =>
      homeController.bookingCreateModel.value?.data?.booking?.id ?? "0";

  Future<void> _refreshOffers() =>
      homeController.getOfferList(isFirst: true, rideType: vehicleId);

  /// Applies [code] and returns to ride selection with the result.
  Future<void> _applyCode(String code) async {
    final res = await homeController.applyCouponCode(
      code: code,
      bookingId: _bookingId,
      rideTypeId: vehicleId,
    );
    if (res.isNotEmpty) {
      Navigation.pop(data: res);
      AppSnackBar.showErrorSnackBar(message: res['message']);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteGrey,
      appBar: CustomAppBar(centerTitle: false, title: AppString.offers.tr),
      body: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.offerCode.isNotEmpty)
              GestureDetector(
                onTap: () async {
                  final data = await homeController.removePromoCode(
                    int.parse(
                      homeController
                              .bookingCreateModel
                              .value
                              ?.data
                              ?.booking
                              ?.id ??
                          AppConstant().bookingId,
                    ),
                  );

                  if (data.isNotEmpty) {
                    Navigation.pop(data: {});
                    AppSnackBar.showErrorSnackBar(message: data['message']);
                  }
                },
                child: Align(
                  alignment: Alignment.topRight,
                  child: CommonText(
                    string: "Remove ",
                    color: AppColors.errorColor,
                    fontSize: 16.sp,
                  ).paddingOnly(bottom: 4.h),
                ),
              ),
            CustomTextField(
              controller: offerController,
              fillColor: AppColors.whiteGrey,
              hintText: AppString.enterTheCode.tr,
              suffixWidget: GestureDetector(
                onTap: () => _applyCode(offerController.text.trim()),
                child: Padding(
                  padding: EdgeInsetsGeometry.all(8.w),
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 6, horizontal: 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4.r),
                      color: AppColors.mainPrimaryColor,
                    ),
                    child: CommonText(string: AppString.apply.tr),
                  ),
                ),
              ),
            ),

            22.verticalSpace,
            Obx(
              () => homeController.offerLoading.value
                  ? Expanded(
                      child: ListView.separated(
                        separatorBuilder: (context, index) {
                          return 16.verticalSpace;
                        },
                        itemCount: 3,
                        itemBuilder: (context, index) {
                          return Skeletonizer(
                            enabled: true,
                            child: Container(
                              height: 172.h,
                              width: double.maxFinite,
                              color: AppColors.whiteColor,
                            ),
                          );
                        },
                      ),
                    )
                  : homeController.offerList.isEmpty
                  ? Expanded(
                      child: RefreshableNoData(onRefresh: _refreshOffers),
                    )
                  : Expanded(
                      child: RefreshIndicator(
                        onRefresh: _refreshOffers,
                        child: ListView.builder(
                          controller: offerScrollController,
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: homeController.offerList.length,
                          itemBuilder: (context, index) {
                            final data = homeController.offerList[index];
                            return ListView.builder(
                              shrinkWrap: true,
                              physics: NeverScrollableScrollPhysics(),
                              itemCount:
                                  (data.applicableRideTypes ?? []).length,

                              itemBuilder: (context, subindex) {
                                return Container(
                                  height: 175.h,
                                  padding: EdgeInsets.all(16.w),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: AppColors.textFieldBorderColor,
                                      width: 1.5.w,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceAround,
                                        children: [
                                          Container(
                                            height: 54.w,
                                            width: 54.w,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: AppColors.mainPrimaryColor,
                                            ),
                                            alignment: Alignment.center,
                                            child: NetworkImageWidget(
                                              image:
                                                  data
                                                      .applicableRideTypes?[subindex]
                                                      .icon ??
                                                  "",
                                              ht: 35.w,
                                              wt: 35.w,
                                            ),
                                          ),

                                          GestureDetector(
                                            onTap: () {
                                              offerController.text =
                                                  data.code ?? "";
                                              _applyCode(
                                                offerController.text.trim(),
                                              );
                                            },
                                            child: Container(
                                              padding: EdgeInsets.symmetric(
                                                horizontal: 12.w,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(8.r),
                                                color: AppColors.blackColor,
                                              ),
                                              child: CommonText(
                                                string: AppString.apply.tr,
                                                color: AppColors.whiteColor,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      10.horizontalSpace,

                                      SizedBox(
                                        width: 10.w,
                                        child: const DottedWidget(
                                          direction: Axis.vertical,
                                        ),
                                      ),
                                      6.horizontalSpace,

                                      Expanded(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            CommonText(
                                              string: data.firstRowText ?? "",
                                              maxLines: 2,
                                              softWrap: true,
                                            ),
                                            AutoSizeText(
                                              (data.type == "percentage"
                                                      ? AppString
                                                            .offerDiscountPercentage
                                                      : AppString
                                                            .offerDiscountFlat)
                                                  .trParams({
                                                    'amount':
                                                        Utils.formatCurrency(
                                                          data.value ?? "",
                                                        ),
                                                    'minFare':
                                                        Utils.formatCurrency(
                                                          data.minOrderAmount ??
                                                              "",
                                                        ),
                                                  }),

                                              maxLines: 2,
                                            ),

                                            CommonText(
                                              string: AppString
                                                  .offerValidUptoRange
                                                  .trParams({
                                                    'start': Utils()
                                                        .convertDate(
                                                          data.createdAt ?? "",
                                                        ),
                                                    'end': Utils().convertDate(
                                                      data.expiresAt ?? "",
                                                    ),
                                                  }),
                                              maxLines: 2,
                                              softWrap: true,
                                            ),
                                          ],
                                        ),
                                      ),

                                      6.horizontalSpace,
                                      SizedBox(
                                        width: 10.w,
                                        child: const DottedWidget(
                                          direction: Axis.vertical,
                                        ),
                                      ),
                                      6.horizontalSpace,
                                      RotatedBox(
                                        quarterTurns: 1,
                                        child: CommonText(
                                          string: data.code ?? "",
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        bottom: Utils().checkPlatForm,
        child: Padding(
          padding: EdgeInsets.all(16.w),
          child: CustomButton(text: AppString.continueString.tr),
        ),
      ),
    );
  }
}
