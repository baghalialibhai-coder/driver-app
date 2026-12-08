import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:e_taxi/utils/api_params.dart';
import 'package:e_taxi/utils/json_parse.dart';

/// `data` of POST /driver/route: the driving route between two points,
/// fetched from Google by the backend.
class RouteModel {
  final List<LatLng> points;
  final int distanceMeters;
  final int durationSeconds;

  /// HTML turn instruction for the first step; `null` when not provided.
  final String? instruction;

  const RouteModel({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    this.instruction,
  });

  factory RouteModel.fromJson(Map<String, dynamic> json) {
    final encoded = JsonParse.asString(json[ApiParams.encodedPolyline]) ?? '';
    final instruction = JsonParse.asString(json[ApiParams.instruction])?.trim();
    return RouteModel(
      points: encoded.isEmpty
          ? const []
          : PolylinePoints.decodePolyline(
              encoded,
            ).map((p) => LatLng(p.latitude, p.longitude)).toList(),
      distanceMeters: JsonParse.asInt(json[ApiParams.distanceMeters]) ?? 0,
      durationSeconds: JsonParse.asInt(json[ApiParams.durationSeconds]) ?? 0,
      instruction: instruction == null || instruction.isEmpty
          ? null
          : instruction,
    );
  }
}
