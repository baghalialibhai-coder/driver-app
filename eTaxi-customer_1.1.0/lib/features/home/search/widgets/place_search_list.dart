import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/search/models/address_model.dart';
import 'package:e_taxi/features/home/search/models/place_autocomplete_model.dart';
import 'package:e_taxi/features/home/search/models/recent_place_model.dart';
import 'package:e_taxi/features/home/search/widgets/place_search_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// Place list under a search field: search results while [query] has text,
/// "No places found" when the search came back empty, and recent + saved
/// places otherwise.
class PlaceSearchList extends StatelessWidget {
  const PlaceSearchList({
    super.key,
    required this.query,
    required this.onSuggestionTap,
    required this.onRecentTap,
    required this.onSavedTap,
    this.leading = const [],
    this.trailing = const [],
  });

  /// Trimmed text of the search field.
  final RxString query;
  final ValueChanged<Prediction> onSuggestionTap;
  final ValueChanged<RecentPlace> onRecentTap;
  final ValueChanged<AddressModel> onSavedTap;

  /// Shown above recent & saved places (not while searching).
  final List<Widget> leading;

  /// Shown below recent & saved places (not while searching).
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final homeController = Get.find<HomeController>();
    final bottom = MediaQuery.paddingOf(context).bottom + 16.h;

    return Obx(() {
      final query = this.query.value;
      final results = homeController.searchList;

      if (query.isNotEmpty && results.isNotEmpty) {
        return ListView.builder(
          padding: EdgeInsets.only(bottom: bottom),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          itemCount: results.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return PlaceSectionLabel(text: AppString.searchResults.tr);
            }
            final data = results[index - 1];
            return PlaceListTile(
              icon: IconAsset.placePin,
              title: data.title,
              subtitle: data.description ?? "",
              onTap: () => onSuggestionTap(data),
            );
          },
        );
      }

      if (homeController.hasNoResultsFor(query)) {
        return Padding(
          padding: EdgeInsets.fromLTRB(20.w, 24.h, 20.w, 0),
          child: CommonText(
            string: AppString.noPlacesFound.tr,
            fontSize: 14.sp,
            color: AppColors.manatee,
          ),
        );
      }

      final recents = homeController.recentPlaces;
      final saved = homeController.userAddressList;
      return ListView(
        padding: EdgeInsets.only(bottom: bottom),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          ...leading,
          if (recents.isNotEmpty || saved.isNotEmpty)
            PlaceSectionLabel(text: AppString.recentAndSaved.tr),
          for (final place in recents)
            PlaceListTile(
              icon: IconAsset.clock,
              title: place.name,
              subtitle: place.address,
              onTap: () => onRecentTap(place),
            ),
          for (final data in saved)
            PlaceListTile(
              icon: (data.name ?? "").trim().toLowerCase() == "home"
                  ? IconAsset.placeHome
                  : IconAsset.placePin,
              title: data.name ?? "",
              subtitle: data.address ?? "",
              onTap: () => onSavedTap(data),
            ),
          ...trailing,
        ],
      );
    });
  }
}

/// Spinner over the screen while place details (coordinates) are fetched.
class PlaceDetailsLoader extends StatelessWidget {
  const PlaceDetailsLoader({super.key});

  @override
  Widget build(BuildContext context) {
    final homeController = Get.find<HomeController>();
    return Obx(
      () => homeController.getLatLngLoading.value
          ? Center(child: CircularProgressIndicator())
          : SizedBox.shrink(),
    );
  }
}
