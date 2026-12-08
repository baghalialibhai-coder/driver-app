import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Shared [GoogleMap] with the app's defaults (normal map, no zoom controls,
/// no map toolbar, no my-location button). Screens pass only what differs.
class AppMap extends StatelessWidget {
  const AppMap({
    super.key,
    required this.target,
    this.zoom = 14,
    this.padding = EdgeInsets.zero,
    this.markers = const <Marker>{},
    this.polylines = const <Polyline>{},
    this.onMapCreated,
    this.onCameraMove,
    this.onCameraIdle,
    this.myLocationEnabled = true,
    this.myLocationButtonEnabled = false,
    this.compassEnabled = true,
    this.gestureRecognizers = const <Factory<OneSequenceGestureRecognizer>>{},
  });

  final LatLng target;
  final double zoom;
  final EdgeInsets padding;
  final Set<Marker> markers;
  final Set<Polyline> polylines;
  final MapCreatedCallback? onMapCreated;
  final CameraPositionCallback? onCameraMove;
  final VoidCallback? onCameraIdle;
  final bool myLocationEnabled;
  final bool myLocationButtonEnabled;
  final bool compassEnabled;
  final Set<Factory<OneSequenceGestureRecognizer>> gestureRecognizers;

  @override
  Widget build(BuildContext context) {
    return GoogleMap(
      initialCameraPosition: CameraPosition(target: target, zoom: zoom),
      padding: padding,
      markers: markers,
      polylines: polylines,
      onMapCreated: onMapCreated,
      onCameraMove: onCameraMove,
      onCameraIdle: onCameraIdle,
      myLocationEnabled: myLocationEnabled,
      myLocationButtonEnabled: myLocationButtonEnabled,
      compassEnabled: compassEnabled,
      gestureRecognizers: gestureRecognizers,
      mapType: MapType.normal,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
    );
  }
}
