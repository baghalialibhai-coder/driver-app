import 'dart:async';

import 'package:e_taxi/features/account/controller/account_controller.dart';
import 'package:e_taxi/features/account/widgets/add_location.dart';
import 'package:e_taxi/features/account/widgets/suggetion_address.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';

class SearchAddressScreen extends StatefulWidget {
  const SearchAddressScreen({super.key});

  @override
  State<SearchAddressScreen> createState() => _SearchAddressScreenState();
}

class _SearchAddressScreenState extends State<SearchAddressScreen> {
  final accountController = Get.find<AccountController>();
  TextEditingController searchController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(title: AppString.location.tr, centerTitle: false),
      body: SafeArea(
        child: Column(
          children: [
            CustomTextField(
              controller: searchController,
              hintText: AppString.whereAreYouGoing.tr,
              suffixIcon: IconAsset.search,
              enabled: true,

              onChanged: (search) {
                if ((search).isNotEmpty) {
                  if (accountController.debounce?.isActive ?? false)
                    accountController.debounce?.cancel();
                  accountController.debounce = Timer(
                    const Duration(milliseconds: 400),
                    () {
                      accountController.searchPlace(search);
                    },
                  );
                }
              },
            ),

            16.verticalSpace,

            Expanded(
              child: Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: AppColors.whiteColor,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Obx(
                  () => accountController.searchList.isEmpty
                      ? Center(child: Text(AppString.searchHere.tr))
                      : ListView.separated(
                          separatorBuilder: (context, index) =>
                              const Divider(),
                          itemCount: accountController.searchList.length,
                          itemBuilder: (context, index) {
                            final data = accountController.searchList[index];
                            return SuggestionAddressWidget(
                              title: data.title,
                              subTitle: data.description,
                              onTap: () async {
                                searchController.text = data.title;

                                final place = await accountController
                                    .getPlaceDetails(data.placeId);

                                if (place != null) {
                                  Get.to(
                                    () => AddLocationScreen(
                                      latLng: LatLng(
                                        place.latitude,
                                        place.longitude,
                                      ),
                                      location: place.formattedAddress,
                                      name: place.name,
                                    ),
                                  );
                                }
                              },
                            );
                          },
                        ),
                ),
              ),
            ),
          ],
        ).paddingAll(16.w),
      ),
    );
  }
}
