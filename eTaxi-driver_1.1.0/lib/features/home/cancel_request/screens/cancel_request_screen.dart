import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/home_map/screens/home_screen.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';
import 'package:e_taxi/commons/widgets/checkbox_widget.dart';

class CancelRequestscreen extends StatefulWidget {
  const CancelRequestscreen({super.key});

  @override
  State<CancelRequestscreen> createState() => _CancelRequestscreenState();
}

class _CancelRequestscreenState extends State<CancelRequestscreen> {
  final List<String> reasonList = [
    AppString.passengerNotShow,
    AppString.wrongPickupLocation,
    AppString.routeBlockTrafficIssues,
    AppString.passengerTakingTooLong,
    AppString.safetyConcern,
    AppString.other,
  ];

  static const List<String> _reasonApiValues = [
    "Passenger didn’t show up",
    "Wrong Pickup Location",
    "Route Blocked / Traffic Issues",
    "Passenger Tacking to Long",
    "Safety Concern",
    "Other",
  ];

  RxInt selectedIndex = 0.obs;

  final homeController = Get.find<HomeController>();
  TextEditingController reasonController = TextEditingController();
  bool _isSubmitting = false;
  bool _isChargeReady = false;

  @override
  void initState() {
    super.initState();
    final bookingId = _bookingId;
    if (bookingId.isEmpty) {
      _isChargeReady = true;
      return;
    }
    homeController
        .prefetchCancelCharge(forceRefresh: true, bookingId: bookingId)
        .then((_) {
          if (mounted) setState(() => _isChargeReady = true);
        })
        .catchError((_) {
          if (mounted) setState(() => _isChargeReady = true);
        });
  }

  bool _hasCancelCharge(dynamic charge) =>
      HomeController.hasApplicableCancelCharge(charge);

  String _apiCancelChargeText(dynamic charge) {
    if (charge == null) return '';
    return Utils.formatCurrency(charge.toString().trim());
  }

  String _buildCancelFeeDialogMessage(dynamic charge) {
    return AppString.cancelTripFeeWarning.tr.replaceAll(
      '@amount',
      _apiCancelChargeText(charge),
    );
  }

  String get _bookingId =>
      (rideDataModel.value?.bookingId ?? rideDataModel.value?.booking?.id ?? "")
          .toString();

  Future<bool> _cancelRide(String reason) async {
    final bookingId = _bookingId;
    if (bookingId.isEmpty) {
      AppSnackBar.showErrorSnackBar(
        message: AppString.errorOccure.tr,
        isError: true,
      );
      return false;
    }

    final dropLat =
        double.tryParse(rideDataModel.value?.dropoff?.latitude ?? "") ?? 0;
    final dropLng =
        double.tryParse(rideDataModel.value?.dropoff?.longitude ?? "") ?? 0;
    final dropAddress = rideDataModel.value?.dropoff?.address ?? "";

    LogUtils.printAction(
      "CANCEL_REQUEST → API call | "
      "POST /driver/bookings/$bookingId/update-status | "
      "body: {status: ${RideStatus.cancelled.code}, dropoff_latitude: $dropLat, "
      "dropoff_longitude: $dropLng, dropoff_address: $dropAddress, "
      "reason: $reason}",
    );

    final isDone = await homeController.updateBookingRideStatus(
      bookingId: bookingId,
      statusNo: RideStatus.cancelled.code,
      dropLatLng: LatLng(dropLat, dropLng),
      dropAddress: dropAddress,
      cancelReason: reason,
    );

    LogUtils.printSuccess("CANCEL_REQUEST → API response | success: $isDone");

    if (!isDone) {
      AppSnackBar.showErrorSnackBar(
        message: AppString.errorOccure.tr,
        isError: true,
      );
    }

    return isDone;
  }

  Future<void> _performCancel(String reason) async {
    await _cancelRide(reason);
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting || !_isChargeReady) return;

    String reason = _reasonApiValues[selectedIndex.value];

    if (selectedIndex.value == reasonList.length - 1) {
      if (reasonController.text.trim().isEmpty) {
        AppSnackBar.showErrorSnackBar(
          message: AppString.pleaseSelectCancelReason.tr,
          isError: true,
        );
        return;
      }
      reason = reasonController.text.trim();
    }

    final cancelCharge = homeController.profileCancelCharge;

    LogUtils.printAction(
      "CANCEL_REQUEST → Submit tapped | "
      "bookingId: $_bookingId | "
      "profileCancelCharge: $cancelCharge | "
      "reason: $reason",
    );

    if (_hasCancelCharge(cancelCharge)) {
      _showCancelFeeDialog(reason, cancelCharge);
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      await _cancelRide(reason);
    } catch (e, st) {
      LogUtils.printError("CANCEL_REQUEST → submit failed: $e, $st");
      AppSnackBar.showErrorSnackBar(
        message: AppString.errorOccure.tr,
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showCancelFeeDialog(String reason, dynamic cancelCharge) {
    AppDialog.commonDialog(
      childs: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CommonText(
            string: AppString.cancelTrip.tr,
            fontSize: 16.sp,
            fontWeight: FontWeight.w600,
          ),
          16.verticalSpace,
          CommonText(
            string: _buildCancelFeeDialogMessage(cancelCharge),
            softWrap: true,
            textAlign: TextAlign.center,
          ),
          16.verticalSpace,
          CustomButton(
            text: AppString.goAhead.tr,
            onTap: () async {
              final navigator = Navigator.of(
                Get.overlayContext!,
                rootNavigator: true,
              );
              if (navigator.canPop()) {
                navigator.pop();
              }
              await _performCancel(reason);
            },
          ),
          12.verticalSpace,
          CustomButton(
            buttonColor: AppColors.whiteColor,
            borderColor: AppColors.mainPrimaryColor,
            text: AppString.goBack.tr,
            onTap: () {
              final navigator = Navigator.of(
                Get.overlayContext!,
                rootNavigator: true,
              );
              if (navigator.canPop()) {
                navigator.pop();
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        title: AppString.cancelRequest.tr,
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CommonText(
              string: AppString.plzSelectForCancelReason.tr,
              fontWeight: FontWeight.w500,
              color: AppColors.blackColor,
            ),
            const Divider(),
            16.verticalSpace,

            ListView.separated(
              separatorBuilder: (context, index) => 21.verticalSpace,
              shrinkWrap: true,
              itemCount: reasonList.length,
              physics: NeverScrollableScrollPhysics(),
              itemBuilder: (context, index) {
                final data = reasonList[index];
                return Obx(
                  () => TickBoxTile(
                    onTap: () {
                      selectedIndex.value = index;
                    },
                    title: data.tr,
                    isSelected: selectedIndex.value == index,
                  ),
                );
              },
            ),

            Obx(
              () => selectedIndex.value == reasonList.length - 1
                  ? CustomTextField(
                      hintText: AppString.enterYourReason.tr,
                      controller: reasonController,
                    )
                  : SizedBox.shrink(),
            ),
          ],
        ),
      ).paddingAll(16.w),
      bottomNavigationBar: SafeArea(
        bottom: Utils().checkPlatForm,

        child: Padding(
          padding: EdgeInsets.all(16.w),

          child: CustomButton(
            text: AppString.submit.tr,
            isDisabled: !_isChargeReady || _isSubmitting,
            onTap: (_isChargeReady && !_isSubmitting)
                ? () => _handleSubmit()
                : null,
          ),
        ),
      ),
    );
  }
}
