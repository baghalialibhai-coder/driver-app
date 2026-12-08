import 'package:google_maps_flutter/google_maps_flutter.dart';

/// A destination the user picked from place search, kept on the device so it
/// can be reused without calling the Places API again.
class RecentPlace {
  final String name;
  final String address;
  final double latitude;
  final double longitude;

  const RecentPlace({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  LatLng get latLng => LatLng(latitude, longitude);

  bool isSamePlace(RecentPlace other) =>
      address == other.address ||
      ((latitude - other.latitude).abs() < 1e-5 &&
          (longitude - other.longitude).abs() < 1e-5);

  factory RecentPlace.fromJson(Map<String, dynamic> json) => RecentPlace(
    name: json["name"] ?? "",
    address: json["address"] ?? "",
    latitude: (json["latitude"] as num?)?.toDouble() ?? 0,
    longitude: (json["longitude"] as num?)?.toDouble() ?? 0,
  );

  Map<String, dynamic> toJson() => {
    "name": name,
    "address": address,
    "latitude": latitude,
    "longitude": longitude,
  };
}
