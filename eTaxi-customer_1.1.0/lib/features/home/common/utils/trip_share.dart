import 'package:e_taxi/features/home/common/models/socket_data_model.dart';
import 'package:e_taxi/utils/location_utils.dart';
import 'package:flutter/material.dart';
import 'package:e_taxi/utils/utils.dart';

/// Shares a trip through the system share sheet: pickup, drop-off, the user's
/// last known location and a Google Maps directions link.
class TripShare {
  TripShare._();

  static bool _isSharing = false;

  /// Ignored while a share sheet from an earlier tap is still open.
  static Future<void> share(BuildContext context, SocketDataModel? data) async {
    if (_isSharing) return;
    _isSharing = true;
    try {
      await Utils.shareText(context, _shareText(data));
    } finally {
      _isSharing = false;
    }
  }

  static String _shareText(SocketDataModel? data) {
    final pickup = data?.pickup;
    final dropoff = data?.dropoff;
    final user = LocationService().currentUserLatLg.value;

    final text = StringBuffer()
      ..write("Origin : ${pickup?.address ?? ""}")
      ..write("\nDestination : ${dropoff?.address ?? ""}");
    if (user != null) {
      text.write(
        "\nUser last location : https://www.google.com/maps/search/?api=1&query=${user.latitude},${user.longitude}",
      );
    }
    final originLat = user?.latitude.toString() ?? pickup?.latitude;
    final originLng = user?.longitude.toString() ?? pickup?.longitude;
    text.write(
      "\n\nhttps://www.google.com/maps/dir/?api=1&origin=$originLat,$originLng&destination=${dropoff?.latitude},${dropoff?.longitude}&travelmode=driving",
    );
    return text.toString();
  }
}
