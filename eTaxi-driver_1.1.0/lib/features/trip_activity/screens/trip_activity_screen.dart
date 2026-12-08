import 'package:e_taxi/features/trip_activity/controller/trip_activity_controller.dart';
import 'package:e_taxi/features/trip_activity/models/trip_activity_model.dart';
import 'package:e_taxi/features/trip_activity/widgets/support_widget.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'package:e_taxi/commons/widgets/common_widget.dart';
import 'package:e_taxi/commons/widgets/no_data_widget.dart';
import 'package:e_taxi/features/auth/widgets/subtitle_title_widget.dart';
import 'package:e_taxi/commons/widgets/filter_widgets.dart';
import 'package:e_taxi/features/trip_activity/widgets/ride_details_widget.dart';
import 'package:e_taxi/utils/extensions/context_extensions.dart';

class TripActivityScreen extends StatefulWidget {
  const TripActivityScreen({super.key});

  @override
  State<TripActivityScreen> createState() => _TripActivityScreenState();
}

class _TripActivityScreenState extends State<TripActivityScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: 2, vsync: this);

    Future.microtask(() {
      tripController.getTodayTrip();
      tripController.getWeekTrip();
    });

    todayScrollController.addLoadMoreListener(
      canLoadMore: () =>
          tripController.isMoreTodayAvailable &&
          !tripController.todayPaginationLoading.value,
      onLoadMore: () => tripController.getTodayTrip(isFirstTime: false),
    );
    weeklyScrollController.addLoadMoreListener(
      canLoadMore: () =>
          tripController.weeklyMoreAvailable &&
          !tripController.weeklyPaginationLoading.value,
      onLoadMore: () => tripController.getWeekTrip(isFirstTime: false),
    );
  }

  final ScrollController todayScrollController = ScrollController();
  final ScrollController weeklyScrollController = ScrollController();

  final tripController = Get.find<TripController>();

  @override
  void dispose() {
    _tabController.dispose();

    todayScrollController.dispose();
    weeklyScrollController.dispose();
    tripController.clearWeeklyFilter();
    tripController.clearTodayFilter();

    super.dispose();
  }

  List<String> todayFilterList = [
    AppString.tripType,
    AppString.paymentMode,
    AppString.amount,
    AppString.distance,
  ];
  List<String> weeklyFilterList = [
    AppString.date,
    AppString.tripType,
    AppString.paymentMode,
    AppString.amount,
    AppString.distance,
  ];

  DateTime now = DateTime.now();

  RxInt currentWeek = 0.obs;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        appBarSize: 120.h,
        title: AppString.tripActivity.tr,
        centerTitle: false,
        bottom: PreferredSize(
          preferredSize: Size(double.infinity, 56.h),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            decoration: BoxDecoration(
              color: AppColors.whiteColor,
              border: Border(
                top: BorderSide(color: AppColors.textFieldBorderColor),
              ),
            ),
            child: TabBar(
              controller: _tabController,
              indicatorSize: TabBarIndicatorSize.tab,
              indicatorColor: AppColors.mainPrimaryColor,
              labelColor: AppColors.mainPrimaryColor,
              unselectedLabelColor: AppColors.textCaptionColor,
              dividerColor: AppColors.transparent,
              unselectedLabelStyle: TextStyle(
                fontWeight: FontWeight.w400,
                fontSize: 14.sp,
                color: AppColors.textCaptionColor,
              ),
              labelStyle: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w500,
              ),
              tabs: [
                Tab(text: AppString.today.tr),
                Tab(text: AppString.weekly.tr),
              ],
            ),
          ),
        ),
      ),
      body: SafeArea(
        bottom: Utils().checkPlatForm,

        child: TabBarView(
          controller: _tabController,
          children: [
            Obx(
              () => Column(
                children: [
                  Container(
                    padding: EdgeInsets.all(16.w),
                    margin: EdgeInsets.symmetric(vertical: 24.h),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12.r),
                      color: AppColors.whiteColor,
                      border: Border.all(color: AppColors.textFieldBorderColor),
                    ),
                    child: Skeletonizer(
                      enabled: tripController.todayTripLoading.value,
                      child: SubtitleTitleWidget(
                        subTitle: AppString.earning.tr,
                        secsubTitle: AppString.timeOnline.tr,
                        thirdsubTitle: AppString.ride.tr,
                        title: Utils.formatCurrency(
                          tripController
                              .todayTripModel
                              .value
                              .data
                              ?.summary
                              ?.totalEarnings
                              .toString(),
                        ),
                        sectitle:
                            tripController
                                .todayTripModel
                                .value
                                .data
                                ?.summary
                                ?.totalOnlineHours ??
                            "",
                        thirdtitle:
                            tripController
                                .todayTripModel
                                .value
                                .data
                                ?.summary
                                ?.totalTrips ??
                            "",
                        topBlackColor: true,
                      ),
                    ),
                  ),

                  Skeletonizer(
                    enabled: tripController.todayTripLoading.value,
                    child: FilterChipBar(
                      labels: todayFilterList,
                      onTap: todayFilterTap,
                      spacing: 10.w,
                    ),
                  ),
                  16.verticalSpace,
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () async {
                        tripController.clearTodayFilter();
                        await tripController.getTodayTrip(isFirstTime: true);
                      },

                      child: tripController.todayTripLoading.value
                          ? ListView.separated(
                              itemBuilder: (context, index) => Skeletonizer(
                                enabled: true,
                                child: RideDetailsLoadingWidget(
                                  bgColor: AppColors.successContainer,
                                  mainColor: AppColors.successColor,
                                ),
                              ),
                              separatorBuilder: (context, index) =>
                                  16.verticalSpace,
                              itemCount: 3,
                            )
                          : (tripController.todayTripModel.value.data?.trips ??
                                    [])
                                .isEmpty
                          ? NoDataWidget(
                              icon: ImagesAsset.noData,
                              title: AppString.noDataAvailable.tr,
                              subTitle: AppString.weNotFindAnything.tr,
                              onTap: () {
                                tripController.getTodayTrip();
                              },
                            )
                          : ListView.separated(
                              controller: todayScrollController,
                              itemBuilder: (context, index) {
                                Trip? data = tripController
                                    .todayTripModel
                                    .value
                                    .data
                                    ?.trips?[index];
                                return RideDetailsWidget(trip: data);
                              },
                              separatorBuilder: (context, index) =>
                                  16.verticalSpace,
                              itemCount:
                                  (tripController
                                              .todayTripModel
                                              .value
                                              .data
                                              ?.trips ??
                                          [])
                                      .length,
                            ),
                    ),
                  ),

                  24.verticalSpace,
                ],
              ).paddingSymmetric(horizontal: 16.w),
            ),
            Obx(
              () => Column(
                children: [
                  containerWidgetTrip(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Obx(
                          () => Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              GestureDetector(
                                onTap: () async {
                                  currentWeek.value += 1;
                                  tripController.weeklyFilterOn.value = true;

                                  tripController.weeklyStartDateF.value =
                                      Utils().getWeekRange(
                                        currentWeek.value,
                                      )['start'] ??
                                      "";
                                  tripController.weeklyEndDateF.value =
                                      Utils().getWeekRange(
                                        currentWeek.value,
                                      )['end'] ??
                                      "";

                                  tripController.weeklyDateF.value = 3;
                                  await Future.delayed(
                                    Duration(milliseconds: 50),
                                  );

                                  tripController.getWeekTrip();
                                },
                                child: Icon(Icons.arrow_back_ios_new),
                              ),
                              CommonText(
                                string: Utils().dateMonthWeek(
                                  currentWeek.value,
                                ),
                              ),
                              GestureDetector(
                                onTap: () {
                                  if (currentWeek.value != 0) {
                                    currentWeek.value -= 1;
                                    tripController.weeklyFilterOn.value = true;
                                    tripController.weeklyStartDateF.value =
                                        Utils().getWeekRange(
                                          currentWeek.value,
                                        )['start'] ??
                                        "";
                                    tripController.weeklyEndDateF.value =
                                        Utils().getWeekRange(
                                          currentWeek.value,
                                        )['end'] ??
                                        "";
                                    tripController.weeklyDateF.value = 3;

                                    tripController.getWeekTrip();
                                  }
                                },
                                child: Icon(Icons.arrow_forward_ios),
                              ),
                            ],
                          ),
                        ),
                        Divider(
                          color: AppColors.textFieldBorderColor,
                        ).paddingSymmetric(vertical: 8.h),

                        SubtitleTitleWidget(
                          subTitle: AppString.earning.tr,
                          secsubTitle: AppString.timeOnline.tr,
                          thirdsubTitle: AppString.ride.tr,
                          title: Utils.formatCurrency(
                            tripController
                                .weeklyTripModel
                                .value
                                .data
                                ?.summary
                                ?.totalEarnings,
                          ),
                          sectitle:
                              "${tripController.weeklyTripModel.value.data?.summary?.totalOnlineHours ?? 0} Hr",
                          thirdtitle:
                              "${tripController.weeklyTripModel.value.data?.summary?.totalTrips ?? 0}",
                          topBlackColor: true,
                        ),
                      ],
                    ),
                  ).paddingOnly(top: 24.h, bottom: 16.h),

                  Skeletonizer(
                    enabled: tripController.weeklyTripLoading.value,
                    child: FilterChipBar(
                      labels: weeklyFilterList,
                      onTap: weeklyFiterTap,
                      height: 36.h,
                      padding: EdgeInsets.only(left: 16.w),
                      chipPadding: EdgeInsets.symmetric(horizontal: 8.w),
                    ),
                  ),

                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () async {
                        tripController.weeklyFilterOn.value = false;
                        tripController.clearWeeklyFilter();
                        currentWeek.value = 0;
                        tripController.getWeekTrip();
                      },

                      child: tripController.weeklyTripLoading.value
                          ? ListView.separated(
                              physics: AlwaysScrollableScrollPhysics(),
                              itemBuilder: (context, index) => Skeletonizer(
                                enabled: true,
                                child: RideDetailsLoadingWidget(
                                  bgColor: AppColors.successContainer,
                                  mainColor: AppColors.successColor,
                                ),
                              ),
                              separatorBuilder: (context, index) =>
                                  16.verticalSpace,
                              itemCount: 3,
                            )
                          : (tripController.weeklyTripModel.value.data?.trips ??
                                    [])
                                .isEmpty
                          ? NoDataWidgetss(
                              onTap: () {
                                tripController.weeklyFilterOn.value = false;
                                tripController.clearWeeklyFilter();
                                currentWeek.value = 0;
                                tripController.getWeekTrip();
                              },
                            )
                          : ListView.separated(
                              controller: weeklyScrollController,
                              padding: EdgeInsets.symmetric(vertical: 16.w),
                              itemBuilder: (context, index) {
                                Trip? data = tripController
                                    .weeklyTripModel
                                    .value
                                    .data
                                    ?.trips?[index];
                                return RideDetailsWidget(trip: data);
                              },
                              separatorBuilder: (context, index) =>
                                  16.verticalSpace,
                              itemCount:
                                  (tripController
                                              .weeklyTripModel
                                              .value
                                              .data
                                              ?.trips ??
                                          [])
                                      .length,
                            ),
                    ),
                  ),
                ],
              ).paddingSymmetric(horizontal: 16.w),
            ),
          ],
        ),
      ),
    );
  }

  static const List<String> _tripTypeOptions = [
    AppString.completed,
    AppString.cancelByDriver,
    AppString.cancelByRaider,
  ];
  static const List<String> _paymentModeOptions = [
    AppString.cashPayment,
    AppString.walletPayment,
    AppString.onlinePayment,
  ];
  static const List<String> _distanceOptions = [
    AppString.distance0to5Km,
    AppString.distance5to10Km,
    AppString.distance10to15Km,
    AppString.distanceAbove15Km,
  ];
  static const List<String> _dateOptions = [
    AppString.thisMonth,
    AppString.last30,
    AppString.last90,
    AppString.chooseDate,
  ];

  void _showOptionSheet({
    required String title,
    required RxInt selected,
    required List<String> labels,
    required VoidCallback onApply,
    double? radius,
  }) {
    CustomWidget.commonBottomSheetWidget(
      title: title,
      onTap: onApply,
      child: [
        FilterOptionList(labels: labels, selected: selected, radius: radius),
      ],
    );
  }

  void _applyTodayFilter() {
    Get.back();
    tripController.todayFilterOn.value = true;
    tripController.getTodayTrip();
  }

  void _applyWeeklyFilter() {
    Get.back();
    tripController.weeklyFilterOn.value = true;
    tripController.getWeekTrip();
  }

  void todayFilterTap(int index) {
    switch (index) {
      case 0:
        _showOptionSheet(
          title: AppString.tripType.tr,
          selected: tripController.todayTripTypeF,
          labels: _tripTypeOptions,
          onApply: _applyTodayFilter,
        );
      case 1:
        _showOptionSheet(
          title: todayFilterList[index].tr,
          selected: tripController.todayPaymentModeF,
          labels: _paymentModeOptions,
          onApply: _applyTodayFilter,
        );
      case 2:
        CustomWidget.commonBottomSheetWidget(
          title: AppString.amount.tr,
          onTap: () {
            tripController.todayFilterOn.value = true;
            if (AmountRangeFilter.validate(
              selected: tripController.todayAmountF.value,
              min: tripController.todayMinAmountF,
              max: tripController.todayMaxAmountF,
            )) {
              _applyTodayFilter();
            }
          },
          child: [
            AmountRangeFilter(
              selected: tripController.todayAmountF,
              min: tripController.todayMinAmountF,
              max: tripController.todayMaxAmountF,
              onMinChanged: (v) => tripController.todayMinAmountF = v,
              onMaxChanged: (v) => tripController.todayMaxAmountF = v,
            ),
          ],
        );
      case 3:
        _showOptionSheet(
          title: AppString.distance.tr,
          selected: tripController.todayDistanceF,
          labels: _distanceOptions,
          onApply: _applyTodayFilter,
          radius: 30.r,
        );
    }
  }

  void weeklyFiterTap(int index) {
    switch (index) {
      case 0:
        CustomWidget.commonBottomSheetWidget(
          title: AppString.date.tr,
          onTap: _applyWeeklyFilter,
          child: [
            FilterOptionList(
              labels: _dateOptions,
              selected: tripController.weeklyDateF,
            ),
            Obx(
              () => tripController.weeklyDateF.value == 3
                  ? DateRangeFilterFields(
                      start: tripController.weeklyStartDateF,
                      end: tripController.weeklyEndDateF,
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        );
      case 1:
        _showOptionSheet(
          title: AppString.tripType.tr,
          selected: tripController.weeklyTripTypeF,
          labels: _tripTypeOptions,
          onApply: _applyWeeklyFilter,
        );
      case 2:
        _showOptionSheet(
          title: todayFilterList[index].tr,
          selected: tripController.weeklyPaymentModeF,
          labels: _paymentModeOptions,
          onApply: _applyWeeklyFilter,
        );
      case 3:
        CustomWidget.commonBottomSheetWidget(
          title: AppString.amount.tr,
          onTap: () {
            tripController.weeklyFilterOn.value = true;
            if (AmountRangeFilter.validate(
              selected: tripController.weeklyAmountF.value,
              min: tripController.weeklyMinAmountF,
              max: tripController.weeklyMaxAmountF,
            )) {
              _applyWeeklyFilter();
            }
          },
          child: [
            AmountRangeFilter(
              selected: tripController.weeklyAmountF,
              min: tripController.weeklyMinAmountF,
              max: tripController.weeklyMaxAmountF,
              onMinChanged: (v) => tripController.weeklyMinAmountF = v,
              onMaxChanged: (v) => tripController.weeklyMaxAmountF = v,
            ),
          ],
        );
      case 4:
        _showOptionSheet(
          title: AppString.distance.tr,
          selected: tripController.weeklyDistanceF,
          labels: _distanceOptions,
          onApply: _applyWeeklyFilter,
          radius: 30.r,
        );
    }
  }
}
