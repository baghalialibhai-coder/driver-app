import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/features/home/search/mixins/place_search_mixin.dart';
import 'package:e_taxi/features/home/search/models/place_autocomplete_model.dart';
import 'package:e_taxi/features/home/search/widgets/booking_for_sheet.dart';
import 'package:e_taxi/features/home/search/widgets/place_search_list.dart';
import 'package:e_taxi/features/home/search/widgets/place_search_widgets.dart';
import 'package:e_taxi/utils/location_utils.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class DestinationSearchScreen extends StatefulWidget {
  const DestinationSearchScreen({super.key});

  @override
  State<DestinationSearchScreen> createState() =>
      _DestinationSearchScreenState();
}

class _DestinationSearchScreenState extends State<DestinationSearchScreen>
    with PlaceSearchMixin {
  Worker? _currentAddressWorker;

  RxInt selectedUserNameIndex = 0.obs;

  @override
  void initState() {
    super.initState();
    homeController.searchList.clear();
    homeController.loadRecentPlaces();
    // Destination picked on home (saved place) but pickup still unknown.
    searchController.text = homeController.selectedLocationModel.dName ?? "";
    query.value = searchController.text.trim();

    // Location may still be resolving; use it as pickup once it arrives,
    // unless the user has already chosen one.
    _currentAddressWorker = ever(LocationService().currentAddress, (_) {
      if (!homeController.hasOrigin &&
          homeController.setOriginFromCurrentLocation() &&
          mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _currentAddressWorker?.dispose();
    super.dispose();
  }

  int get _selectedUserNameId => homeController.userNameList.isEmpty
      ? 0
      : homeController.userNameList[selectedUserNameIndex.value].id ?? 0;

  Future<void> _pickOrigin() async {
    // Drop destination results so the pickup screen opens on recent places.
    // Done here, not in its initState: changing observables while the new
    // route builds would rebuild this screen's Obx mid-build.
    homeController.searchList.clear();
    await Navigation.pushNamed(Routes.pickupSearchScreen);
    if (!mounted) return;
    homeController.searchList.clear();
    setState(() {});
    // Back without picking a pickup stays here instead of reopening it.
    if (homeController.hasOrigin && homeController.hasDestination) {
      homeController.openBookVehicle(_selectedUserNameId);
    }
  }

  /// Opens ride selection when both ends are set, otherwise asks for pickup.
  void _continueIfReady() {
    if (!homeController.hasDestination) return;
    if (homeController.hasOrigin) {
      homeController.openBookVehicle(_selectedUserNameId);
    } else {
      _pickOrigin();
    }
  }

  /// Keyboard search button: when the text is the destination already
  /// picked, continues; otherwise picks the top result or searches.
  @override
  void onSearchSubmitted(String search) {
    final text = search.trim();
    if (homeController.hasDestination &&
        text.isNotEmpty &&
        (homeController.selectedLocationModel.dName ?? "").trim() == text) {
      query.value = text;
      homeController.closeDebounce();
      homeController.searchList.clear();
      _continueIfReady();
      return;
    }
    super.onSearchSubmitted(search);
  }

  @override
  Future<void> onSuggestionTap(Prediction data) async {
    searchController.text = data.title;
    final isSet = await homeController.selectSearchedPlace(
      isOrigin: false,
      place: data,
    );
    if (isSet && mounted) _continueIfReady();
  }

  @override
  void onPlacePicked({
    required String name,
    required String address,
    required LatLng latLng,
  }) {
    FocusScope.of(context).unfocus();
    homeController.closeDebounce();
    homeController.searchList.clear();
    searchController.text = name;
    query.value = name.trim();
    homeController.setSelectedLocation(
      isOrigin: false,
      address: address,
      latLng: latLng,
      name: name,
    );
    _continueIfReady();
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
                  title: AppString.planYourRide.tr,
                  onBack: Get.back,
                  trailing: BookingForChip(
                    selectedUserNameIndex: selectedUserNameIndex,
                  ),
                ),
                RouteInputCard(
                  origin: homeController.selectedLocationModel.oAddress ?? "",
                  originHint: AppString.setPickupLocation.tr,
                  onOriginTap: _pickOrigin,
                  controller: searchController,
                  focusNode: searchFocus,
                  onChanged: onSearchChanged,
                  onSubmitted: onSearchSubmitted,
                ),
                Expanded(
                  child: PlaceSearchList(
                    query: query,
                    onSuggestionTap: onSuggestionTap,
                    onRecentTap: onRecentPlaceTap,
                    onSavedTap: onSavedPlaceTap,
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
