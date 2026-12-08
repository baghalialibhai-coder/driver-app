import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/features/trip_activity/models/trip_activity_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/features/home/common/widgets/origin_destination_widget.dart';

class RideDetailsWidget extends StatelessWidget {
  const RideDetailsWidget({required this.trip, super.key});

  final Trip? trip;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigation.pushNamed(Routes.tripActivityDetailScreen, arg: trip);
      },
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: AppColors.textFieldBorderColor),
          color: AppColors.whiteColor,
        ),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CommonText(
              string:
                  "${trip?.bookingCode} | ${Utils().convertFullTime(trip?.createdAt ?? "")}",
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondaryColor,
            ),
            const Divider(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: CommonText(
                    string: RideStatus.fromApiValue(trip?.status) ==
                            RideStatus.completed
                        ? "${trip?.financial?.fareBreakdown?.totalAmount} | ${trip?.financial?.distance}Km | ${trip?.financial?.duration}"
                        : '${trip?.cancellation?.reason ?? ""}',
                    softWrap: true,
                    fontSize: 14.sp,
                  ),
                ),

                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.w),
                  decoration: BoxDecoration(
                    color: getBgColor(trip?.statusLabel ?? ""),
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                  child: CommonText(
                    string: trip?.statusLabel ?? "",
                    fontSize: 14.sp,

                    color: getTextColor(trip?.status ?? ""),
                  ),
                ),
              ],
            ),
            const Divider(),
            OriginDestinationTimeWidget(
              otitle: Utils().getString(trip?.pickupAddress ?? "").first,
              osubtitle: Utils().getString(trip?.pickupAddress ?? "").last,
              dtitle: Utils().getString(trip?.dropoffAddress ?? "").first,
              dsubtitle: Utils().getString(trip?.dropoffAddress ?? "").last,
            ),
          ],
        ),
      ),
    );
  }

  Color getTextColor(String value) {
    if (RideStatus.fromApiValue(value) == RideStatus.completed) {
      return AppColors.successColor;
    }
    if (value.toLowerCase() == "cancelled by rider") {
      return AppColors.warningColor;
    }
    return AppColors.errorColor;
  }

  Color getBgColor(String value) {
    if (RideStatus.fromApiValue(value) == RideStatus.completed) {
      return AppColors.successContainer;
    }
    if (value.toLowerCase() == "cancelled by rider") {
      return AppColors.warningBgColor;
    }
    return AppColors.errorBgColor;
  }
}

class RideDetailsLoadingWidget extends StatelessWidget {
  const RideDetailsLoadingWidget({
    required this.bgColor,
    required this.mainColor,
    super.key,
  });

  final Color mainColor;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {},
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: AppColors.textFieldBorderColor),
          color: AppColors.whiteColor,
        ),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CommonText(
              string: "#RDX7425 | Tue, 5 Aug • 2:45 PM",
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondaryColor,
            ),
            const Divider(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: CommonText(
                    string: "\$126.00 4.1 KM",
                    softWrap: true,
                    fontSize: 14.sp,
                  ),
                ),

                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.w),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                  child: CommonText(
                    string: AppString.completed.tr,
                    fontSize: 14.sp,
                    color: mainColor,
                  ),
                ),
              ],
            ),
            const Divider(),
            OriginDestinationTimeWidget(
              otitle: "Mandir ",
              osubtitle: "NEAR Surat",
              dsubtitle: "PAL AM",
              dtitle: "afasfd",
            ),
          ],
        ),
      ),
    );
  }
}
