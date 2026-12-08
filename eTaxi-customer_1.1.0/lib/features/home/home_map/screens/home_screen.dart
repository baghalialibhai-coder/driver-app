import 'dart:async';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/cachenetworkimage.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/commons/widgets/app_map.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:e_taxi/core/notification/firebase_notification_service.dart';
import 'package:e_taxi/utils/location_utils.dart';
import 'package:e_taxi/core/network/socket_channel.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/features/home/common/widgets/app_dialog.dart';
import 'package:e_taxi/features/home/home_map/widgets/home_widgets.dart';
import 'package:e_taxi/features/home/search/models/address_model.dart';
import 'package:e_taxi/features/profile/controller/profile_controller.dart';
import 'package:e_taxi/features/wallet/controller/wallet_controller.dart';
import 'package:e_taxi/features/dashboard/controller/dahboard_controller.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  /// Soft update Skip — survives HomeScreen rebuilds (dashboard Obx / locale).
  static bool _softUpdateSkippedThisSession = false;

  Completer<GoogleMapController> _controller = Completer<GoogleMapController>();

  LatLng demoLaeLong = LatLng(0, 0);
  bool _mapHasUserLocation = false;
  bool _isUpdateDialogVisible = false;

  bool _isValidLatLng(LatLng location) =>
      location.latitude != 0 || location.longitude != 0;

  LatLng get _mapTarget {
    final live = LocationService().currentUserLatLg.value;
    if (live != null && _isValidLatLng(live)) return live;
    if (_isValidLatLng(demoLaeLong)) return demoLaeLong;
    return const LatLng(21.1702, 72.8311);
  }

  void _refreshMapForLocation(LatLng location) {
    final hasLocation = _isValidLatLng(location);
    if (_mapHasUserLocation == hasLocation || !mounted) return;

    if (hasLocation && !_mapHasUserLocation) {
      _controller = Completer<GoogleMapController>();
      _hasAutoCentered = false;
    }
    setState(() => _mapHasUserLocation = hasLocation);
  }

  void setLocationFromLocal() {
    final parts = AppPreference.getString(AppPreference.location).split("@");
    final lat = double.tryParse(parts.first);
    final lng = double.tryParse(parts.last);
    if (lat == null || lng == null) return;

    demoLaeLong = LatLng(lat, lng);
    _mapHasUserLocation = _isValidLatLng(demoLaeLong);
    setState(() {});
  }

  bool _hasAutoCentered = false;

  void _onLocationReady(LatLng location, {bool moveCamera = false}) {
    if (!_isValidLatLng(location)) return;

    demoLaeLong = location;
    _refreshMapForLocation(location);
    if (mounted) setState(() {});

    if (moveCamera || !_hasAutoCentered) {
      _hasAutoCentered = true;
      _centerCameraOn(location);
    }
  }

  Future<void> _moveToCurrentLocation() async {
    final location = await LocationService().getCurrentLocation();
    if (location != null) {
      _onLocationReady(location, moveCamera: true);
    }
  }

  Worker? _locationWorker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showAppUpdateDialogIfNeeded();
    });

    Future.microtask(() {
      setLocationFromLocal();

      final existingLocation = LocationService().currentUserLatLg.value;
      if (existingLocation != null) {
        _onLocationReady(existingLocation, moveCamera: true);
      }

      _locationWorker = ever(LocationService().currentUserLatLg, (
        LatLng? latLng,
      ) {
        if (latLng != null) {
          _onLocationReady(latLng);
        }
      });

      LocationService().initialize(isopenSetting: true).then((_) async {
        var location = LocationService().currentUserLatLg.value;
        location ??= await LocationService().getCurrentLocation();
        if (location != null) {
          _onLocationReady(location, moveCamera: true);
        }

        // After login only: ask notification once location dialog is done.
        if (FireBaseNotification.askAfterLogin) {
          FireBaseNotification.askAfterLogin = false;
          await FireBaseNotification().notificationPermission();
        }
      });
    });
  }

  Future<void> _showAppUpdateDialogIfNeeded({bool fromResume = false}) async {
    if (!mounted || _isUpdateDialogVisible) return;

    final updateAvailable = await Utils.isAppUpdateAvailable();
    if (!updateAvailable) return;

    final isForce = Utils.isForceUpdateEnabled();

    // Soft: once per app session after show/Skip — ignore resume & rebuilds.
    if (!isForce) {
      if (fromResume || _softUpdateSkippedThisSession) return;
    }

    if (!mounted) return;
    _isUpdateDialogVisible = true;
    // Mark soft as handled before await so dashboard rebuild can't open a 2nd dialog.
    if (!isForce) {
      _softUpdateSkippedThisSession = true;
    }

    final primary = AppColors.mainPrimaryColor;
    final title =
        (isForce ? AppString.updateRequired : AppString.updateAvailable).tr;
    final message =
        (isForce
                ? AppString.updateRequiredMessage
                : AppString.updateAvailableMessage)
            .tr;

    await AppDialog.commonDialog(
      barrierDismissible: !isForce,
      barrierColor: AppColors.black54,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
      childs: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.refresh_rounded, size: 48.sp, color: primary),
          16.verticalSpace,
          CommonText(
            string: title,
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
            textAlign: TextAlign.center,
          ),
          8.verticalSpace,
          CommonText(
            string: message,
            fontSize: 14.sp,
            color: AppColors.textCaptionColor,
            softWrap: true,
            textAlign: TextAlign.center,
          ),
          20.verticalSpace,
          CustomButton(
            text: AppString.updateNow.tr,
            buttonColor: primary,
            textColor: AppColors.whiteColor,
            onTap: () {
              if (!isForce) {
                _softUpdateSkippedThisSession = true;
              }
              Utils.openAppStore();
              if (!isForce) {
                Get.back();
              }
            },
          ),
          if (!isForce) ...[
            12.verticalSpace,
            CustomButton(
              text: AppString.skip.tr,
              buttonColor: AppColors.whiteColor,
              textColor: primary,
              borderColor: primary,
              onTap: () {
                _softUpdateSkippedThisSession = true;
                Get.back();
              },
            ),
          ],
        ],
      ),
    );

    _isUpdateDialogVisible = false;
    if (!isForce) {
      _softUpdateSkippedThisSession = true;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    LogUtils.printAction("------ $state _______");

    if (state == AppLifecycleState.resumed) {
      LocationService().permissionStreamStart().then((value) {
        final location = LocationService().currentUserLatLg.value;
        if (location != null) {
          _onLocationReady(location, moveCamera: true);
        }
      });
      SocketChannelService().ensureConnected();
      _showAppUpdateDialogIfNeeded(fromResume: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _locationWorker?.dispose();
    super.dispose();
  }

  Future<void> _centerCameraOn(LatLng post) async {
    try {
      final controller = await _controller.future;
      await controller.animateCamera(
        CameraUpdate.newCameraPosition(CameraPosition(target: post, zoom: 13)),
      );
    } catch (e) {
      LogUtils.printAction("Camera update error: $e");
    }
  }

  final homeController = Get.find<HomeController>();

  final profileController = Get.find<ProfileController>();
  final walletController = Get.find<WalletController>();

  /// Height of the bottom sheet, used to pad the map and place the
  /// current-location button above it.
  final RxDouble _sheetHeight = 0.0.obs;

  void _openTab(int index) {
    Get.find<DashBoardController>().selectedIndex.value = index;
  }

  Future<void> _onRefresh() async {
    homeController.getUserNameList();
    homeController.getAddress();
    final location = LocationService().currentUserLatLg.value;
    await homeController.getBanner(
      lat: location?.latitude,
      lng: location?.longitude,
    );
  }

  void _openDestinationSearch() {
    homeController.startTripSearch();
    Navigation.pushNamed(Routes.destinationSearchScreen);
  }

  /// A saved place is the destination. The destination screen opens with it
  /// filled in; when the pickup (current location) is known, vehicle
  /// selection opens on top of it, so back still lets the user change pickup.
  void _onSavedPlaceTap(AddressModel data) {
    homeController.startTripSearch();
    homeController.setSelectedLocation(
      isOrigin: false,
      address: data.address ?? "",
      latLng: data.latLng,
      name: data.name ?? "",
    );
    Navigation.pushNamed(Routes.destinationSearchScreen);
    if (homeController.hasOrigin) {
      homeController.openBookVehicle(homeController.defaultUserNameId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteGrey,
      body: LayoutBuilder(
        builder: (context, constraints) => Stack(
          children: [
            Positioned.fill(
              child: Obx(() {
                final target = _mapTarget;
                return AppMap(
                  key: ValueKey(
                    _mapHasUserLocation ? 'map_located' : 'map_waiting',
                  ),
                  padding: EdgeInsets.only(
                    top: 64.h,
                    bottom: _sheetHeight.value,
                  ),
                  target: target,
                  zoom: 13,
                  onMapCreated: (controller) {
                    if (!_controller.isCompleted) {
                      _controller.complete(controller);
                    }
                    final location = LocationService().currentUserLatLg.value;
                    if (location != null && _isValidLatLng(location)) {
                      _onLocationReady(location, moveCamera: true);
                    } else if (_isValidLatLng(demoLaeLong)) {
                      _centerCameraOn(demoLaeLong);
                    }
                  },
                  gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{}
                    ..add(
                      Factory<PanGestureRecognizer>(
                        () =>
                            PanGestureRecognizer()
                              ..onUpdate = (dragUpdateDetails) {},
                      ),
                    )
                    ..add(
                      Factory<ScaleGestureRecognizer>(
                        () =>
                            ScaleGestureRecognizer()
                              ..onStart = (dragUpdateDetails) {},
                      ),
                    )
                    ..add(
                      Factory<TapGestureRecognizer>(
                        () => TapGestureRecognizer(),
                      ),
                    )
                    ..add(
                      Factory<VerticalDragGestureRecognizer>(
                        () =>
                            VerticalDragGestureRecognizer()
                              ..onDown = (dragUpdateDetails) {},
                      ),
                    ),
                );
              }),
            ),
            Positioned(
              top: 8.h,
              left: 20.w,
              right: 20.w,
              child: Obx(
                () => HomeTopBar(
                  walletBalance: Utils.formatCurrency(
                    walletController
                        .walletModel
                        .value
                        ?.data
                        ?.walletInfo
                        ?.availableBalance
                        ?.toString(),
                  ),
                  onMenuTap: () => _openTab(3),
                  onWalletTap: () {
                    _openTab(2);
                    walletController.getWalletData();
                  },
                  onNotificationTap: () =>
                      Navigation.pushNamed(Routes.notificationScreen),
                ),
              ),
            ),
            Obx(
              () => Positioned(
                right: 20.w,
                bottom: _sheetHeight.value + 16.h,
                child: HomeFloatingButton(
                  onTap: _moveToCurrentLocation,
                  child: CustomImage(
                    image: IconAsset.currentLocation,
                    ht: 44.w,
                    wt: 44.w,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: MeasureSize(
                onChange: (size) => _sheetHeight.value = size.height,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight * .62,
                  ),
                  child: RefreshIndicator(
                    onRefresh: _onRefresh,
                    child: Obx(
                      () => HomeBottomSheet(
                        userName: profileController.userModel.value?.name ?? "",
                        profilePhoto:
                            profileController.userModel.value?.profilePhoto ??
                            "",
                        addresses: homeController.userAddressList.toList(),
                        onSearchTap: _openDestinationSearch,
                        onAddressTap: _onSavedPlaceTap,
                        footer: _buildBanners(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget? _buildBanners() {
    final firstRow = homeController.bannerModel.value?.data?.firstRow ?? [];
    final secondRow = homeController.bannerModel.value?.data?.secondRow ?? [];
    if (firstRow.isEmpty && secondRow.isEmpty) return null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 8.h,
      children: [
        if (firstRow.isNotEmpty)
          SizedBox(
            height: 140.h,
            child: ListView.separated(
              separatorBuilder: (context, index) => 12.horizontalSpace,
              scrollDirection: Axis.horizontal,
              itemCount: firstRow.length,
              itemBuilder: (context, index) {
                final data = firstRow[index];
                return SizedBox(
                  width: 156.w,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () {
                          if ((data.link?.url ?? "").isNotEmpty) {
                            Utils().launchWeb(data.link?.url ?? "");
                          }
                        },
                        child: NetworkImageWidget(
                          radius: 12.r,
                          image: data.imageUrl ?? "",
                          ht: 90.h,
                          wt: 156.w,
                          boxFit: BoxFit.fill,
                        ),
                      ),
                      SizedBox(
                        height: 50.h,
                        child: CommonText(
                          string: data.description ?? '',
                          maxLines: 2,
                          softWrap: true,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        if (secondRow.isNotEmpty)
          CarouselSlider(
            items: secondRow
                .map(
                  (e) => GestureDetector(
                    onTap: () {
                      if ((e.link?.url ?? "").isNotEmpty) {
                        Utils().launchWeb(e.link?.url ?? "");
                      }
                    },
                    child: NetworkImageWidget(
                      ht: 170.h,
                      radius: 12.r,
                      image: e.imageUrl ?? "",
                      boxFit: BoxFit.fill,
                      wt: double.infinity,
                    ),
                  ),
                )
                .toList(),
            options: CarouselOptions(
              padEnds: false,
              height: 170.h,
              clipBehavior: Clip.antiAlias,
              enlargeCenterPage: false,
              autoPlay: true,
              viewportFraction: 1,
              autoPlayInterval: Duration(seconds: 3),
              autoPlayAnimationDuration: Duration(milliseconds: 800),
            ),
          ),
      ],
    );
  }
}
