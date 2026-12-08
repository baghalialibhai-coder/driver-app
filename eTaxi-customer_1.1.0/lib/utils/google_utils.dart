import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:e_taxi/utils/log_utils.dart';

class GoogleMapUtils {
  static String formatPlacemarkAddress(
    Placemark place, {
    String streetSeparator = ', ',
  }) {
    final thoroughfare = (place.thoroughfare ?? "").isNotEmpty
        ? "${place.thoroughfare}, "
        : "";
    return "${place.street}$streetSeparator$thoroughfare${place.subLocality}, ${place.locality}, ${place.administrativeArea}, ${place.country}";
  }

  static Future<String> latLngToLocation(LatLng latLng) async {
    try {
      List<Placemark> placemarks = await Geocoding().placemarkFromCoordinates(
        latLng.latitude,
        latLng.longitude,
      );

      Placemark place = placemarks[0];

      LogUtils.printAction(
        ">>>>>>>lat ::$latLng>>${place.street}, ${place.subLocality}, ${place.locality}, ${place.administrativeArea}, ${place.country}",
      );
      return formatPlacemarkAddress(place, streetSeparator: '**');
    } catch (e) {
      LogUtils.printAction("ERROR:::$e");
      return "";
    }
  }
}
