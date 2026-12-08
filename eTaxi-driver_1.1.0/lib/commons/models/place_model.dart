import 'package:e_taxi/utils/api_params.dart';
import 'package:e_taxi/utils/json_parse.dart';

/// One item of POST /driver/places/autocomplete.
class PlaceSuggestion {
  final String placeId;

  /// Short name, shown as the bold first line.
  final String title;

  /// Full address text, shown under [title].
  final String description;

  const PlaceSuggestion({
    required this.placeId,
    required this.title,
    required this.description,
  });

  factory PlaceSuggestion.fromJson(Map<String, dynamic> json) =>
      PlaceSuggestion(
        placeId: JsonParse.asString(json[ApiParams.placeId]) ?? '',
        title: JsonParse.asString(json[ApiParams.title]) ?? '',
        description: JsonParse.asString(json[ApiParams.description]) ?? '',
      );
}

/// `data` of POST /driver/places/details.
class PlaceDetails {
  final String placeId;
  final String name;
  final String formattedAddress;
  final double latitude;
  final double longitude;

  const PlaceDetails({
    required this.placeId,
    required this.name,
    required this.formattedAddress,
    required this.latitude,
    required this.longitude,
  });

  factory PlaceDetails.fromJson(Map<String, dynamic> json) => PlaceDetails(
    placeId: JsonParse.asString(json[ApiParams.placeId]) ?? '',
    name: JsonParse.asString(json[ApiParams.name]) ?? '',
    formattedAddress:
        JsonParse.asString(json[ApiParams.formattedAddress]) ?? '',
    latitude: JsonParse.asNum(json[ApiParams.latitude])?.toDouble() ?? 0,
    longitude: JsonParse.asNum(json[ApiParams.longitude])?.toDouble() ?? 0,
  );
}
