import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/common/widgets/ride_widgets.dart';
import 'package:e_taxi/features/home/search/mixins/place_search_mixin.dart';
import 'package:e_taxi/features/home/search/models/place_autocomplete_model.dart';
import 'package:e_taxi/features/home/search/widgets/add_address_sheet.dart';
import 'package:e_taxi/features/home/search/widgets/place_search_list.dart';
import 'package:e_taxi/features/home/search/widgets/place_search_widgets.dart';
import 'package:e_taxi/utils/location_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class PickupSearchScreen extends StatefulWidget {
  const PickupSearchScreen({super.key});

  @override
  State<PickupSearchScreen> createState() => _PickupSearchScreenState();
}

class _PickupSearchScreenState extends State<PickupSearchScreen>
    with PlaceSearchMixin {
  @override
  Future<void> onSuggestionTap(Prediction data) async {
    FocusScope.of(context).unfocus();
    final isSet = await homeController.selectSearchedPlace(
      isOrigin: true,
      place: data,
    );
    if (isSet && mounted) Navigation.pop();
  }

  @override
  void onPlacePicked({
    required String name,
    required String address,
    required LatLng latLng,
  }) {
    homeController.setSelectedLocation(
      isOrigin: true,
      name: name,
      address: address,
      latLng: latLng,
    );
    Navigation.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteColor,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PlaceSearchHeader(
                  title: AppString.setPickupLocation.tr,
                  onBack: Get.back,
                ),
                PlaceSearchCard(
                  child: Row(
                    spacing: 12.w,
                    children: [
                      SizedBox(
                        width: 16.w,
                        child: Center(
                          child: PlaceSquareMarker(color: AppColors.woodsmoke),
                        ),
                      ),
                      Expanded(
                        child: PlaceSearchField(
                          controller: searchController,
                          focusNode: searchFocus,
                          hintText: AppString.enterPickupLocation.tr,
                          onChanged: onSearchChanged,
                          onSubmitted: onSearchSubmitted,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PlaceSearchList(
                    query: query,
                    onSuggestionTap: onSuggestionTap,
                    onRecentTap: onRecentPlaceTap,
                    onSavedTap: onSavedPlaceTap,
                    leading: [
                      8.verticalSpace,
                      _CurrentLocationTile(onPicked: Navigation.pop),
                    ],
                    trailing: [
                      PlaceListTile(
                        icon: IconAsset.moreAdd,
                        title: AppString.addAddress.tr,
                        subtitle: "",
                        onTap: AddAddressSheet.show,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            PlaceDetailsLoader(),
          ],
        ),
      ),
    );
  }
}

/// "Current location" row. Sets the pickup to the device location, or asks
/// for the location when it isn't known yet.
class _CurrentLocationTile extends StatelessWidget {
  const _CurrentLocationTile({required this.onPicked});

  final VoidCallback onPicked;

  @override
  Widget build(BuildContext context) {
    final homeController = Get.find<HomeController>();
    return Obx(() {
      final address = LocationService().currentAddress.value;
      if (address.isEmpty) {
        return PlaceListTile(
          icon: IconAsset.currentLocation,
          title: AppString.getCurrentLocation.tr,
          subtitle: "",
          onTap: () async {
            final location = await LocationService().getCurrentLocation();
            if (location == null) {
              AppSnackBar.showErrorSnackBar(
                message: AppString.turnOnLocation.tr,
                isError: true,
              );
            }
          },
        );
      }
      return PlaceListTile(
        icon: IconAsset.currentLocation,
        title: AppString.currentLocation.tr,
        subtitle: address,
        onTap: () {
          if (homeController.setOriginFromCurrentLocation()) {
            onPicked();
          } else {
            AppSnackBar.showErrorSnackBar(
              message: AppString.turnOnLocation.tr,
              isError: true,
            );
          }
        },
      );
    });
  }
}
