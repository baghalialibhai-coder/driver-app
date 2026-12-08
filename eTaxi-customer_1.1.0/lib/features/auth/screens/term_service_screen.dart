import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:e_taxi/commons/widgets/webview_screen.dart';

import 'package:e_taxi/core/notification/firebase_notification_service.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/utils/utils.dart';

class TermServiceScreen extends StatefulWidget {
  const TermServiceScreen({super.key});

  @override
  State<TermServiceScreen> createState() => _TermServiceScreenState();
}

class _TermServiceScreenState extends State<TermServiceScreen> {
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.whiteGrey,
        appBar: CustomAppBar(
          automaticallyImplyLeading: false,

          title: AppString.termOfService.tr,
          centerTitle: false,
          leadingSize: 48.w,
        ),
        body: SafeArea(
          bottom: Utils().checkPlatForm,
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: AppWebView(url: AppConstant().termsCondition)),

                CustomButton(
                  text: AppString.accept.tr,
                  onTap: () {
                    FireBaseNotification.askAfterLogin = true;
                    Navigation.replaceAll(Routes.dashboardScreen);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
