import 'dart:async';

import 'package:e_taxi/features/home/home_map/screens/home_screen.dart';
import 'package:e_taxi/features/home/common/widgets/app_dialog.dart';
import 'package:e_taxi/features/profile/controller/profile_controller.dart';
import 'package:e_taxi/features/profile/screens/profile_screen.dart';
import 'package:e_taxi/features/trip/controller/trip_controller.dart';
import 'package:e_taxi/features/trip/screens/trip_screen.dart';
import 'package:e_taxi/features/wallet/screens/wallet_screen.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/localization/app_translations.dart';
import 'package:e_taxi/core/notification/firebase_notification_service.dart';
import 'package:e_taxi/utils/location_utils.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/wallet/controller/wallet_controller.dart';
import 'package:e_taxi/features/dashboard/controller/dahboard_controller.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  final dashBoardController = Get.put(DashBoardController());

  final profileController = Get.put(ProfileController());
  final homeController = Get.put(HomeController(), permanent: true);
  final tripController = Get.put(TripController());
  final walletController = Get.put(WalletController());

  StreamSubscription<Map<String, dynamic>>? stream;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    stream?.cancel();
    stream = FireBaseNotification.selectNotificationSubject.listen((value) {
      final bookingId = value['booking_id']?.toString() ?? '';
      final hasChatNotification =
          value.containsKey('chat_id') || value['type']?.toString() == 'chat';

      if (WalletController.isWalletRefreshNotification(value)) {
        walletController.getWalletData();
      }

      if (hasChatNotification && bookingId.isNotEmpty) {
        Future.delayed(const Duration(milliseconds: 500), () {
          Navigation.pushNamed(
            Routes.chatScreen,
            params: {'bookingId': bookingId},
          );
        });
      } else if (FireBaseNotification.isAdminGeneralNotification(value) &&
          Get.currentRoute != Routes.notificationScreen) {
        Future.delayed(const Duration(milliseconds: 300), () {
          Navigation.pushNamed(Routes.notificationScreen);
        });
      }
    });
    profileController.getUserData(isRedirect: true);
  }

  void tapToCallAPi(int index) {
    switch (index) {
      case 0:
        return;
      case 1:
        profileController.getUserData(isRedirect: true);
        if (tripController.tripHistoryList.isNotEmpty) {
          tripController.getTripHistory();
        }
        return;
      case 2:
        walletController.getWalletData();
        return;
      default:
        return;
    }
  }

  bool isOpen = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    LogUtils.printAction("------ $state _______");

    if (state == AppLifecycleState.resumed) {
      if (isOpen == false) {
        LocationService().initialize(
          isopenSetting: false,
          streamDispose: true,
          askPermission: false,
        );
        isOpen = true;
      }
      if (dashBoardController.selectedIndex.value == 2) {
        walletController.getWalletData();
      }
      profileController.checkPendingPaymentOnResume();
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      isOpen = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    stream?.cancel();
    FireBaseNotification().removeListner();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: AppColors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop == false) {
            final result = await AppDialog.commonDialog(
              barrierDismissible: false,
              childs: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  CommonText(
                    string: AppConstant().appName,
                    fontWeight: FontWeight.w600,
                    fontSize: 26.sp,
                  ),
                  16.verticalSpace,
                  CommonText(
                    string: AppString.areYouSureExitApp.tr,
                    fontSize: 16.sp,
                    softWrap: true,
                  ),
                  24.verticalSpace,
                  CustomButton(
                    text: AppString.cancelIStay.tr,
                    onTap: () {
                      Get.back(result: false);
                    },
                  ),
                  16.verticalSpace,
                  CustomButton(
                    text: AppString.okayIGo.tr,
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
              SystemNavigator.pop();
            }
          }
        },
        child: Container(
          color: AppColors.whiteColor,
          child: SafeArea(
            bottom: Utils().checkPlatForm,
            child: Scaffold(
              backgroundColor: AppColors.whiteColor,
              body: Obx(() {
                final localeTick = AppTranslations.localeVersion.value;
                // Logout deletes HomeController and resets the language while
                // this screen is still leaving; don't rebuild the tabs then.
                if (!Get.isRegistered<HomeController>()) {
                  return const SizedBox.shrink();
                }
                return IndexedStack(
                  key: ValueKey('dashboard_tabs_$localeTick'),
                  index: dashBoardController.selectedIndex.value,
                  children: [
                    HomeScreen(),
                    TripScreen(),
                    WalletScreen(),
                    ProfileScreen(),
                  ],
                );
              }),
              bottomNavigationBar: Container(
                decoration: BoxDecoration(
                  color: AppColors.whiteColor,
                  border: Border(top: BorderSide(color: AppColors.athensGray)),
                ),
                padding: EdgeInsets.only(top: 11.h, left: 8.w, right: 8.w),
                child: SafeArea(
                  top: false,
                  child: Obx(() {
                    // Rebuild on branding / language changes.
                    AppConstant().brandingVersion.value;
                    AppTranslations.localeVersion.value;
                    final selected = dashBoardController.selectedIndex.value;
                    final items = [
                      (IconAsset.ride, AppString.home),
                      (IconAsset.bActivity, AppString.trip),
                      (IconAsset.bWallet, AppString.wallet),
                      (IconAsset.bAccount, AppString.profile),
                    ];

                    return Row(
                      children: [
                        for (final (index, (icon, label)) in items.indexed)
                          Expanded(
                            child: _NavItem(
                              icon: icon,
                              label: label.tr,
                              color: index == selected
                                  ? AppColors.mainPrimaryColor
                                  : AppColors.santasGray,
                              onTap: () {
                                if (selected != index) {
                                  dashBoardController.selectedIndex.value =
                                      index;
                                  tapToCallAPi(index);
                                }
                              },
                            ),
                          ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 58.h,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 5.h,
          children: [
            CustomImage(image: icon, ht: 22.w, wt: 22.w, color: color),
            CommonText(
              string: label,
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w500,
              color: color,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
