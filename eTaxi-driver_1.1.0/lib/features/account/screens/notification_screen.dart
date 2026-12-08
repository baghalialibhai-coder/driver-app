import 'package:e_taxi/features/account/controller/account_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/no_data_widget.dart';
import 'package:e_taxi/utils/extensions/context_extensions.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  final AccountController _accountController = Get.find<AccountController>();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _accountController.getNotificaionList();
    _scrollController.addLoadMoreListener(
      canLoadMore: () =>
          !_accountController.notiPaginationLoading.value &&
          _accountController.isMoreNotiDataAvailable,
      onLoadMore: () =>
          _accountController.getNotificaionList(isFirstTime: false),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        title: AppString.notification.tr,
        centerTitle: false,
      ),
      body: SafeArea(
        bottom: Utils().checkPlatForm,
        child: Obx(
          () => _accountController.notificationLoading.value
              ? const LoadingShimmer()
              : _accountController.notificationList.isEmpty
                  ? NoDataWidget(
                      icon: ImagesAsset.noData,
                      title: AppString.noDataAvailable.tr,
                      subTitle: AppString.weNotFindAnything.tr,
                      onTap: () {
                        _accountController.getNotificaionList();
                      },
                    )
                  : RefreshIndicator(
                      color: AppColors.mainPrimaryColor,
                      onRefresh: () =>
                          _accountController.getNotificaionList(),
                      child: ListView.separated(
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.all(16.w),
                        separatorBuilder: (context, index) => 8.verticalSpace,
                        itemCount:
                            _accountController.notificationList.length +
                                (_accountController
                                        .notiPaginationLoading.value
                                    ? 1
                                    : 0),
                        itemBuilder: (context, index) {
                          if (index >=
                              _accountController.notificationList.length) {
                            return Padding(
                              padding: EdgeInsets.symmetric(vertical: 16.h),
                              child: const Center(
                                child: CircularProgressIndicator(),
                              ),
                            );
                          }

                          final data =
                              _accountController.notificationList[index];
                          return NotiWidget(
                            title: data.title ?? "",
                            subTitle: data.body ?? "",
                            time: Utils().getdateTimeDateWise(
                              date: data.sentAt ?? "",
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ),
    );
  }
}

class NotiWidget extends StatelessWidget {
  const NotiWidget({
    required this.title,
    required this.subTitle,
    required this.time,
    super.key,
  });

  final String title;
  final String subTitle;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.textFieldBorderColor),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CommonText(
            string: title,
            fontSize: 16.sp,
            fontWeight: FontWeight.w600,
          ),
          4.verticalSpace,
          CommonText(
            string: subTitle,
            color: AppColors.textCaptionColor,
            softWrap: true,
          ),
          4.verticalSpace,
          CommonText(
            string: time,
            color: AppColors.hintTextColor,
            fontSize: 12.sp,
          ),
        ],
      ),
    );
  }
}

class LoadingShimmer extends StatelessWidget {
  const LoadingShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(16.w),
      itemBuilder: (context, index) {
        return Skeletonizer(
          child: Container(
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.textFieldBorderColor),
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CommonText(
                  string: "title",
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                ),
                4.verticalSpace,
                CommonText(
                  string: "subTitle",
                  color: AppColors.textCaptionColor,
                  softWrap: true,
                ),
                4.verticalSpace,
                CommonText(
                  string: "title",
                  color: AppColors.hintTextColor,
                  fontSize: 12.sp,
                ),
              ],
            ),
          ),
        );
      },
      separatorBuilder: (context, index) => 8.verticalSpace,
      itemCount: 4,
    );
  }
}
