import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/search/models/address_model.dart';
import 'package:e_taxi/features/home/search/models/place_autocomplete_model.dart';
import 'package:e_taxi/features/home/search/models/recent_place_model.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Search field state and place taps shared by the pickup and destination
/// search screens.
mixin PlaceSearchMixin<T extends StatefulWidget> on State<T> {
  final homeController = Get.find<HomeController>();

  final TextEditingController searchController = TextEditingController();

  final FocusNode searchFocus = FocusNode();

  /// Trimmed text of the search field.
  final RxString query = "".obs;

  /// A place search result was tapped.
  void onSuggestionTap(Prediction data);

  /// A place with known coordinates (recent or saved) was picked.
  void onPlacePicked({
    required String name,
    required String address,
    required LatLng latLng,
  });

  @override
  void dispose() {
    // A pending search would fill the list after this screen is gone.
    homeController.closeDebounce();
    searchController.dispose();
    searchFocus.dispose();
    super.dispose();
  }

  void onSearchChanged(String search) {
    query.value = search.trim();
    homeController.userSearchPlace(query.value);
  }

  void onSearchSubmitted(String search) {
    query.value = search.trim();
    homeController.submitPlaceSearch(query.value, onSuggestionTap);
  }

  /// Recent places already have coordinates, so no Places API call is needed.
  void onRecentPlaceTap(RecentPlace place) {
    homeController.addRecentPlace(place);
    onPlacePicked(
      name: place.name,
      address: place.address,
      latLng: place.latLng,
    );
  }

  void onSavedPlaceTap(AddressModel data) {
    onPlacePicked(
      name: data.name ?? "",
      address: data.address ?? "",
      latLng: data.latLng,
    );
  }
}
