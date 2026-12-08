import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:uuid/uuid.dart';

import 'package:e_taxi/commons/models/place_model.dart';
import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/constants/api_constants.dart';
import 'package:e_taxi/utils/api_params.dart';

/// Google Places search, proxied by the backend so the app holds no Places key.
class PlacesService {
  /// Suggestions for [input]. Called while the driver types, so failures
  /// (429, 502, ...) are not shown to the user; the caller keeps its list.
  ///
  /// No country is sent: the backend restricts results to its configured
  /// country, so a wrong or mocked GPS country can't empty the results.
  /// [near] only ranks nearby places first; it does not filter.
  static Future<List<PlaceSuggestion>> autocomplete({
    required String input,
    required String sessionToken,
    LatLng? near,
  }) async {
    final json = await Api().postJson(
      ApiConstants.placesAutocomplete,
      bodyData: {
        ApiParams.input: input,
        ApiParams.sessionToken: sessionToken,
        if (near != null) ApiParams.latitude: near.latitude,
        if (near != null) ApiParams.longitude: near.longitude,
      },
      showToast: false,
    );
    final data = json is Map ? json[ApiParams.data] : null;
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((e) => PlaceSuggestion.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Name, address and coordinates of [placeId]. Errors (e.g. 404 "Place not
  /// found") are shown as a snackbar and rethrown.
  static Future<PlaceDetails> details({
    required String placeId,
    required String sessionToken,
  }) async {
    final json = await Api().postJson(
      ApiConstants.placesDetails,
      bodyData: {
        ApiParams.placeId: placeId,
        ApiParams.sessionToken: sessionToken,
      },
    );
    return PlaceDetails.fromJson(
      Map<String, dynamic>.from(json[ApiParams.data] as Map),
    );
  }
}

/// Google bills autocomplete keystrokes plus the final details call as one
/// session when they share a token. Use [token] for every call of one search
/// and [reset] once a place has been picked.
class PlacesSearchSession {
  String? _token;

  String get token => _token ??= const Uuid().v4();

  void reset() => _token = null;
}
