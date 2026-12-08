import 'dart:async';

import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/common/widgets/app_dialog.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/commons/widgets/app_map.dart';
import 'package:e_taxi/features/home/common/widgets/map_sheet_widgets.dart';
import 'package:e_taxi/features/home/pickup_point/widgets/pickup_point_widgets.dart';
import 'package:e_taxi/utils/location_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/google_utils.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';

class PickupPointScreen extends StatefulWidget {
  const PickupPointScreen({super.key});

  @override
  State<PickupPointScreen> createState() => _PickupPointScreenState();
}

class _PickupPointScreenState extends State<PickupPointScreen> {
  Completer<GoogleMapController> _controller = Completer();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureSheet());

    if (Get.arguments != null) {
      var arg = Get.arguments;
      pickUpLatLng.value = arg['pickUpLatLng'];

      userSelectLatLng = pickUpLatLng.value;
      updateCameraPosition();

      Future.microtask(() {
        final parts = Utils().getString(
          homeController.selectedLocationModel.oAddress ?? "",
        );
        title.value = parts.first;
        subTitle.value = parts.last;
      });
    }
  }

  Future<void> updateCameraPosition() async {
    await Future.delayed(Duration(milliseconds: 500));
    GoogleMapController controller = await _controller.future;

    CameraPosition cameraPosition = CameraPosition(
      target: pickUpLatLng.value,
      zoom: 13,
    );

    await controller.animateCamera(
      CameraUpdate.newCameraPosition(cameraPosition),
    );

    await Future.delayed(Duration(seconds: 2));
    listenMap = true;
  }

  Rx<LatLng> pickUpLatLng = LatLng(0, 0).obs;

  RxString title = "".obs;
  RxString subTitle = "".obs;

  List<String> iconList = [
    IconAsset.buildingSimple,
    IconAsset.homeSimple,
    IconAsset.add,
  ];
  List<String> nameList = [
    AppString.work.tr,
    AppString.home.tr,
    AppString.addNew.tr,
  ];

  LatLng? userSelectLatLng;
  bool listenMap = false;

  Rx<String> currentAddress = "".obs;

  Future<void> updateAddress(LatLng latLng) async {
    String value = await GoogleMapUtils.latLngToLocation(latLng);

    if (value.isNotEmpty) {
      title.value = value.split("**").first;
      subTitle.value = value.split("**").last;
    }
  }

  RxBool isChangeAddress = false.obs;

  final homeController = Get.find<HomeController>();

  /// True while the user drags the map; lifts the center pin.
  final RxBool _mapMoving = false.obs;

  /// Height of the bottom sheet, used as the map's bottom padding so the
  /// pin sits in the middle of the visible map.
  final GlobalKey _sheetKey = GlobalKey();
  double _sheetHeight = 0;
  Timer? _measureTimer;

  void _measureSheet() {
    if (!mounted) return;
    final height = _sheetKey.currentContext?.size?.height;
    if (height == null || (height - _sheetHeight).abs() < 1) return;
    setState(() => _sheetHeight = height);
  }

  bool _onSheetSizeChanged(SizeChangedLayoutNotification _) {
    _measureTimer?.cancel();
    _measureTimer = Timer(Duration(milliseconds: 150), _measureSheet);
    return true;
  }

  @override
  void dispose() {
    _measureTimer?.cancel();
    super.dispose();
  }

  Future<void> _goToMyLocation() async {
    final latLng = LocationService().currentUserLatLg.value;
    if (latLng == null || !_controller.isCompleted) return;
    final controller = await _controller.future;
    controller.animateCamera(CameraUpdate.newLatLng(latLng));
  }

  String get _bookingId =>
      homeController.bookingCreateModel.value?.data?.booking?.id ?? "";

  void _onConfirm() {
    if (isChangeAddress.value == false) {
      homeController.confirmRide(
        bookingId: _bookingId,
        latLng: userSelectLatLng!,
      );
    } else {
      homeController.updatePickUpLocation(
        bookingId: _bookingId,
        address: "${title.value}, ${subTitle.value}",
        latLng: userSelectLatLng!,
      );
    }
  }

  /// Saves the pin's address under [name] and closes the dialog.
  Future<void> _saveAddress(String name) async {
    final saved = await homeController.addAddressFromPickUpScreen(
      latLng: userSelectLatLng!,
      name: name,
      address: "${title.value} ${subTitle.value}",
    );
    if (saved) {
      Future.delayed(Duration(milliseconds: 50), () {
        Navigation.pop();
        AppSnackBar.showErrorSnackBar(message: "Location saved successfully");
      });
    }
  }

  /// Saves the pin's address as Work (0), Home (1) or a named place (2).
  void _onSaveAs(int index) {
    if (index == 2) {
      final addressController = TextEditingController();
      AppDialog.commonDialog(
        childs: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CommonText(
              string: AppString.addAddress.tr,
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
            ),
            16.verticalSpace,
            CustomTextField(
              title: AppString.name.tr,
              controller: addressController,
              hintText: "Eg. Gym",
            ),
            8.verticalSpace,

            CustomTextField(
              readOnly: true,
              title: AppString.location.tr,
              controller: TextEditingController(
                text: "${title.value} ${subTitle.value}",
              ),
              hintText: "Eg. Basement, City centre complex, Bhuj, Gujrat370001",
            ),
            16.verticalSpace,

            CustomButton(
              text: AppString.addNewAddress.tr,
              onTap: () async {
                if (addressController.text.trim().length < 3) {
                  AppSnackBar.showErrorSnackBar(
                    message: AppString.addAddress.tr,
                    isError: true,
                  );
                  return;
                }
                FocusScope.of(context).unfocus();
                await _saveAddress(addressController.text.trim());
              },
            ),
          ],
        ),
      ).whenComplete(addressController.dispose);
    } else {
      AppDialog.commonDialog(
        childs: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            CommonText(
              string: AppString.areYouSureAddAddress.tr,
              softWrap: true,
              fontSize: 18.sp,
            ),

            24.verticalSpace,

            CustomButton(
              text: AppString.addNewAddress.tr,
              onTap: () => _saveAddress(index == 0 ? "Work" : "Home"),
            ),
            16.verticalSpace,
            CustomButton(
              buttonColor: AppColors.transparent,
              borderColor: AppColors.blackColor,
              text: AppString.notNow.tr,
              onTap: Get.back,
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final mapTop = MediaQuery.paddingOf(context).top + 56.h;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarBrightness: Brightness.light,
        statusBarColor: AppColors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.whiteColor,
        body: Stack(
          children: [
            Positioned.fill(
              child: Obx(
                () => AppMap(
                  padding: EdgeInsets.only(top: mapTop, bottom: _sheetHeight),
                  target: pickUpLatLng.value,
                  onMapCreated: (controller) {
                    Future.delayed(Duration(milliseconds: 500), () {
                      _controller.complete(controller);
                    });
                  },
                  onCameraMove: (position) {
                    if (listenMap) {
                      userSelectLatLng = position.target;
                      _mapMoving.value = true;
                    }
                  },
                  onCameraIdle: () async {
                    _mapMoving.value = false;
                    if (userSelectLatLng != null &&
                        userSelectLatLng != pickUpLatLng.value) {
                      isChangeAddress.value = true;
                      updateAddress(userSelectLatLng!);
                    }
                  },
                ),
              ),
            ),
            // Centered in the map area the padding leaves visible, which is
            // where the camera target is.
            Positioned(
              top: mapTop,
              bottom: _sheetHeight,
              left: 0,
              right: 0,
              child: Center(
                child: Obx(() => PickupCenterPin(lifted: _mapMoving.value)),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(20.w, 4.h, 20.w, 0),
                child: Row(
                  spacing: 10.w,
                  children: [
                    MapFloatingButton(
                      onTap: Get.back,
                      child: CustomImage(
                        image: IconAsset.back,
                        ht: 19.w,
                        wt: 19.w,
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: 36.w,
                        alignment: Alignment.centerLeft,
                        padding: EdgeInsets.symmetric(horizontal: 14.w),
                        decoration: BoxDecoration(
                          color: AppColors.whiteColor,
                          borderRadius: BorderRadius.circular(99),
                          boxShadow: mapFloatingShadow(0.24),
                        ),
                        child: CommonText(
                          string: AppString.dragMapToAdjustPickup.tr,
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.w500,
                          color: AppColors.woodsmoke,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 20.w,
              bottom: _sheetHeight + 12.h,
              child: MapFloatingButton(
                onTap: _goToMyLocation,
                child: Icon(
                  Icons.my_location_rounded,
                  size: 19.w,
                  color: AppColors.woodsmoke,
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: NotificationListener<SizeChangedLayoutNotification>(
                onNotification: _onSheetSizeChanged,
                child: SizeChangedLayoutNotifier(
                  child: KeyedSubtree(key: _sheetKey, child: _buildSheet()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSheet() {
    return MapBottomSheet(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 20.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14.h,
          children: [
            Padding(
              padding: EdgeInsets.only(top: 4.h),
              child: CommonText(
                string: AppString.doubleCheckPickupPoint.tr,
                fontSize: 19.sp,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.38,
                color: AppColors.woodsmoke,
              ),
            ),
            Obx(
              () => PickupAddressCard(
                title: title.value,
                subtitle: subTitle.value,
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10.h,
              children: [
                CommonText(
                  string: AppString.saveLocationAs.tr.toUpperCase(),
                  fontSize: 10.5.sp,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 1.26,
                  color: AppColors.manatee,
                ),
                Wrap(
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: List.generate(
                    iconList.length,
                    (index) => SaveAsChip(
                      icon: iconList[index],
                      label: nameList[index],
                      onTap: () => _onSaveAs(index),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.only(top: 4.h),
              child: Obx(
                () => SheetActionButton(
                  text: isChangeAddress.value == false
                      ? AppString.confirmPickup.tr
                      : AppString.saveUpdatePickUp.tr,
                  onTap: _onConfirm,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
