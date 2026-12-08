import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/home_map/screens/home_screen.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/features/auth/screens/auth/otp_verify_screen.dart';

class CustomerOtpVerify extends StatefulWidget {
  const CustomerOtpVerify({super.key});

  @override
  State<CustomerOtpVerify> createState() => _CustomerOtpVerifyState();
}

class _CustomerOtpVerifyState extends State<CustomerOtpVerify> {
  String otp = "";
  final homeController = Get.find<HomeController>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: Utils().checkPlatForm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                height: 72.h,
                child: GestureDetector(
                  onTap: () {
                    Get.back();
                  },
                  child: Container(
                    height: 40.h,
                    width: 40.h,
                    padding: EdgeInsets.all(8.w),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.whiteColor,
                    ),
                    alignment: Alignment.center,
                    child: CustomImage(image: IconAsset.arrowLeft),
                  ),
                ),
              ),
            ),
            24.verticalSpace,
            CommonText(
              string: AppString.enterCustomerCode.tr.replaceAll(
                '@name',
                rideDataModel.value?.customer?.customerName ?? "",
              ),
              fontSize: 24.sp,
              fontWeight: FontWeight.w500,
            ),
            8.verticalSpace,
            CommonText(
              string: AppString.askRiderOtp.tr,
              color: AppColors.textCaptionColor,
            ),
            32.verticalSpace,
            OTPField(
              length: 4,
              onCompleted: (text) {
                otp = text;
              },
            ),
            32.verticalSpace,
            CustomButton(
              text: AppString.verifyAndStartTrip.tr,
              onTap: () async {
                if (otp.length == 4) {
                  final bookingId = homeController.activeBookingId().isNotEmpty
                      ? homeController.activeBookingId()
                      : (rideDataModel.value?.bookingId ??
                            rideDataModel.value?.booking?.id ??
                            "")
                          .toString();
                  final result = await homeController.updateBookingRideStatus(
                    bookingId: bookingId,
                    statusNo: RideStatus.started.code,
                    dropLatLng: LatLng(
                      double.parse(
                        rideDataModel.value?.dropoff?.latitude ?? "0",
                      ),
                      double.parse(
                        rideDataModel.value?.dropoff?.longitude ?? "0",
                      ),
                    ),
                    dropAddress: rideDataModel.value?.dropoff?.address ?? "",
                    otp: otp,
                    rideModel: rideDataModel.value,
                  );

                  if (result) {
                    homeController.rideStatus.value = RideStatus.started.code;
                    Get.back();
                  }
                } else {
                  AppSnackBar.showErrorSnackBar(
                    message: AppString.enterValidOtp.tr,
                    isError: true,
                  );
                }
              },
            ),
          ],
        ).paddingAll(16.w),
      ),
    );
  }
}
