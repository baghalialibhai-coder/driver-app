import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/features/subscription/controller/subscription_controller.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/features/account/controller/account_controller.dart';
import 'package:e_taxi/features/account/models/user_model.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/common/models/new_ride_model.dart';
import 'package:e_taxi/features/home/home_map/widgets/drawer_screen.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shimmer/shimmer.dart';

import 'package:e_taxi/utils/location_utils.dart';
import 'package:e_taxi/core/network/socket_channel.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/dialog.dart';
import 'package:e_taxi/features/trip_activity/controller/trip_activity_controller.dart';
import 'package:e_taxi/features/wallet/controller/wallet_controller.dart';
import 'package:e_taxi/features/wallet/models/earning_transaction_mode.dart';
import 'package:e_taxi/features/home/home_map/widgets/go_online_button.dart';
import 'package:e_taxi/features/home/common/widgets/icon_widget.dart';
import 'package:e_taxi/features/home/common/widgets/list_tile_widget.dart';
import 'package:e_taxi/features/home/common/widgets/origin_destination_widget.dart';
import 'package:e_taxi/features/home/common/widgets/progress_widget.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

Rxn<NewRideModel> rideDataModel = Rxn<NewRideModel>();
NewRideModel rideDataTempModel = NewRideModel();

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final Completer<GoogleMapController> _controller =
      Completer<GoogleMapController>();

  static bool _softUpdateHandledThisSession = false;

  LatLng demoLaeLong = LatLng(0, 0);

  Rxn<LatLng> currentUser = Rxn<LatLng>();

  Future<void> cameraPositionUpdate(LatLng post) async {
    GoogleMapController controller = await _controller.future;

    CameraPosition cameraPosition = CameraPosition(target: post, zoom: 13);

    await controller.animateCamera(
      CameraUpdate.newCameraPosition(cameraPosition),
    );
  }

  final accountController = Get.put(AccountController());
  final homeController = Get.put(HomeController(), permanent: true);
  final tripController = Get.put(TripController());

  DateTime _lastApiCall = DateTime.now().subtract(Duration(seconds: 30));

  bool cameraUpdate = false;

  final walletController = Get.put(WalletController());
  // Loaded with the home screen so the drawer knows whether to show the
  // Subscription item (`is_enabled`) before it is first opened.
  final subscriptionController = SubscriptionController.instance
    ..getPlans(silent: true);
  RxBool isLoadingMap = false.obs;
  bool driverLocationApiFirstTime = true;
  bool _updateDialogShown = false;

  void _updateDriverMarker(LatLng position) {
    _marker.value.removeWhere((element) => element.markerId.value == "driver");
    _marker.value.add(
      Marker(
        markerId: MarkerId("driver"),
        icon: Utils().customIcon ?? BitmapDescriptor.defaultMarker,
        position: position,
      ),
    );
    _marker.refresh();
  }

  void getLocation() {
    var value = AppPreference.getString(AppPreference.location);
    if (value.isNotEmpty) {
      demoLaeLong = LatLng(
        double.parse(value.split("@").first),
        double.parse(value.split("@").last),
      );
      currentUser.value = demoLaeLong;
      _updateDriverMarker(demoLaeLong);
    }
  }

  void _seedWalletBalanceIfNeeded(String? balance) {
    if (balance == null || balance.isEmpty) return;
    final existing =
        walletController.recentTransactionList.value?.data?.currentBalance;
    if (existing != null) return;

    walletController.recentTransactionList.value = EarningTransactionModel(
      success: true,
      data: Data(currentBalance: balance),
    );
  }

  Future<void> _applyMapLocation(
    LatLng position, {
    bool animateCamera = true,
  }) async {
    currentUser.value = position;
    _updateDriverMarker(position);
    if (animateCamera && !cameraUpdate) {
      await cameraPositionUpdate(position);
      cameraUpdate = true;
    } else if (animateCamera) {
      await cameraPositionUpdate(position);
    }
  }

  void _attachLocationListener() {
    _locationSubscription?.cancel();
    _locationSubscription = LocationService().currentUserLatLg.listen((event) {
      if (event != null) {
        currentUser.value = LatLng(event.latitude, event.longitude);
        _updateDriverMarker(currentUser.value!);
        if (cameraUpdate == false) {
          cameraPositionUpdate(currentUser.value!);
          cameraUpdate = true;
        }
        DateTime now = DateTime.now();
        if (now.difference(_lastApiCall).inSeconds >= 20 ||
            driverLocationApiFirstTime) {
          final isDriverOnline =
              homeController.isOnline.value ||
              (accountController.userModel.value?.isOnline ?? "0") == "1";
          if (!isDriverOnline) return;

          log(":::: driver ");

          driverLocationApiFirstTime = false;
          _lastApiCall = now;
          LatLng latLng = LatLng(event.latitude, event.longitude);
          homeController.updateDriverLocation(latLng);
        }
      }
    });
  }

  StreamSubscription<LatLng?>? _locationSubscription;
  Worker? _rideRequestSheetWorker;

  @override
  void initState() {
    super.initState();
    final hasActiveBooking = AppPreference.getString(
      AppPreference.activeBookingId,
    ).trim().isNotEmpty;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      if (!hasActiveBooking) {
        homeController.prepareForNextRide();
      }

      final pendingSheetStarted =
          !hasActiveBooking &&
          homeController.recoverPendingRideFromLocalImmediate();
      if (!pendingSheetStarted) {
        final existingId = HomeController.resolveBookingId(rideDataTempModel);
        final keepPending =
            existingId.isNotEmpty &&
            homeController.remainingSecondsFor(existingId) > 0 &&
            !homeController.shouldIgnoreStaleRideRequest(existingId);
        if (keepPending) {
          if (homeController.isRideAvailable.value != 1) {
            homeController.isRideAvailable.value = 1;
            homeController.update();
          }
        } else if (!hasActiveBooking) {
          rideDataTempModel = NewRideModel();
        }
      }

      _rideRequestSheetWorker?.dispose();
      _rideRequestSheetWorker = ever<int>(homeController.isRideAvailable, (_) {
        if (!mounted) return;
        WidgetsBinding.instance.addPostFrameCallback((__) {
          if (mounted) setState(() {});
        });
      });

      try {
        homeController.ensureRideRequestPipelineReady();

        final prefOnline = AppPreference.getBoolean(
          AppPreference.driverIsOnline,
        );
        homeController.isOnline.value = prefOnline;
        final cached = AppPreference.getProfileData();
        if (cached.isNotEmpty) {
          accountController.userModel.value = UserModel.fromJson(
            jsonDecode(cached),
          );
          accountController.userModel.update((val) {
            val?.isOnline = prefOnline ? '1' : '0';
          });
          _seedWalletBalanceIfNeeded(
            accountController.userModel.value?.wallet?.balance,
          );
        }
      } catch (_) {}

      if (mounted) setState(() {});

      unawaited(
        _bootstrapHomeAfterFirstFrame(
          hasActiveBooking: hasActiveBooking,
          pendingSheetStarted: pendingSheetStarted,
        ),
      );
    });

    getLocation();

    unawaited(walletController.getWalletTransaction());
    unawaited(
      Utils().ensureMapMarkersReady().then((_) {
        final pos = currentUser.value ?? demoLaeLong;
        if (pos.latitude != 0 || pos.longitude != 0) {
          _updateDriverMarker(pos);
        }
      }),
    );

    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_showAppUpdateDialogIfNeeded());
    });
  }

  Future<void> _bootstrapHomeAfterFirstFrame({
    required bool hasActiveBooking,
    required bool pendingSheetStarted,
  }) async {
    if (!mounted) return;

    final restoredLocal = hasActiveBooking
        ? await homeController.restoreActiveRideFromLocal(openMap: true)
        : false;

    final profileFuture = accountController.getUserData(
      checkDocument: true,
      rideRedirect: true,
    );
    final performanceFuture = accountController.getPerformanceData();

    final locationService = LocationService();
    final locationFuture = locationService.initialize(
      isopenSetting: false,
      requestIfNeeded: true,
    );

    final locationGranted = await locationFuture;
    final liveLocation = LocationService().currentUserLatLg.value;
    if (liveLocation != null) {
      await _applyMapLocation(liveLocation);
    }
    _attachLocationListener();

    await Future.wait([profileFuture, performanceFuture]);
    if (!mounted) return;

    final prefOnline = AppPreference.getBoolean(AppPreference.driverIsOnline);
    if (!prefOnline) {
      homeController.isOnline.value = false;
      accountController.userModel.update((val) {
        val?.isOnline = '0';
      });
    } else {
      homeController.isOnline.value =
          (accountController.userModel.value?.isOnline ?? '0') == '1';
    }

    _seedWalletBalanceIfNeeded(
      accountController.userModel.value?.wallet?.balance,
    );

    if (!homeController.hasActiveOngoingRide) {
      final route = Get.currentRoute;
      if (route == Routes.mapNavigationScreen ||
          route == Routes.otpVerifyScreen ||
          route == Routes.customerOtpVerify) {
        Navigation.popUntilRoute(Routes.homeScreen);
      }
      if (!pendingSheetStarted) {
        unawaited(homeController.recoverPendingRideOnAppOpen());
      }
    } else if (!restoredLocal ||
        HomeController.resolveBookingId(rideDataModel.value).isNotEmpty) {
      homeController.ensureMapNavigationOpen(
        delay: const Duration(milliseconds: 150),
      );
    }

    await _ensureOfflineWithoutBackgroundPermission();

    if (!locationGranted) {
      await _syncOnlineStatusWithLocationPermission();
    }

    isOpen = false;
    if (mounted) setState(() {});

    _draggableController.addListener(() {
      if (!_draggableController.isAttached) return;
      final size = _draggableController.size;

      final shouldCollapse = size <= 0.15;
      if (shouldCollapse != showBottomSheet.value) {
        showBottomSheet.value = shouldCollapse;
      }
    });
  }

  Future<void> _showAppUpdateDialogIfNeeded() async {
    if (!mounted || _updateDialogShown) return;
    if (!await Utils().isAppUpdateAvailable()) return;

    final isForce = Utils().isForceUpdateEnabled();
    if (!isForce && _softUpdateHandledThisSession) return;

    _updateDialogShown = true;
    if (!isForce) _softUpdateHandledThisSession = true;

    final primaryColor =
        AppColors.parseHexColor(Constants().appPrimaryColor) ??
        AppColors.mainPrimaryColor;

    await AppDialog.commonDialog(
      barrierDismiss: !isForce,
      childs: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.refresh_rounded, size: 64.w, color: primaryColor),
          16.verticalSpace,
          CommonText(
            string: isForce
                ? AppString.updateRequired.tr
                : AppString.updateAvailable.tr,
            fontSize: 18.sp,
            fontWeight: FontWeight.w700,
            textAlign: TextAlign.center,
          ),
          8.verticalSpace,
          CommonText(
            string: isForce
                ? AppString.updateRequiredMessage.tr
                : AppString.updateAvailableMessage.tr,
            fontSize: 14.sp,
            fontWeight: FontWeight.w400,
            color: AppColors.greyColor,
            textAlign: TextAlign.center,
            softWrap: true,
          ),
          20.verticalSpace,
          CustomButton(
            text: AppString.updateNow.tr,
            buttonColor: primaryColor,
            textColor: AppColors.whiteColor,
            onTap: () {
              Utils().openAppStore();
            },
          ),
          if (!isForce) ...[
            12.verticalSpace,
            CustomButton(
              text: AppString.skip.tr,
              buttonColor: AppColors.whiteColor,
              textColor: primaryColor,
              borderColor: primaryColor,
              onTap: () => Get.back(),
            ),
          ],
        ],
      ),
    );

    _updateDialogShown = false;
  }

  bool isOpen = true;

  Future<void> _syncOnlineStatusWithLocationPermission() async {
    await _ensureOfflineWithoutBackgroundPermission();
  }

  Future<void> _ensureOfflineWithoutBackgroundPermission() async {
    final locationService = LocationService();
    if (await locationService.hasBackgroundLocationPermission()) return;

    final isOnlineOnServer =
        (accountController.userModel.value?.isOnline ?? "0") == "1";
    if (!isOnlineOnServer && !homeController.isOnline.value) return;

    homeController.isOnline.value = false;
    AppPreference.setBoolean(AppPreference.driverIsOnline, value: false);
    accountController.userModel.update((val) {
      val?.isOnline = "0";
    });

    await homeController.userOnlineOffline(
      locationService.currentUserLatLg.value ?? LatLng(0, 0),
      onlineOffline: 0,
    );
    accountController.userModel.refresh();
  }

  LatLng? _latLngFromStoredPreference() {
    final value = AppPreference.getString(AppPreference.location);
    if (value.isEmpty) return null;
    final parts = value.split('@');
    if (parts.length != 2) return null;
    final lat = double.tryParse(parts.first);
    final lng = double.tryParse(parts.last);
    if (lat == null || lng == null) return null;
    return LatLng(lat, lng);
  }

  Future<void> _handleGoOnline() async {
    final locationService = LocationService();
    homeController.handleLoading(true);

    try {
      var hasForeground = await locationService
          .hasForegroundLocationPermission();
      if (!hasForeground) {
        homeController.handleLoading(false);
        final granted = await locationService.ensureLocationPermission(
          requestSystemDialog: false,
          showCustomDialogOnFailure: true,
        );
        if (!granted) return;

        homeController.handleLoading(true);
        hasForeground = true;
      }

      var hasBackground = await locationService
          .hasBackgroundLocationPermission();
      if (!hasBackground) {
        homeController.handleLoading(false);
        hasBackground = await locationService
            .ensureBackgroundPermissionForOnline();
        if (!hasBackground) return;
        homeController.handleLoading(true);
      }

      locationService.isLocationGranted.value = true;

      LatLng? latLng =
          locationService.currentUserLatLg.value ??
          currentUser.value ??
          _latLngFromStoredPreference();

      unawaited(locationService.refreshPermissionState(contiCheck: true));

      if (latLng == null || (latLng.latitude == 0 && latLng.longitude == 0)) {
        await locationService.getCurrentLocation(requestIfNeeded: false);
        latLng =
            locationService.currentUserLatLg.value ??
            currentUser.value ??
            _latLngFromStoredPreference();
      }

      if (latLng == null || (latLng.latitude == 0 && latLng.longitude == 0)) {
        return;
      }

      currentUser.value = latLng;
      _updateDriverMarker(latLng);
      unawaited(cameraPositionUpdate(latLng));
      cameraUpdate = true;

      homeController.handleLoading(false);
      await homeController.userOnlineOffline(
        latLng,
        onlineOffline: 1,
        showLoading: false,
        optimistic: true,
      );
      accountController.userModel.refresh();
      if (mounted) setState(() {});
    } finally {
      homeController.handleLoading(false);
    }
  }

  Future<void> _handleGoOffline() async {
    final latLng = LocationService().currentUserLatLg.value ?? LatLng(0, 0);
    await homeController.userOnlineOffline(latLng, onlineOffline: 0);
    accountController.userModel.refresh();
    if (mounted) setState(() {});
  }

  void _expandOnlineBottomSheet() {
    showBottomSheet.value = false;
    void animate() {
      if (!_draggableController.isAttached) return;
      _draggableController.animateTo(
        1.0,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }

    if (_draggableController.isAttached) {
      animate();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => animate());
    }
  }

  void _collapseOnlineBottomSheet() {
    void animate() {
      if (!_draggableController.isAttached) return;
      _draggableController.animateTo(
        0.14,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }

    if (_draggableController.isAttached) {
      animate();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => animate());
    }
  }

  Future<void> _tryAutoGoOnlineAfterPermission() async {
    final locationService = LocationService();
    if (locationService.isInitialPermissionFlow) return;
    if (!locationService.pendingGoOnlineAfterPermission) return;

    await locationService.refreshPermissionState(contiCheck: true);

    if (!await locationService.hasBackgroundLocationPermission()) {
      locationService.pendingGoOnlineAfterPermission = false;
      return;
    }

    locationService.pendingGoOnlineAfterPermission = false;
    await _handleGoOnline();
    if (mounted) setState(() {});
  }

  bool _isEffectivelyOffline(bool locationGranted) {
    return !homeController.isOnline.value;
  }

  @override
  Future<void> didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state == AppLifecycleState.resumed) {
      isOpen = true;
      LocationService()
          .initialize(
            isopenSetting: false,
            contiCheck: true,
            requestIfNeeded: false,
          )
          .then((_) async {
            if (LocationService().currentUserLatLg.value != null) {
              final latLng = LocationService().currentUserLatLg.value!;
              cameraPositionUpdate(latLng);
              _updateDriverMarker(latLng);
            }

            await _tryAutoGoOnlineAfterPermission();

            if (mounted) setState(() {});
          });

      SocketChannelService().ensureConnected();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(homeController.recoverPendingRideOnAppOpen());
      });

      try {
        await accountController.getPerformanceData();
      } catch (_) {}

      unawaited(() async {
        if (await Utils().isForceUpdateRequired()) {
          await _showAppUpdateDialogIfNeeded();
        }
      }());
    } else if (state == AppLifecycleState.inactive) {
    } else if (state == AppLifecycleState.paused) {
      isOpen = false;
    } else if (state == AppLifecycleState.detached) {}
  }

  @override
  void dispose() {
    _rideRequestSheetWorker?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _locationSubscription?.cancel();
    LocationService().dispose();
    super.dispose();
  }

  RxBool showBottomSheet = true.obs;

  final DraggableScrollableController _draggableController =
      DraggableScrollableController();

  GlobalKey<ScaffoldState> _drGk = GlobalKey();

  Rx<Set<Marker>> _marker = Rx<Set<Marker>>({});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _drGk,
      drawer: DrawerScreen(),
      body: SafeArea(
        bottom: Utils().checkPlatForm,
        child: SizedBox(
          height: Get.height,
          width: Get.width,
          child: Obx(
            () => Stack(
              children: [
                isLoadingMap.value
                    ? Shimmer.fromColors(
                        baseColor: AppColors.grey300Color,
                        highlightColor: AppColors.grey50Color,
                        child: Container(
                          height: Get.height,
                          width: Get.width,
                          color: AppColors.whiteColor,
                        ),
                      )
                    : Obx(
                        () => GoogleMap(
                          compassEnabled: false,
                          initialCameraPosition: CameraPosition(
                            target: currentUser.value ?? demoLaeLong,
                            zoom: 13,
                          ),
                          onMapCreated: (controller) {
                            if (!_controller.isCompleted) {
                              _controller.complete(controller);
                            }
                            final target = currentUser.value ?? demoLaeLong;
                            if (target.latitude != 0 || target.longitude != 0) {
                              unawaited(cameraPositionUpdate(target));
                            }
                          },

                          onCameraMove: (position) {},
                          zoomControlsEnabled: false,
                          myLocationEnabled: true,
                          myLocationButtonEnabled: true,

                          onCameraIdle: () {},
                          mapType: MapType.normal,
                          markers: _marker.value,
                        ),
                      ),
                Obx(() {
                  final locationGranted =
                      LocationService().isLocationGranted.value;
                  return _isEffectivelyOffline(locationGranted)
                      ? Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: Container(
                            height: Get.height,
                            width: double.infinity,
                            padding: EdgeInsets.only(top: 92.h),
                            color: AppColors.whiteGrey.withValues(alpha: .8),
                            child: CustomScrollView(
                              slivers: [
                                SliverToBoxAdapter(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      CustomImage(
                                        image: ImagesAsset.offLineSvg,
                                        ht: 155.h,
                                      ),
                                      32.verticalSpace,
                                      CommonText(
                                        string: AppString.youAreOffline.tr,
                                        fontSize: 22.sp,
                                        fontWeight: FontWeight.w500,
                                        textAlign: TextAlign.center,
                                      ).paddingSymmetric(horizontal: 16.w),
                                      8.verticalSpace,
                                      CommonText(
                                        string:
                                            AppString.goOnlineToStartService.tr,
                                        fontWeight: FontWeight.w500,
                                        fontSize: 18.sp,
                                        color: AppColors.bodyText,
                                        softWrap: true,
                                        textAlign: TextAlign.center,
                                      ).paddingSymmetric(horizontal: 16.w),
                                      32.verticalSpace,
                                    ],
                                  ),
                                ),
                                SliverPersistentHeader(
                                  floating: true,
                                  pinned: true,
                                  delegate: _PinnedHeaderDelegate(
                                    child: GoOnlineButton(
                                      onTap: _handleGoOnline,
                                      bgColor: AppColors.successColor,
                                    ),
                                    minHeight: 100.h,
                                    maxHeight: 100.h,
                                  ),
                                ),
                                SliverToBoxAdapter(
                                  child: Container(
                                    margin: EdgeInsets.only(top: 24.h),
                                    padding: EdgeInsets.all(16.w),
                                    width: double.infinity,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.vertical(
                                        top: Radius.circular(12.r),
                                      ),
                                      color: AppColors.whiteColor,
                                    ),
                                    child: SingleChildScrollView(
                                      child: Obx(
                                        () => Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Container(
                                              height: 8.w,
                                              width: 40.w,
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(12.r),
                                                color: AppColors.greyColor,
                                              ),
                                            ),
                                            16.verticalSpace,
                                            Container(
                                              padding: EdgeInsets.all(16.w),
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(8.r),
                                                color: AppColors.whiteGrey,
                                              ),
                                              child: Column(
                                                children: [
                                                  IntrinsicHeight(
                                                    child: Row(
                                                      children: [
                                                        Expanded(
                                                          child: titleBody(
                                                            "${accountController.userModel.value?.statistics?.totalTimeOnline ?? ""} hr",
                                                            AppString
                                                                .timeOnline
                                                                .tr,
                                                          ),
                                                        ),
                                                        VerticalDivider(
                                                          color: AppColors
                                                              .textFieldBorderColor,
                                                        ),
                                                        Expanded(
                                                          child: titleBody(
                                                            "${accountController.userModel.value?.statistics?.totalRide ?? "0"}",
                                                            AppString
                                                                .totalRide
                                                                .tr,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  Divider(
                                                    color: AppColors
                                                        .textFieldBorderColor,
                                                  ).paddingSymmetric(
                                                    vertical: 8.h,
                                                  ),

                                                  IntrinsicHeight(
                                                    child: Row(
                                                      children: [
                                                        Expanded(
                                                          child: titleBody(
                                                            "${accountController.userModel.value?.statistics?.totalRideCompleted ?? "0"}",
                                                            AppString
                                                                .completed
                                                                .tr,
                                                          ),
                                                        ),
                                                        VerticalDivider(
                                                          color: AppColors
                                                              .textFieldBorderColor,
                                                        ),
                                                        Expanded(
                                                          child: titleBody(
                                                            "${accountController.userModel.value?.statistics?.completionRate ?? "0"}",
                                                            AppString
                                                                .completionRate
                                                                .tr,
                                                          ),
                                                        ),
                                                        VerticalDivider(
                                                          color: AppColors
                                                              .textFieldBorderColor,
                                                        ),
                                                        Expanded(
                                                          child: titleBody(
                                                            accountController
                                                                .driverAvgRating,
                                                            AppString
                                                                .avgRating
                                                                .tr,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),

                                            if ((accountController
                                                        .userModel
                                                        .value
                                                        ?.recentBookings ??
                                                    [])
                                                .isNotEmpty)
                                              Align(
                                                alignment: Alignment.centerLeft,
                                                child:
                                                    CommonText(
                                                      string: AppString
                                                          .recentTrip
                                                          .tr,
                                                      textAlign:
                                                          TextAlign.start,
                                                      fontSize: 16.sp,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ).paddingSymmetric(
                                                      vertical: 16.h,
                                                    ),
                                              ),
                                            if ((accountController
                                                        .userModel
                                                        .value
                                                        ?.recentBookings ??
                                                    [])
                                                .isNotEmpty)
                                              containerBorder(
                                                child: Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.center,
                                                  children: [
                                                    CustomImage(
                                                      image:
                                                          ImagesAsset.location,
                                                      ht: 24.h,
                                                      wt: 24.w,
                                                    ),
                                                    12.horizontalSpace,
                                                    Expanded(
                                                      child: titleBody(
                                                        "${accountController.userModel.value?.recentBookings?.first.dropoffAddress}",
                                                        "${Utils().stringToTime(accountController.userModel.value?.recentBookings?.first.startedAt ?? "")} | ${accountController.userModel.value?.recentBookings?.first.actualDistance ?? "0"} KM",
                                                        alignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                      ),
                                                    ),
                                                    12.horizontalSpace,
                                                    CommonText(
                                                      string:
                                                          Utils.formatCurrency(
                                                            accountController
                                                                .userModel
                                                                .value
                                                                ?.recentBookings
                                                                ?.first
                                                                .totalAmount,
                                                          ),
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 16.sp,
                                                    ),
                                                  ],
                                                ),
                                                ht: 12,
                                                vt: 8,
                                                color: AppColors.whiteGrey,
                                              ),

                                            CustomButton(
                                              text: AppString
                                                  .seeAllRideActivity
                                                  .tr,
                                              buttonColor: AppColors.whiteGrey,
                                              sufixIconWidget: true,
                                              onTap: () {
                                                Navigation.pushNamed(
                                                  Routes.tripActivityScreen,
                                                );
                                              },
                                            ).paddingOnly(
                                              bottom: 8.h,
                                              top: 16.h,
                                            ),

                                            Align(
                                              alignment: Alignment.centerLeft,
                                              child:
                                                  CommonText(
                                                    string: AppString
                                                        .hotspotArea
                                                        .tr,
                                                    textAlign: TextAlign.start,
                                                    fontSize: 16.sp,
                                                    fontWeight: FontWeight.w500,
                                                  ).paddingSymmetric(
                                                    vertical: 16.h,
                                                  ),
                                            ),

                                            containerBorder(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  CommonText(
                                                    string:
                                                        "${accountController.userModel.value?.statistics?.hotspotArea?.zoneName ?? ""}",
                                                    fontSize: 14.sp,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                  4.verticalSpace,
                                                  CommonText(
                                                    string:
                                                        "Peak Hours: ${accountController.userModel.value?.statistics?.hotspotArea?.peakHours ?? ""}",
                                                    fontSize: 12.sp,
                                                    fontWeight: FontWeight.w400,
                                                  ),
                                                  16.verticalSpace,
                                                  CommonText(
                                                    string: AppString
                                                        .goOnlineToHotspot
                                                        .tr,
                                                    fontSize: 12.sp,
                                                    fontWeight: FontWeight.w400,
                                                    color: AppColors
                                                        .textCaptionColor,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            24.verticalSpace,
                                            Obx(
                                              () =>
                                                  accountController
                                                          .userModel
                                                          .value
                                                          ?.nightRidersBonus !=
                                                      null
                                                  ? containerBorder(
                                                      child: Row(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                CommonText(
                                                                  string:
                                                                      "${accountController.userModel.value?.nightRidersBonus?.title ?? ""}",
                                                                  fontSize:
                                                                      14.sp,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w500,
                                                                ),
                                                                4.verticalSpace,
                                                                CommonText(
                                                                  string:
                                                                      "${accountController.userModel.value?.nightRidersBonus?.description ?? ""}",
                                                                  fontSize:
                                                                      12.sp,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w400,
                                                                  softWrap:
                                                                      true,
                                                                ),
                                                                4.verticalSpace,
                                                              ],
                                                            ),
                                                          ),
                                                          Container(
                                                            padding:
                                                                EdgeInsets.all(
                                                                  12.w,
                                                                ).copyWith(
                                                                  right: 8.w,
                                                                ),
                                                            decoration: BoxDecoration(
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    30.r,
                                                                  ),

                                                              boxShadow: [
                                                                BoxShadow(
                                                                  blurRadius:
                                                                      10,
                                                                  spreadRadius:
                                                                      1,
                                                                  color: AppColors
                                                                      .mainPrimaryColor
                                                                      .withValues(
                                                                        alpha:
                                                                            .08,
                                                                      ),
                                                                ),
                                                              ],
                                                            ),
                                                            alignment: Alignment
                                                                .center,
                                                            child: CustomImage(
                                                              image: ImagesAsset
                                                                  .carStar,
                                                              ht: 64.w,
                                                              wt: 63.w,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    )
                                                  : SizedBox.shrink(),
                                            ),
                                            100.verticalSpace,
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : DraggableScrollableSheet(
                          initialChildSize: 0.14,
                          minChildSize: 0.14,
                          maxChildSize: 1.0,
                          controller: _draggableController,

                          builder: (context, scrollController) {
                            return Container(
                              padding: EdgeInsets.all(16.w),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(16.r),
                                ),
                                color: AppColors.whiteColor,
                              ),
                              child: Obx(() {
                                final onlineStatusHeader = Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      height: 10.h,
                                      width: 10.h,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: AppColors.successColor,
                                      ),
                                    ),
                                    4.horizontalSpace,
                                    CommonText(
                                      string: AppString.youAreOnline.tr,
                                      color: AppColors.successColor,
                                      fontWeight: FontWeight.w500,
                                      fontSize: 14.sp,
                                    ),
                                  ],
                                );

                                return CustomScrollView(
                                  controller: scrollController,
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  slivers: [
                                    SliverToBoxAdapter(
                                      child: GestureDetector(
                                        onTap: showBottomSheet.value
                                            ? _expandOnlineBottomSheet
                                            : null,
                                        behavior: HitTestBehavior.opaque,
                                        child: Column(
                                          children: [
                                            onlineStatusHeader,
                                            if (showBottomSheet.value) ...[
                                              Row(
                                                children: [
                                                  Card(
                                                    margin: EdgeInsets.zero,
                                                    color: AppColors.whiteColor,
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            100,
                                                          ),
                                                    ),
                                                    child: Container(
                                                      padding: EdgeInsets.all(
                                                        4.w,
                                                      ),
                                                      margin: EdgeInsets.all(
                                                        4.w,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: AppColors
                                                            .mainPrimaryColor,
                                                        shape: BoxShape.circle,
                                                      ),
                                                      child: CustomImage(
                                                        image: ImagesAsset
                                                            .drivingCar,
                                                        color: AppColors
                                                            .titleTextColor,
                                                      ),
                                                    ),
                                                  ),
                                                  8.horizontalSpace,
                                                  Expanded(
                                                    child: CommonText(
                                                      string: AppString
                                                          .lookingForRide
                                                          .tr,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      fontSize: 16.sp,
                                                    ),
                                                  ),
                                                  CustomImage(
                                                    image: IconAsset.arrowUpSvg,
                                                    ht: 28.h,
                                                    wt: 28.h,
                                                  ),
                                                ],
                                              ),
                                            ] else ...[
                                              16.verticalSpace,
                                              GestureDetector(
                                                onTap:
                                                    _collapseOnlineBottomSheet,
                                                child: Container(
                                                  height: 8.w,
                                                  width: 40.w,
                                                  decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12.r,
                                                        ),
                                                    color: AppColors.greyColor,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                    SliverToBoxAdapter(
                                      child: Padding(
                                        padding: EdgeInsets.only(top: 24.h),
                                        child: Obx(
                                          () => Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              Container(
                                                padding: EdgeInsets.all(16.w),
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        8.r,
                                                      ),
                                                  color: AppColors.whiteGrey,
                                                ),
                                                child: Column(
                                                  children: [
                                                    IntrinsicHeight(
                                                      child: Row(
                                                        children: [
                                                          Expanded(
                                                            child: titleBody(
                                                              "${accountController.userModel.value?.statistics?.totalTimeOnline ?? ""} hr",
                                                              AppString
                                                                  .timeOnline
                                                                  .tr,
                                                            ),
                                                          ),
                                                          VerticalDivider(
                                                            color: AppColors
                                                                .textFieldBorderColor,
                                                          ),
                                                          Expanded(
                                                            child: titleBody(
                                                              "${accountController.userModel.value?.statistics?.totalRide ?? "0"}",
                                                              AppString
                                                                  .totalRide
                                                                  .tr,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    Divider(
                                                      color: AppColors
                                                          .textFieldBorderColor,
                                                    ).paddingSymmetric(
                                                      vertical: 8.h,
                                                    ),

                                                    IntrinsicHeight(
                                                      child: Row(
                                                        children: [
                                                          Expanded(
                                                            child: titleBody(
                                                              "${accountController.userModel.value?.statistics?.totalRideCompleted ?? "0"}",
                                                              AppString
                                                                  .completed
                                                                  .tr,
                                                            ),
                                                          ),
                                                          VerticalDivider(
                                                            color: AppColors
                                                                .textFieldBorderColor,
                                                          ),
                                                          Expanded(
                                                            child: titleBody(
                                                              "${accountController.userModel.value?.statistics?.completionRate ?? "0"}",
                                                              AppString
                                                                  .completionRate
                                                                  .tr,
                                                            ),
                                                          ),
                                                          VerticalDivider(
                                                            color: AppColors
                                                                .textFieldBorderColor,
                                                          ),
                                                          Expanded(
                                                            child: titleBody(
                                                              accountController
                                                                  .driverAvgRating,
                                                              AppString
                                                                  .avgRating
                                                                  .tr,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),

                                              Align(
                                                alignment: Alignment.centerLeft,
                                                child:
                                                    CommonText(
                                                      string: AppString
                                                          .recentTrip
                                                          .tr,
                                                      textAlign:
                                                          TextAlign.start,
                                                      fontSize: 16.sp,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ).paddingSymmetric(
                                                      vertical: 16.h,
                                                    ),
                                              ),
                                              containerBorder(
                                                child: Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.center,
                                                  children: [
                                                    CustomImage(
                                                      image:
                                                          ImagesAsset.location,
                                                      ht: 24.h,
                                                      wt: 24.w,
                                                    ),
                                                    12.horizontalSpace,
                                                    Expanded(
                                                      child: titleBody(
                                                        "${Utils().getString(accountController.userModel.value?.statistics?.recentTrip?.dropoffAddress ?? "").first}",
                                                        "${Utils().stringToTime("${accountController.userModel.value?.statistics?.recentTrip?.completedAt ?? ""}")} | ${accountController.userModel.value?.statistics?.recentTrip?.distance ?? "0"} km",

                                                        alignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                      ),
                                                    ),
                                                    12.horizontalSpace,
                                                    CommonText(
                                                      string: Utils.formatCurrency(
                                                        "${accountController.userModel.value?.statistics?.recentTrip?.totalAmount ?? "0"}",
                                                      ),
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 16.sp,
                                                    ),
                                                  ],
                                                ),
                                                ht: 12,
                                                vt: 8,
                                                color: AppColors.whiteGrey,
                                              ),

                                              CustomButton(
                                                text: AppString
                                                    .seeAllRideActivity
                                                    .tr,
                                                buttonColor:
                                                    AppColors.whiteGrey,
                                                sufixIconWidget: true,
                                                onTap: () {
                                                  Navigation.pushNamed(
                                                    Routes.tripActivityScreen,
                                                  );
                                                },
                                              ).paddingOnly(
                                                bottom: 8.h,
                                                top: 16.h,
                                              ),

                                              Align(
                                                alignment: Alignment.centerLeft,
                                                child:
                                                    CommonText(
                                                      string: AppString
                                                          .hotspotArea
                                                          .tr,
                                                      textAlign:
                                                          TextAlign.start,
                                                      fontSize: 16.sp,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ).paddingSymmetric(
                                                      vertical: 16.h,
                                                    ),
                                              ),

                                              containerBorder(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    CommonText(
                                                      string:
                                                          "${accountController.userModel.value?.statistics?.hotspotArea?.zoneName ?? ""}",
                                                      fontSize: 14.sp,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                    4.verticalSpace,
                                                    CommonText(
                                                      string:
                                                          "Peak Hours: ${accountController.userModel.value?.statistics?.hotspotArea?.peakHours ?? ""}",
                                                      fontSize: 12.sp,
                                                      fontWeight:
                                                          FontWeight.w400,
                                                    ),
                                                    16.verticalSpace,
                                                    CommonText(
                                                      string: AppString
                                                          .goOnlineToHotspot
                                                          .tr,
                                                      fontSize: 12.sp,
                                                      fontWeight:
                                                          FontWeight.w400,
                                                    ),
                                                  ],
                                                ),
                                              ),

                                              Align(
                                                alignment: Alignment.centerLeft,
                                                child:
                                                    CommonText(
                                                      string: AppString
                                                          .weeklyGoal
                                                          .tr,
                                                      textAlign:
                                                          TextAlign.start,
                                                      fontSize: 16.sp,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ).paddingSymmetric(
                                                      vertical: 16.h,
                                                    ),
                                              ),

                                              Obx(
                                                () =>
                                                    accountController
                                                            .userModel
                                                            .value
                                                            ?.weeklyGoal !=
                                                        null
                                                    ? containerBorder(
                                                        child: Row(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Expanded(
                                                              child: Column(
                                                                crossAxisAlignment:
                                                                    CrossAxisAlignment
                                                                        .start,
                                                                children: [
                                                                  CommonText(
                                                                    string: AppString
                                                                        .earnWeeklyTarget
                                                                        .tr
                                                                        .replaceAll(
                                                                          '@amount',
                                                                          Utils.formatCurrency(
                                                                            accountController.userModel.value?.weeklyGoal?.targetAmount ??
                                                                                "0",
                                                                          ),
                                                                        ),
                                                                    fontSize:
                                                                        14.sp,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w500,
                                                                  ),
                                                                  4.verticalSpace,
                                                                  CommonText(
                                                                    string: AppString
                                                                        .weeklyGoalBonusHint
                                                                        .tr
                                                                        .replaceAll(
                                                                          '@amount',
                                                                          Utils.formatCurrency(
                                                                            "${accountController.userModel.value?.weeklyGoal?.bonusAmount}",
                                                                          ),
                                                                        ),
                                                                    fontSize:
                                                                        12.sp,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w400,
                                                                    softWrap:
                                                                        true,
                                                                  ),
                                                                  4.verticalSpace,
                                                                  CommonText(
                                                                    string: AppString
                                                                        .goOnlineToHotspot
                                                                        .tr,
                                                                    fontSize:
                                                                        12.sp,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w400,
                                                                    color: AppColors
                                                                        .textCaptionColor,
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                            Container(
                                                              height: 72.w,
                                                              width: 72.w,
                                                              child: CustomCircularProgress(
                                                                size: 70.w,
                                                                title: Utils.formatCurrency(
                                                                  accountController
                                                                          .userModel
                                                                          .value
                                                                          ?.weeklyGoal
                                                                          ?.bonusAmount ??
                                                                      "0",
                                                                ),

                                                                progressValue:
                                                                    ((num.parse(
                                                                              accountController.userModel.value?.weeklyGoal?.currentEarnings ??
                                                                                  '0',
                                                                            )) /
                                                                            (num.parse(
                                                                              accountController.userModel.value?.weeklyGoal?.bonusAmount ??
                                                                                  '0',
                                                                            )))
                                                                        .clamp(
                                                                          0,
                                                                          1,
                                                                        ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      )
                                                    : SizedBox.shrink(),
                                              ),

                                              GoOnlineButton(
                                                onTap: _handleGoOffline,
                                                bgColor: AppColors.errorColor,
                                                title: AppString.goOffline.tr,
                                              ).paddingSymmetric(
                                                vertical: 16.h,
                                              ),

                                              Obx(
                                                () =>
                                                    accountController
                                                            .userModel
                                                            .value
                                                            ?.nightRidersBonus !=
                                                        null
                                                    ? containerBorder(
                                                        child: Row(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Expanded(
                                                              child: Column(
                                                                crossAxisAlignment:
                                                                    CrossAxisAlignment
                                                                        .start,
                                                                children: [
                                                                  CommonText(
                                                                    string:
                                                                        "${accountController.userModel.value?.nightRidersBonus?.title ?? ""}",
                                                                    fontSize:
                                                                        14.sp,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w500,
                                                                  ),
                                                                  4.verticalSpace,
                                                                  CommonText(
                                                                    string:
                                                                        "${accountController.userModel.value?.nightRidersBonus?.description ?? ""}",
                                                                    fontSize:
                                                                        12.sp,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w400,
                                                                    softWrap:
                                                                        true,
                                                                  ),
                                                                  4.verticalSpace,
                                                                ],
                                                              ),
                                                            ),
                                                            Container(
                                                              padding:
                                                                  EdgeInsets.all(
                                                                    12.w,
                                                                  ).copyWith(
                                                                    right: 8.w,
                                                                  ),
                                                              decoration: BoxDecoration(
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      30.r,
                                                                    ),

                                                                boxShadow: [
                                                                  BoxShadow(
                                                                    blurRadius:
                                                                        10,
                                                                    spreadRadius:
                                                                        1,
                                                                    color: AppColors
                                                                        .mainPrimaryColor
                                                                        .withValues(
                                                                          alpha:
                                                                              .08,
                                                                        ),
                                                                  ),
                                                                ],
                                                              ),
                                                              alignment:
                                                                  Alignment
                                                                      .center,
                                                              child: CustomImage(
                                                                image:
                                                                    ImagesAsset
                                                                        .carStar,
                                                                ht: 64.w,
                                                                wt: 63.w,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      )
                                                    : SizedBox.shrink(),
                                              ),
                                              16.verticalSpace,
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }),
                            );
                          },
                        );
                }),
                Obx(() {
                  final epoch = homeController.pendingRideUiEpoch.value;
                  final bookingId = HomeController.resolveBookingId(
                    rideDataTempModel,
                  );
                  return homeController.isRideAvailable.value == 1
                      ? DraggableScrollableSheet(
                          key: ValueKey('ride_request_${bookingId}_$epoch'),
                          initialChildSize: 0.5,
                          minChildSize: 0.5,
                          maxChildSize: .5,
                          builder: (context, scrollController) {
                            NewRideModel? data = rideDataTempModel;
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  padding: EdgeInsets.all(16.w),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(16.r),
                                    ),
                                    color: AppColors.whiteGrey,
                                  ),
                                  child: SingleChildScrollView(
                                    child: Column(
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            CommonText(
                                              string: AppString.rideRequest.tr,
                                              fontWeight: FontWeight.w500,
                                              fontSize: 16.sp,
                                            ),
                                            IconWidgets(
                                              onTap: () {
                                                homeController
                                                    .dismissPendingRideRequest(
                                                      bookingId:
                                                          HomeController.resolveBookingId(
                                                            data,
                                                          ),
                                                    );
                                                setState(() {});
                                              },
                                              icon: IconAsset.close,
                                              ht: 40.w,
                                              bgColor: AppColors.whiteGrey,
                                            ),
                                          ],
                                        ),
                                        Divider(
                                          color: AppColors.textFieldBorderColor,
                                        ),
                                        16.verticalSpace,
                                        ListTileWidget(
                                          title:
                                              data.customer?.customerName ?? "",
                                          image:
                                              data.customerProfilePhoto ?? "",
                                          trailing: Utils.formatCurrency(
                                            data.booking?.estimatedFare,
                                          ),
                                          bodyWidget: Row(
                                            children: [
                                              Icon(
                                                Icons.star,
                                                color:
                                                    AppColors.mainPrimaryColor,
                                                size: 15,
                                              ),
                                              CommonText(
                                                string:
                                                    "${data.customer?.customerRating ?? "0"}",
                                              ),
                                              CommonText(
                                                string:
                                                    "  ${data.customer?.distanceToCustomer ?? "0"} KM (${data.customer?.etaToCustomer ?? ""})",
                                                color: AppColors.bodyText,
                                              ),
                                            ],
                                          ),
                                        ),
                                        24.verticalSpace,

                                        OriginDestinationTimeWidget(
                                          otitle:
                                              "${Utils().getString(data.pickup?.address ?? "").first}",
                                          osubtitle:
                                              "${Utils().getString(data.pickup?.address ?? "").last}",
                                          dtitle:
                                              "${Utils().getString(data.dropoff?.address ?? "").first}",
                                          dsubtitle:
                                              "${Utils().getString(data.dropoff?.address ?? "").last}",
                                          child: Row(
                                            children: [
                                              CommonText(
                                                string:
                                                    "${data.tripDetails?.distance ?? "0"} Km",
                                              ),
                                              Container(
                                                height: 12.sp,
                                                width: 1,
                                                color: AppColors.titleTextColor,
                                                margin: EdgeInsets.symmetric(
                                                  horizontal: 3.w,
                                                ),
                                              ),
                                              CommonText(
                                                string:
                                                    "${data.tripDetails?.duration ?? "0"} Min",
                                              ),
                                            ],
                                          ),
                                        ),
                                        CustomButton(
                                          text: AppString.acceptTrip.tr,
                                          onTap: () async {
                                            final normalized = homeController
                                                .normalizeRideModel(data);
                                            await homeController
                                                .updateBookingRideStatus(
                                                  bookingId:
                                                      HomeController.resolveBookingId(
                                                        normalized,
                                                      ),
                                                  statusNo:
                                                      RideStatus.accepted.code,
                                                  dropLatLng: LatLng(
                                                    double.parse(
                                                      normalized
                                                              .dropoff
                                                              ?.latitude ??
                                                          "0",
                                                    ),
                                                    double.parse(
                                                      normalized
                                                              .dropoff
                                                              ?.longitude ??
                                                          "0",
                                                    ),
                                                  ),
                                                  dropAddress:
                                                      normalized
                                                          .dropoff
                                                          ?.address ??
                                                      "",
                                                  rideModel: normalized,
                                                );
                                          },
                                        ).paddingSymmetric(vertical: 24.h),
                                      ],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: -56.h,
                                  left: 0,
                                  right: 0,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      44.horizontalSpace,
                                      GestureDetector(
                                        onTap: () {},
                                        child: Container(
                                          height: 84.h,
                                          width: 84.h,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: AppColors.mainPrimaryColor,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              CustomImage(
                                                image: IconAsset.timer,
                                              ),
                                              Obx(
                                                () => CommonText(
                                                  string: homeController
                                                      .remainingSecondsFor(
                                                        HomeController.resolveBookingId(
                                                          data,
                                                        ),
                                                      )
                                                      .toString(),
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 16.sp,
                                                ),
                                              ),
                                              CommonText(
                                                string: AppString.sec.tr,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 16.sp,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      44.horizontalSpace,
                                    ],
                                  ).paddingSymmetric(horizontal: 16.w),
                                ),
                              ],
                            );
                          },
                        )
                      : SizedBox.shrink();
                }),
                Positioned(
                  top: 24.h,
                  left: 16.w,
                  right: 16.w,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconWidgets(
                        icon: IconAsset.menu,
                        onTap: () {
                          LogUtils.printAction("::::${_drGk.currentState?.isDrawerOpen}");
                          if (_drGk.currentState?.isDrawerOpen == false) {
                            _drGk.currentState?.openDrawer();
                          }
                        },
                      ),
                      GestureDetector(
                        onTap: () {
                          Navigation.pushNamed(Routes.earningScreen, arg: 1);
                        },
                        child: Container(
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24.r),
                            border: Border.all(
                              color: AppColors.whiteColor,
                              width: 2,
                            ),
                            color: AppColors.blackColor,
                          ),
                          child: Obx(
                            () => Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CommonText(
                                  string: Utils.formatCurrency(
                                    walletController
                                        .recentTransactionList
                                        .value
                                        ?.data
                                        ?.currentBalance
                                        .toString(),
                                  ),
                                  color: AppColors.mainPrimaryColor,
                                  fontWeight: FontWeight.w500,
                                ),
                                4.horizontalSpace,
                                CustomImage(
                                  image: IconAsset.arrowDown,
                                  ht: 24.w,
                                  wt: 24.w,
                                  color: AppColors.mainPrimaryColor,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 30.w),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget titleBody(
    title,
    body, {
    CrossAxisAlignment alignment = CrossAxisAlignment.center,
  }) {
    return Column(
      crossAxisAlignment: alignment,
      children: [
        CommonText(string: title, fontSize: 16.sp, fontWeight: FontWeight.w500),
        CommonText(
          string: body,
          color: AppColors.textSecondaryColor,
          fontWeight: FontWeight.w400,
          fontSize: 12.sp,
        ),
      ],
    );
  }

  Widget containerBorder({
    required Widget child,
    double ht = 16,
    double vt = 16,
    Color? color = AppColors.whiteColor,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: ht.w, vertical: vt.w),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: AppColors.textFieldBorderColor),
        color: color,
      ),
      child: child,
    );
  }
}

class _PinnedHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double minHeight;
  final double maxHeight;
  final Widget child;

  _PinnedHeaderDelegate({
    required this.minHeight,
    required this.maxHeight,
    required this.child,
  });

  @override
  double get minExtent => minHeight;

  @override
  double get maxExtent => maxHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Center(child: child);
  }

  @override
  bool shouldRebuild(_PinnedHeaderDelegate oldDelegate) {
    return maxHeight != oldDelegate.maxHeight ||
        minHeight != oldDelegate.minHeight ||
        child != oldDelegate.child;
  }
}
