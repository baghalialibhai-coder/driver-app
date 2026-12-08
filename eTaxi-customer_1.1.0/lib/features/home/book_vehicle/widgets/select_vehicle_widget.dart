import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/cachenetworkimage.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/features/home/book_vehicle/models/create_booking_model.dart';

/// One ride option in the "Choose a ride" list: vehicle image, name, seats,
/// optional "Fastest" badge, description, price and pickup ETA.
class SelectVehicleWidget extends StatelessWidget {
  const SelectVehicleWidget({
    required this.rideOption,
    required this.borderEnable,
    required this.onTap,
    required this.newAmount,
    this.isFastest = false,
    super.key,
  });

  final VoidCallback onTap;

  /// Whether this option is the selected one.
  final bool borderEnable;

  final RideOption? rideOption;

  final String newAmount;

  final bool isFastest;

  @override
  Widget build(BuildContext context) {
    final selected = borderEnable;
    final iconUrl = Utils.resolveNetworkImageUrl(rideOption?.icon ?? "");
    final eta = (rideOption?.estimatedTime ?? "").trim();
    final description = (rideOption?.description ?? "").trim();

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 13.w, vertical: 11.h),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryContainer : AppColors.whiteColor,
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(
            color: selected ? AppColors.mainPrimaryColor : AppColors.athensGray,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.mainPrimaryColor.withValues(alpha: 0.6),
                    offset: Offset(0, 12),
                    blurRadius: 28,
                    spreadRadius: -14,
                  ),
                ]
              : null,
        ),
        child: Row(
          spacing: 12.w,
          children: [
            Container(
              width: 76.w,
              height: 46.w,
              alignment: Alignment.center,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: selected ? AppColors.whiteColor : AppColors.surfaceGrey,
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: NetworkImageWidget(
                image: iconUrl,
                ht: 43.w,
                wt: 63.w,
                boxFit: BoxFit.contain,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3.h,
                children: [
                  Row(
                    spacing: 7.w,
                    children: [
                      Flexible(
                        child: CommonText(
                          string: rideOption?.type ?? "",
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w600,
                          color: AppColors.woodsmoke,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if ((rideOption?.capacity ?? "").isNotEmpty)
                        Row(
                          spacing: 3.w,
                          children: [
                            CustomImage(
                              image: IconAsset.seat,
                              ht: 11.w,
                              wt: 11.w,
                            ),
                            CommonText(
                              string: rideOption?.capacity ?? "",
                              fontSize: 11.5.sp,
                              color: AppColors.manatee,
                            ),
                          ],
                        ),
                      if (isFastest) _FastestBadge(),
                    ],
                  ),
                  if (description.isNotEmpty)
                    CommonText(
                      string: description,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w300,
                      color: AppColors.manatee,
                      softWrap: true,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 3.h,
              children: [
                CommonText(
                  string: Utils.formatCurrency(
                    newAmount.isNotEmpty
                        ? newAmount
                        : (rideOption?.currentPrice ?? "0"),
                  ),
                  fontSize: 15.5.sp,
                  fontWeight: FontWeight.w600,
                  color: AppColors.woodsmoke,
                ),
                if ((rideOption?.hasDiscount ?? "") == "1")
                  CommonText(
                    string: Utils.formatCurrency(
                      rideOption?.originalPrice ?? "0",
                    ),
                    fontSize: 11.5.sp,
                    color: AppColors.manatee,
                    textDecoration: TextDecoration.lineThrough,
                    decorationColor: AppColors.manatee,
                  ),
                if (eta.isNotEmpty)
                  CommonText(
                    string: AppString.timeAway.trParams({'time': eta}),
                    fontSize: 11.5.sp,
                    color: AppColors.manatee,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FastestBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: AppColors.primaryContainer,
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: CommonText(
        string: AppString.fastest.tr.toUpperCase(),
        fontSize: 9.5.sp,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.76,
        color: AppColors.mainPrimaryColor,
      ),
    );
  }
}
