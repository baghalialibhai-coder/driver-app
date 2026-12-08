import 'package:e_taxi/features/help_center/controller/helpCenter_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/features/help_center/models/support_model.dart';

class FaqScreen extends StatefulWidget {
  const FaqScreen({required this.category, super.key});

  final Category category;

  @override
  State<FaqScreen> createState() => _FaqScreenState();
}

class _FaqScreenState extends State<FaqScreen> {
  final helpCenterController = Get.find<HelpCenterController>();
  String? _lastLocale;

  @override
  void initState() {
    super.initState();
    _lastLocale = Get.locale?.toString();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      helpCenterController.getContactSupport();
    });
  }

  void _refreshOnLocaleChange() {
    final currentLocale = Get.locale?.toString();
    if (_lastLocale == currentLocale) return;
    _lastLocale = currentLocale;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      helpCenterController.getContactSupport();
    });
  }

  Category get _category =>
      helpCenterController.categoryById(widget.category.id) ?? widget.category;

  @override
  Widget build(BuildContext context) {
    _refreshOnLocaleChange();

    return Scaffold(
      appBar: CustomAppBar(
        title: AppString.faqs.tr,
        centerTitle: false,
      ),
      body: SafeArea(
        bottom: Utils().checkPlatForm,
        child: Obx(
          () {
            final category = _category;
            final topics = category.topics ?? [];

            return KeyedSubtree(
              key: ValueKey(Get.locale?.toString()),
              child: ListView.separated(
                padding: EdgeInsets.all(16.w),
                itemBuilder: (context, index) {
                  final data = topics[index];

                  final title =
                      helpCenterController.localizedTopicTitle(data);
                  final description =
                      helpCenterController.localizedTopicDescription(data);

                  return tileWidget(
                    title: "${index + 1}. $title",
                    subTitle: description,
                  );
                },
                separatorBuilder: (context, index) {
                  return 16.verticalSpace;
                },
                itemCount: topics.length,
              ),
            );
          },
        ),
      ),
    );
  }

  Widget tileWidget({required String title, required String subTitle}) {
    return Theme(
      data: ThemeData().copyWith(dividerColor: AppColors.transparent),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12.r),
          color: AppColors.whiteColor,
        ),
        child: ExpansionTile(
          title: CommonText(
            string: helpCenterController.formatFaqQuestion(title),
            fontWeight: FontWeight.w500,
            softWrap: true,
            fontSize: 14.sp,
          ),
          children: [
            CommonText(
              string: subTitle,
              fontSize: 12.sp,
              color: AppColors.headlineColor,
              softWrap: true,
            ).paddingOnly(bottom: 6.h, left: 12.w, right: 12.w),
          ],
        ),
      ),
    );
  }
}
