import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/custom_loading_widget.dart';
import 'package:e_taxi/commons/widgets/no_data_widget.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/extensions/context_extensions.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/features/subscription/controller/subscription_controller.dart';
import 'package:e_taxi/features/subscription/widgets/subscription_widgets.dart';

/// Past and current subscriptions (`GET /driver/subscription/history`).
/// Failed or pending payments aren't listed by the backend.
class SubscriptionHistoryScreen extends StatefulWidget {
  const SubscriptionHistoryScreen({super.key});

  @override
  State<SubscriptionHistoryScreen> createState() =>
      _SubscriptionHistoryScreenState();
}

class _SubscriptionHistoryScreenState extends State<SubscriptionHistoryScreen> {
  final _controller = SubscriptionController.instance;
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addLoadMoreListener(
      canLoadMore: () => _controller.hasMoreHistory,
      onLoadMore: () => _controller.getHistory(refresh: false),
    );
    Future.microtask(_controller.getHistory);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteGrey,
      appBar: CustomAppBar(
        centerTitle: false,
        title: AppString.subscriptionHistory.tr,
      ),
      body: SafeArea(
        bottom: Utils().checkPlatForm,
        child: Obx(() {
          if (_controller.historyLoading.value) {
            return const Center(child: CustomLoadingWidget());
          }
          if (_controller.history.isEmpty) {
            return NoDataWidget(
              icon: ImagesAsset.noData,
              title: AppString.noSubscriptionHistory.tr,
              subTitle: "",
              onTap: _controller.getHistory,
            );
          }
          return RefreshIndicator(
            onRefresh: _controller.getHistory,
            child: ListView.separated(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(16.w),
              itemCount:
                  _controller.history.length +
                  (_controller.historyLoadingMore.value ? 1 : 0),
              separatorBuilder: (_, _) => 12.verticalSpace,
              itemBuilder: (context, index) {
                if (index >= _controller.history.length) {
                  return const Center(child: CustomLoadingWidget());
                }
                return SubscriptionHistoryTile(
                  subscription: _controller.history[index],
                );
              },
            ),
          );
        }),
      ),
    );
  }
}
