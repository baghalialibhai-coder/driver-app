import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'package:e_taxi/core/enums/ride_status.dart';
import 'package:e_taxi/core/enums/trip_stage.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/common/repositories/home_service.dart';
import 'package:e_taxi/features/profile/controller/profile_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/commons/widgets/app_map.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:e_taxi/core/network/socket_channel.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/features/home/chat/repositories/chat_service.dart';
import 'package:e_taxi/features/home/ride/widgets/finding_driver_view.dart';
import 'package:e_taxi/features/home/ride/widgets/driver_arriving_sheet.dart';
import 'package:e_taxi/features/home/ride/widgets/on_trip_sheet.dart';
import 'package:e_taxi/features/home/common/widgets/ride_widgets.dart';
import 'package:e_taxi/features/home/ride/widgets/safety_toolkit_sheet.dart';
import 'package:e_taxi/features/home/common/utils/trip_share.dart';
import 'package:e_taxi/features/home/common/widgets/map_sheet_widgets.dart';

class RideTrackingScreen extends StatefulWidget {
  const RideTrackingScreen({super.key});

  @override
  State<RideTrackingScreen> createState() => _RideTrackingScreenState();
}

class _RideTrackingScreenState extends State<RideTrackingScreen>
    with WidgetsBindingObserver {
  Rx<Set<Polyline>> _polylines = Rx<Set<Polyline>>({});
  Rx<Set<Marker>> _marker = Rx<Set<Marker>>({});
  BitmapDescriptor? _driverMarkerIcon;
  String? _loadedIconUrl;

  LatLng? _lastDriverPosition;
  LatLng? _animatedDriverPosition;
  double _displayRotation = 0;
  Timer? _markerAnimationTimer;
  List<LatLng> _routePolylinePoints = [];

  /// True after at least one live `driver.location.updated` for this booking.
  /// Prevents booking-model restore from snapping icon back to stale pickup.
  bool _hasLiveDriverTrack = false;

  /// Only follow/snap along polyline after tracking route is drawn from live GPS.
  bool _useRouteFollowing = false;

  /// "to_pickup" while driver is coming, "to_dropoff" during trip.
  String? _lastRouteLegKey;
  bool _isRouteRequestInFlight = false;

  RideStatus? _lastBookingStatus;

  static const double _topViewIconRotationOffset = 0;
  // Same threshold as driver app so heading ignores GPS jitter.
  static const double _minMoveMetersForBearing = 8;

  String _activeBookingId() => homeController.activeBookingId;

  /// Debug builds only; [message] isn't even built in release, since the
  /// driver icon is resolved on every live location update.
  void _logMapIcon(String Function() message) {
    if (kDebugMode) LogUtils.printAction('[MAP_ICON_DEBUG] ${message()}');
  }

  Map<String, dynamic> _vehicleDataForDebug() {
    final data = riderBookingModel.value?.data;
    final rideTypeId = _resolveRideTypeId();
    Map<String, dynamic>? rideTypeListEntry;
    for (final rideType in homeController.rideTypeList) {
      if (_isSameRideTypeId("${rideType.id}", rideTypeId)) {
        rideTypeListEntry = rideType.toJson();
        break;
      }
    }
    return {
      'ride_type_id': rideTypeId,
      'driver_vehicle': data?.driver?.vehicle?.toJson(),
      'booking_ride_type': data?.booking?.rideType?.toJson(),
      'ride_type_list_entry': rideTypeListEntry,
    };
  }

  String? _resolveRideTypeId() {
    final data = riderBookingModel.value?.data;
    return Utils.firstNonEmpty([
      data?.booking?.rideTypeId,
      data?.booking?.rideType?.id,
      homeController.bookingCreateModel.value?.data?.booking?.rideTypeId,
    ]);
  }

  bool _isSameRideTypeId(String? left, String? right) {
    if (left == null || right == null) return false;
    final a = left.trim();
    final b = right.trim();
    if (a.isEmpty || b.isEmpty) return false;
    if (a == b) return true;

    final aNum = int.tryParse(a);
    final bNum = int.tryParse(b);
    return aNum != null && bNum != null && aNum == bNum;
  }

  String? _readMapIconFromRideType(dynamic rideType) {
    if (rideType == null) return null;
    if (rideType is Map) {
      final value =
          rideType["map_icon"] ??
          rideType["mapIcon"] ??
          rideType["map_icon_url"] ??
          rideType["mapIconUrl"];
      final text = value?.toString().trim() ?? "";
      return text.isEmpty ? null : text;
    }

    try {
      final dynamic mapIcon = (rideType as dynamic).mapIcon;
      final text = mapIcon?.toString().trim() ?? "";
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  void _shareTrip() => TripShare.share(context, riderBookingModel.value?.data);

  String? _resolveMapIconUrl() {
    final data = riderBookingModel.value?.data;
    final rideTypeId = _resolveRideTypeId();

    if (rideTypeId != null && rideTypeId.isNotEmpty) {
      for (final rideType in homeController.rideTypeList) {
        if (_isSameRideTypeId("${rideType.id}", rideTypeId)) {
          final listMapIcon = _readMapIconFromRideType(rideType);
          if (listMapIcon != null) {
            _logMapIcon(() => 'map_icon resolved from rideTypeList');
            return listMapIcon;
          }
        }
      }
    }

    final vehicleMapIcon = _readMapIconFromRideType(data?.driver?.vehicle);
    if (vehicleMapIcon != null) return vehicleMapIcon;

    final rideTypeMapIcon = _readMapIconFromRideType(data?.booking?.rideType);
    if (rideTypeMapIcon != null) return rideTypeMapIcon;

    for (final option
        in homeController.bookingCreateModel.value?.data?.rideOptions ?? []) {
      if (_isSameRideTypeId(option.rideTypeId, rideTypeId)) {
        final optionMapIcon = _readMapIconFromRideType(option);
        if (optionMapIcon != null) return optionMapIcon;
      }
    }

    _logMapIcon(
      () =>
          'rideTypeId=$rideTypeId, rideTypeList=${homeController.rideTypeList.map((e) => "${e.id}:${e.mapIcon}").join(" | ")}',
    );
    return null;
  }

  void _clearDriverMarkerIconCache() {
    _driverMarkerIcon = null;
    _loadedIconUrl = null;
  }

  bool _isValidMapIconUrl(String url) {
    final resolved = Utils.resolveNetworkImageUrl(url.trim());
    return resolved.startsWith('http://') || resolved.startsWith('https://');
  }

  double _normalizeBearing(double bearing) {
    var normalized = bearing % 360;
    if (normalized < 0) normalized += 360;
    return normalized;
  }

  double _lerpAngle(double from, double to, double t) {
    var delta = (to - from) % 360;
    if (delta > 180) delta -= 360;
    if (delta < -180) delta += 360;
    return _normalizeBearing(from + delta * t);
  }

  int _closestRouteIndex(LatLng pos) {
    final points = _routePolylinePoints;
    if (points.isEmpty) return -1;

    var closestIdx = 0;
    var minDist = double.infinity;
    for (var i = 0; i < points.length; i++) {
      final dist = Geolocator.distanceBetween(
        pos.latitude,
        pos.longitude,
        points[i].latitude,
        points[i].longitude,
      );
      if (dist < minDist) {
        minDist = dist;
        closestIdx = i;
      }
    }
    return closestIdx;
  }

  /// Keeps map_icon on the drawn route when GPS is close enough.
  LatLng? _snapToRoute(LatLng pos, {double maxSnapMeters = 120}) {
    final points = _routePolylinePoints;
    if (points.isEmpty) return null;

    final idx = _closestRouteIndex(pos);
    if (idx < 0) return null;

    final snapped = points[idx];
    final dist = Geolocator.distanceBetween(
      pos.latitude,
      pos.longitude,
      snapped.latitude,
      snapped.longitude,
    );
    if (dist > maxSnapMeters) return null;
    return snapped;
  }

  List<LatLng> _routePathBetween(LatLng from, LatLng to) {
    final points = _routePolylinePoints;
    if (points.length < 2) return [from, to];

    final fromIdx = _closestRouteIndex(from);
    final toIdx = _closestRouteIndex(to);
    if (fromIdx < 0 || toIdx < 0) return [from, to];

    final path = <LatLng>[];
    if (fromIdx <= toIdx) {
      for (var i = fromIdx; i <= toIdx; i++) {
        path.add(points[i]);
      }
    } else {
      for (var i = fromIdx; i >= toIdx; i--) {
        path.add(points[i]);
      }
    }

    if (path.length < 2) return [from, to];
    return path;
  }

  List<double> _cumulativeDistances(List<LatLng> path) {
    final dists = <double>[0];
    for (var i = 1; i < path.length; i++) {
      dists.add(
        dists.last +
            Geolocator.distanceBetween(
              path[i - 1].latitude,
              path[i - 1].longitude,
              path[i].latitude,
              path[i].longitude,
            ),
      );
    }
    return dists;
  }

  LatLng _interpolateAlongPath(
    List<LatLng> path,
    List<double> cumDist,
    double distance,
  ) {
    if (path.isEmpty) return const LatLng(0, 0);
    if (path.length == 1 || cumDist.last <= 0) return path.last;

    final target = distance.clamp(0.0, cumDist.last);
    for (var i = 1; i < cumDist.length; i++) {
      if (target <= cumDist[i]) {
        final segment = cumDist[i] - cumDist[i - 1];
        final t = segment <= 0 ? 1.0 : (target - cumDist[i - 1]) / segment;
        return LatLng(
          path[i - 1].latitude + (path[i].latitude - path[i - 1].latitude) * t,
          path[i - 1].longitude +
              (path[i].longitude - path[i - 1].longitude) * t,
        );
      }
    }
    return path.last;
  }

  /// Driver app parity: direction comes only from actual GPS movement,
  /// and stays put below the threshold so a parked car doesn't spin.
  double _resolveBearing(LatLng newPos) {
    final last = _lastDriverPosition;
    if (last != null) {
      final moved = Geolocator.distanceBetween(
        last.latitude,
        last.longitude,
        newPos.latitude,
        newPos.longitude,
      );
      if (moved >= _minMoveMetersForBearing) {
        return _normalizeBearing(
          Geolocator.bearingBetween(
                last.latitude,
                last.longitude,
                newPos.latitude,
                newPos.longitude,
              ) +
              _topViewIconRotationOffset,
        );
      }
    }

    return _displayRotation;
  }

  void _applyDriverMarker(
    LatLng latLong,
    double rotation,
    BitmapDescriptor icon,
  ) {
    final markers = Set<Marker>.from(_marker.value);
    markers.removeWhere((element) => element.markerId.value == "driver");
    markers.add(
      Marker(
        markerId: const MarkerId("driver"),
        position: latLong,
        icon: icon,
        rotation: rotation,
        anchor: const Offset(0.5, 0.5),
        flat: true,
        zIndexInt: 2,
      ),
    );
    _marker.value = markers;
    _displayRotation = rotation;
  }

  void _startMarkerAnimation(
    LatLng to,
    double toRotation,
    BitmapDescriptor icon,
  ) {
    _markerAnimationTimer?.cancel();

    final from = _animatedDriverPosition ?? _lastDriverPosition ?? to;
    final fromRotation = _displayRotation;
    final path = _routePathBetween(from, to);
    final cumDist = _cumulativeDistances(path);
    final totalDist = cumDist.isEmpty ? 0.0 : cumDist.last;
    final useRoute = path.length >= 2 && totalDist > 1;

    var elapsedMs = 0;
    // Keep animation snappy so frequent location updates don't lag.
    final totalMs = useRoute
        ? (600 + (totalDist * 12).clamp(0, 600)).round()
        : 600;
    const tickMs = 50;

    _markerAnimationTimer = Timer.periodic(
      const Duration(milliseconds: tickMs),
      (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        elapsedMs += tickMs;
        final t = (elapsedMs / totalMs).clamp(0.0, 1.0);

        final LatLng pos;
        if (_useRouteFollowing && useRoute) {
          pos = _interpolateAlongPath(path, cumDist, totalDist * t);
        } else {
          pos = LatLng(
            from.latitude + (to.latitude - from.latitude) * t,
            from.longitude + (to.longitude - from.longitude) * t,
          );
        }
        final rot = _lerpAngle(fromRotation, toRotation, t);

        _animatedDriverPosition = pos;
        _applyDriverMarker(pos, rot, icon);

        if (t >= 1.0) {
          timer.cancel();
          _animatedDriverPosition = null;
          _markerAnimationTimer = null;
        }
      },
    );
  }

  Future<void> setDriverMarker(
    LatLng latLong, {
    bool fromLiveSocket = false,
  }) async {
    try {
      final icon = await _resolveDriverMarkerIcon();
      // Only snap/follow after live tracking route exists — not initial
      // pickup→dropoff draw, which would pull the icon to pickup wrongly.
      final displayPos = _useRouteFollowing
          ? (_snapToRoute(latLong) ?? latLong)
          : latLong;
      final targetBearing = _resolveBearing(displayPos);

      final shouldAnimate =
          _lastDriverPosition != null &&
          Geolocator.distanceBetween(
                _lastDriverPosition!.latitude,
                _lastDriverPosition!.longitude,
                displayPos.latitude,
                displayPos.longitude,
              ) >
              3;

      if (shouldAnimate) {
        _startMarkerAnimation(displayPos, targetBearing, icon);
      } else {
        _markerAnimationTimer?.cancel();
        _animatedDriverPosition = null;
        _applyDriverMarker(displayPos, targetBearing, icon);
      }

      _lastDriverPosition = displayPos;
      if (fromLiveSocket) {
        _hasLiveDriverTrack = true;
      }
      _persistDriverLocation(displayPos, heading: targetBearing);
    } catch (e, st) {
      LogUtils.printAction("setDriverMarker error: $e , $st");
      try {
        final fallbackIcon = await Utils().ensureCarIcon();
        _markerAnimationTimer?.cancel();
        _animatedDriverPosition = null;
        final displayPos = _useRouteFollowing
            ? (_snapToRoute(latLong) ?? latLong)
            : latLong;
        final fallbackBearing = _resolveBearing(displayPos);
        _applyDriverMarker(displayPos, fallbackBearing, fallbackIcon);
        _lastDriverPosition = displayPos;
        if (fromLiveSocket) {
          _hasLiveDriverTrack = true;
        }
        _persistDriverLocation(displayPos, heading: fallbackBearing);
      } catch (_) {}
    }
  }

  Future<BitmapDescriptor> _resolveDriverMarkerIcon({
    bool forceReload = false,
  }) async {
    final mapIcon = _resolveMapIconUrl();
    final normalizedMapIcon = mapIcon == null
        ? null
        : Utils.resolveNetworkImageUrl(mapIcon);

    _logMapIcon(() => 'Vehicle Data: ${_vehicleDataForDebug()}');
    _logMapIcon(() => 'map_icon received: $mapIcon');

    if (mapIcon == null) {
      _logMapIcon(() => 'map_icon is NULL');
    } else if (mapIcon.isEmpty) {
      _logMapIcon(() => 'map_icon is EMPTY');
    } else if (!_isValidMapIconUrl(mapIcon)) {
      _logMapIcon(() => 'Invalid map_icon URL: $mapIcon');
    } else if (!forceReload &&
        _driverMarkerIcon != null &&
        _loadedIconUrl == normalizedMapIcon) {
      return _driverMarkerIcon!;
    } else {
      try {
        final remote = await Utils().markerMapIconToSet(mapIcon);
        if (remote != null) {
          _driverMarkerIcon = remote;
          _loadedIconUrl = normalizedMapIcon;
          return remote;
        }
        _logMapIcon(() => 'Failed to load map_icon: load returned null');
      } catch (e) {
        _logMapIcon(() => 'Failed to load map_icon: $e');
      }
    }

    _logMapIcon(() => 'Using fallback vehicle icon');

    const fallbackKey = 'default_car';
    if (!forceReload &&
        _driverMarkerIcon != null &&
        _loadedIconUrl == fallbackKey) {
      return _driverMarkerIcon!;
    }

    final icon = await Utils().ensureCarIcon();
    _driverMarkerIcon = icon;
    _loadedIconUrl = fallbackKey;
    return icon;
  }

  Future<void> _showDriverMarkerIfAvailable({bool force = false}) async {
    // Live socket location is source of truth. Status events (arrived/started)
    // often carry stale last_latitude at pickup and were resetting the icon.
    if (!force && _hasLiveDriverTrack && _lastDriverPosition != null) {
      return;
    }

    final driver = riderBookingModel.value?.data?.driver;
    LatLng? markerPos;
    double? heading;

    if (driver != null) {
      final current = driver.currentLocation;
      var lat = double.tryParse("${current?.latitude ?? ""}");
      var lng = double.tryParse("${current?.longitude ?? ""}");
      if (lat == null || lng == null || lat == 0 || lng == 0) {
        lat = double.tryParse("${driver.lastLatitude ?? ""}");
        lng = double.tryParse("${driver.lastLongitude ?? ""}");
      }
      if (lat != null && lng != null && lat != 0 && lng != 0) {
        markerPos = LatLng(lat, lng);
        heading = double.tryParse(driver.currentLocation?.heading ?? "");
      }
    }

    final persisted = _loadPersistedDriverLocation();
    markerPos ??= persisted?.position;
    heading ??= persisted?.heading;

    if (markerPos == null) return;

    // Restore last known facing so a fresh marker isn't stuck pointing north.
    if (heading != null && heading.isFinite && _lastDriverPosition == null) {
      _displayRotation = _normalizeBearing(heading);
    }

    _clearDriverMarkerIconCache();
    await setDriverMarker(markerPos);
  }

  bool _hasDriverMarker() {
    return _marker.value.any((marker) => marker.markerId.value == "driver");
  }

  void _persistDriverLocation(LatLng position, {double? heading}) {
    final bookingId = _activeBookingId();
    if (bookingId.isEmpty || bookingId == "0") return;

    AppPreference.setString(
      AppPreference.driverLastLocation,
      jsonEncode({
        'bookingId': bookingId,
        'latitude': position.latitude,
        'longitude': position.longitude,
        'heading': heading,
      }),
    );
  }

  ({LatLng position, double? heading})? _loadPersistedDriverLocation() {
    final raw = AppPreference.getString(AppPreference.driverLastLocation);
    if (raw.isEmpty) return null;

    try {
      final data = jsonDecode(raw);
      if (data is! Map) return null;
      if ("${data['bookingId'] ?? ''}" != _activeBookingId()) return null;

      final lat = double.tryParse("${data['latitude'] ?? ""}");
      final lng = double.tryParse("${data['longitude'] ?? ""}");
      if (lat == null || lng == null || lat == 0 || lng == 0) return null;

      final heading = double.tryParse("${data['heading'] ?? ""}");
      return (
        position: LatLng(lat, lng),
        heading: heading?.isFinite == true ? heading : null,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _restoreDriverMarkerOnLaunch() async {
    await _showDriverMarkerIfAvailable();
    if (_hasDriverMarker()) return;

    try {
      final profileController = Get.find<ProfileController>();
      final refreshed = await profileController.refreshCurrentBooking();
      if (refreshed) {
        await _showDriverMarkerIfAvailable();
      }
    } catch (e) {
      LogUtils.printAction("restoreDriverMarker refresh failed: $e");
    }
  }

  StreamSubscription? _sub;
  Worker? _rideModelWorker;
  Worker? _rideTypeListWorker;
  DateTime _lastApiCall = DateTime.now().subtract(Duration(seconds: 6));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SocketChannelService().ensureConnected();

    if (Get.arguments != null) {
      final data = Get.arguments as Map;
      userOrigin.value = data['origin'];
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final icon = await Utils().ensureCurrentIcon();
        _marker.value.add(
          Marker(
            markerId: MarkerId("Origin"),
            position: data['origin'],
            icon: icon,
          ),
        );

        _marker.value.add(
          Marker(
            markerId: MarkerId("Destination"),
            position: data['destination'],
            icon: icon,
          ),
        );
        _marker.refresh();
      });
    }

    drawPoliLine();

    _rideModelWorker = ever(riderBookingModel, (_) {
      _showDriverMarkerIfAvailable();
      _subscribeActiveBookingChat();

      final status = _bookingStatus();
      if (status != RideStatus.unknown && status != _lastBookingStatus) {
        _lastBookingStatus = status;
        _updateRouteForCurrentLeg(force: true);
      }
    });

    _rideTypeListWorker = ever(homeController.rideTypeList, (_) {
      _clearDriverMarkerIconCache();
      if (_lastDriverPosition != null) {
        setDriverMarker(_lastDriverPosition!);
      } else {
        _showDriverMarkerIfAvailable();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _restoreDriverMarkerOnLaunch();
      _subscribeActiveBookingChat();
      _lastBookingStatus = _bookingStatus();
      // Reopen / restore: show correct leg without waiting for next socket tick.
      await _updateRouteForCurrentLeg(force: true);
    });

    _sub = SocketChannelService().onSocketDataListen.listen((event) async {
      try {
        final datas = jsonDecode(event);
        if (datas is! Map || !datas.containsKey('event')) return;

        final eventName = datas['event']?.toString() ?? '';
        if (eventName.startsWith('pusher:')) return;

        final bookingId = _activeBookingId();
        if (await ChatService.handleIncomingSocketEvent(datas, bookingId)) {
          return;
        }

        final eventData = SocketChannelService.parseEventPayload(datas['data']);
        if (eventData == null) return;

        log(
          "driver.location.updated:::A:D::D::::${eventData['booking_id']}::::${_activeBookingId()}",
        );
        if (eventName == "driver.location.updated" &&
            "${eventData['booking_id'] ?? 0}" == _activeBookingId()) {
          try {
            final newPos = _latLngFrom(
              "${eventData['latitude'] ?? ''}",
              "${eventData['longitude'] ?? ''}",
            );
            if (newPos == null) return;

            await setDriverMarker(newPos, fromLiveSocket: true);

            await _updateRouteForCurrentLeg(driverPos: newPos);
          } catch (e, st) {
            LogUtils.printAction("MARKER ERROR :$e ,$st ");
          }
        }
      } catch (e, st) {
        LogUtils.printAction("Socket listener error: $e, $st");
      }
    });
  }

  RideStatus _bookingStatus() {
    return riderBookingModel.value?.data?.booking?.rideStatus ??
        RideStatus.unknown;
  }

  /// Driver is on the way to pickup — route should start from his live location.
  bool _isDriverEnRouteToPickup() {
    final status = _bookingStatus();
    if (status == RideStatus.accepted) return true;
    if (status == RideStatus.unknown) return homeController.changePolyLine;
    return false;
  }

  LatLng? _latLngFrom(String? lat, String? lng) {
    final latitude = double.tryParse("${lat ?? ''}");
    final longitude = double.tryParse("${lng ?? ''}");
    if (latitude == null || longitude == null) return null;
    if (latitude == 0 && longitude == 0) return null;
    return LatLng(latitude, longitude);
  }

  /// Redraws polyline for the current leg (driver→pickup or driver→dropoff).
  /// Status changes force a redraw; live updates are throttled to stay under
  /// the route API's rate limit.
  Future<void> _updateRouteForCurrentLeg({
    LatLng? driverPos,
    bool force = false,
  }) async {
    final riderModel = riderBookingModel.value?.data;
    final pickup = _latLngFrom(
      riderModel?.pickup?.latitude,
      riderModel?.pickup?.longitude,
    );
    final dropoff = _latLngFrom(
      riderModel?.dropoff?.latitude,
      riderModel?.dropoff?.longitude,
    );
    if (pickup == null || dropoff == null) return;

    final enRouteToPickup = _isDriverEnRouteToPickup();
    // Both legs start at the driver so the line shrinks as he drives and
    // the route's duration is the time left. Before the first location fix
    // the trip leg falls back to the pickup.
    final origin = enRouteToPickup
        ? (driverPos ?? _lastDriverPosition)
        : (driverPos ?? _lastDriverPosition ?? pickup);
    if (origin == null) return;
    final destination = enRouteToPickup ? pickup : dropoff;

    final legKey = enRouteToPickup ? 'to_pickup' : 'to_dropoff';
    final legChanged = legKey != _lastRouteLegKey;
    final now = DateTime.now();
    if (!force && !legChanged && now.difference(_lastApiCall).inSeconds < 8) {
      return;
    }
    if (_isRouteRequestInFlight) return;

    _isRouteRequestInFlight = true;
    _lastApiCall = now;
    try {
      final markers = Set<Marker>.from(_marker.value);
      markers.removeWhere((element) => element.markerId.value == "destination");
      markers.add(
        Marker(
          markerId: const MarkerId("destination"),
          icon: Utils().customIcon ?? BitmapDescriptor.defaultMarker,
          position: destination,
        ),
      );
      _marker.value = markers;

      // Only status changes show the API's error, not every live update.
      final route = await _getRoutePoints(
        origin,
        destination,
        showError: force || legChanged,
      );
      final polylineCoordinates = route.points;

      if (route.durationSeconds != null) {
        _startEtaCountdown(route.durationSeconds!);
      } else if (legChanged) {
        _stopEtaCountdown();
      }
      if (!enRouteToPickup) _updateTripProgress(polylineCoordinates);

      _lastRouteLegKey = legKey;
      _useRouteFollowing = _hasLiveDriverTrack && polylineCoordinates.length > 2;
      _showRoute(polylineCoordinates);
    } catch (e, st) {
      LogUtils.printAction("route redraw error: $e, $st");
    } finally {
      _isRouteRequestInFlight = false;
    }
  }

  /// Route polyline plus its driving time in seconds. Falls back to a
  /// straight line with no time when the route API has no route.
  Future<({List<LatLng> points, int? durationSeconds})> _getRoutePoints(
    LatLng originLatLng,
    LatLng destinationLatLng, {
    bool showError = true,
  }) async {
    try {
      return await HomeService.getRoute(
        originLatLng,
        destinationLatLng,
        showError: showError,
      );
    } catch (e) {
      LogUtils.printAction("route fetch failed: $e");
      return (
        points: [originLatLng, destinationLatLng],
        durationSeconds: null,
      );
    }
  }

  Future<void> drawPoliLine() async {
    final sourceLatLog = Get.arguments['origin'];
    final destinationLatLog = Get.arguments['destination'];

    final polylineCoordinates = (await _getRoutePoints(
      sourceLatLog,
      destinationLatLog,
    )).points;

    _showRoute(polylineCoordinates);
  }

  /// Draws [points] as the route line and keeps them for marker snapping.
  void _showRoute(List<LatLng> points) {
    _routePolylinePoints = points;
    _polylines.value = {
      Polyline(
        polylineId: const PolylineId('poly'),
        width: 3,
        color: AppColors.textCaptionColor,
        points: points,
        endCap: Cap.roundCap,
        startCap: Cap.roundCap,
      ),
    };
  }

  /// Seconds until the driver reaches pickup; refreshed on every route redraw
  /// and counted down locally in between.
  final RxnInt _etaSeconds = RxnInt();
  Timer? _etaTimer;

  void _startEtaCountdown(int seconds) {
    _etaTimer?.cancel();
    _etaSeconds.value = seconds;
    _etaTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final remaining = (_etaSeconds.value ?? 0) - 1;
      _etaSeconds.value = remaining < 0 ? 0 : remaining;
      if (remaining <= 0) timer.cancel();
    });
  }

  void _stopEtaCountdown() {
    _etaTimer?.cancel();
    _etaTimer = null;
    _etaSeconds.value = null;
  }

  /// Share (0..1) of the pickup → drop-off route already driven, for the
  /// on-trip progress bar.
  final RxDouble _tripProgress = 0.0.obs;

  /// Full trip length in meters; the booking distance, or the first remaining
  /// route measured on the trip leg when the booking has none.
  double? _tripTotalMeters;

  void _updateTripProgress(List<LatLng> remainingRoute) {
    final cumDist = _cumulativeDistances(remainingRoute);
    final remaining = cumDist.isEmpty ? 0.0 : cumDist.last;
    final bookingKm = double.tryParse(
      "${riderBookingModel.value?.data?.booking?.distance ?? ""}",
    );
    _tripTotalMeters ??= (bookingKm != null && bookingKm > 0)
        ? bookingKm * 1000
        : remaining;
    final total = _tripTotalMeters!;
    if (total <= 0) return;
    _tripProgress.value = (1 - remaining / total).clamp(0.0, 1.0);
  }

  Rxn<LatLng> userOrigin = Rxn<LatLng>();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      SocketChannelService().ensureConnected();
      _restoreDriverMarkerOnLaunch();
      if (!SocketChannelService().isConnected) {
        ChatService.clearChatSubscriptionTracking();
      }
      _subscribeActiveBookingChat();
    }
  }

  Future<void> _subscribeActiveBookingChat() async {
    final bookingId = _activeBookingId();
    if (bookingId.isEmpty || bookingId == '0') return;

    try {
      await ChatService.subscribeToBookingChat(bookingId);
    } catch (e) {
      LogUtils.printError('Search driver chat subscribe error: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _markerAnimationTimer?.cancel();
    _etaTimer?.cancel();
    _rideModelWorker?.dispose();
    _rideTypeListWorker?.dispose();
    _sub?.cancel();
    final bookingId = _activeBookingId();
    if (bookingId.isNotEmpty && bookingId != '0') {
      ChatService.unsubscribeFromBookingChat(bookingId);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.whiteColor,
        body: Obx(() {
          final searching =
              homeController.tripStage.value == TripStage.searching;
          final arriving = homeController.tripStage.value == TripStage.arriving;
          final onTrip = homeController.tripStage.value == TripStage.onTrip;
          return Stack(
            children: [
              Positioned.fill(
                child: Stack(
                  children: [
                    Obx(
                      () => AppMap(
                        target: userOrigin.value ?? LatLng(23.2599, 72.5248),
                        padding: EdgeInsets.only(
                          top: onTrip
                              ? MediaQuery.paddingOf(context).top + 70.h
                              : 0,
                          bottom: arriving
                              ? 330.h
                              : onTrip
                              ? 230.h
                              : 0,
                        ),
                        polylines: _polylines.value,
                        markers: _marker.value,
                        myLocationEnabled: false,
                      ),
                    ),
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 4.h,
                      left: 16.w,
                      right: 20.w,

                      child: Row(
                        children: [
                          MapFloatingButton(
                            onTap: () => Navigation.popUntilRoute(
                              Routes.dashboardScreen,
                            ),
                            child: CustomImage(image: IconAsset.arrowLeftIcon),
                          ),
                          16.horizontalSpace,
                          Expanded(
                            child: Obx(
                              () => AppConstant().reportString.value.isNotEmpty
                                  ? Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Container(
                                          width: double.infinity,

                                          padding: EdgeInsets.all(16.w),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              12.r,
                                            ),
                                            color: AppColors.successColor,
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    CommonText(
                                                      string: AppConstant()
                                                          .reportString
                                                          .value
                                                          .split("@@")
                                                          .first,
                                                      color:
                                                          AppColors.whiteColor,
                                                      softWrap: true,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                    CommonText(
                                                      string: AppConstant()
                                                          .reportString
                                                          .value
                                                          .split("@@")
                                                          .last,
                                                      color:
                                                          AppColors.whiteColor,
                                                      softWrap: true,
                                                      fontSize: 12.sp,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              4.horizontalSpace,
                                              GestureDetector(
                                                onTap: () {
                                                  AppConstant()
                                                          .reportString
                                                          .value =
                                                      "";
                                                },
                                                behavior:
                                                    HitTestBehavior.translucent,
                                                child: Container(
                                                  height: 25.w,
                                                  width: 25.w,
                                                  decoration: BoxDecoration(
                                                    color: AppColors.whiteColor,
                                                    shape: BoxShape.circle,
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: CustomImage(
                                                    image: IconAsset.close,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    )
                                  : onTrip
                                  ? _buildOnTripDestinationCard()
                                  : SizedBox.shrink(),
                            ),
                          ),
                          if (arriving) ...[
                            16.horizontalSpace,
                            DriverArrivingSafetyButton(onTap: _openSafety),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (searching)
                Positioned.fill(
                  child: FindingDriverView(
                    rideName: _searchingRideName(),
                    pickupName: _searchingPickupName(),
                    onCancel: () =>
                        Navigation.pushNamed(Routes.cancelRequestScreen),
                  ),
                ),
              if (arriving)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  // Own Obx so the per-second countdown doesn't rebuild the map.
                  child: Obx(_buildDriverArrivingSheet),
                ),
              if (onTrip)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Obx(_buildOnTripSheet),
                ),
            ],
          );
        }),
      ),
    );
  }

  String _searchingRideName() {
    final name = riderBookingModel.value?.data?.booking?.rideType?.name ?? "";
    if (name.trim().isNotEmpty) return name;
    final rideTypeId = _resolveRideTypeId();
    for (final rideType in homeController.rideTypeList) {
      if (_isSameRideTypeId("${rideType.id}", rideTypeId)) {
        return rideType.name ?? "";
      }
    }
    return "";
  }

  /// First part of the pickup address, e.g. "Palm Grove Road".
  String _searchingPickupName() {
    final address =
        homeController.bookingCreateModel.value?.data?.booking?.pickupAddress ??
        riderBookingModel.value?.data?.pickup?.address ??
        "";
    return address.split(',').first.trim();
  }

  Widget _buildDriverArrivingSheet() {
    final data = riderBookingModel.value?.data;
    final driver = data?.driver;
    final driverPhone = (driver?.phone ?? "").trim();
    final driverHere = homeController.isDriverCome.value;
    final eta = _etaSeconds.value;
    final otp = (data?.booking?.otp ?? "").trim();

    return DriverArrivingSheet(
      // Once the driver is here the timer shows the free waiting time left.
      timerLabel: driverHere
          ? AppString.driverIsHere.tr
          : AppString.arrivingIn.tr,
      timerSeconds: driverHere ? homeController.freeWaintingTime.value : eta,
      pin: otp,
      driverName: driver?.name ?? "",
      driverPhoto: driver?.profilePhoto ?? "",
      rating: driver?.rating ?? "",
      vehicleInfo: _vehicleInfo(),
      vehicleIcon: Utils.resolveNetworkImageUrl(
        data?.booking?.rideType?.icon ?? "",
      ),
      numberPlate: driver?.vehicle?.numberPlate ?? "",
      pickupAddress:
          data?.pickup?.address ?? data?.booking?.pickupAddress ?? "",
      onDriverTap: () => Navigation.pushNamed(Routes.driverDetailsScreen),
      onMessage: homeController.openBookingChat,
      onCall: driverPhone.isEmpty
          ? null
          : () => Utils().launchDialer(driverPhone),
      onSafety: _openSafety,
      onCancel: () => Navigation.pushNamed(Routes.cancelRequestScreen),
    );
  }

  /// Own Obx so the per-second countdown doesn't rebuild the map.
  Widget _buildOnTripDestinationCard() {
    final data = riderBookingModel.value?.data;
    return Obx(() {
      final eta = _etaSeconds.value;
      return OnTripDestinationCard(
        destination: shortPlaceName(
          data?.dropoff?.address ?? data?.booking?.dropoffAddress,
        ),
        minutesLeft: eta == null ? null : (eta / 60).ceil(),
      );
    });
  }

  Widget _buildOnTripSheet() {
    final data = riderBookingModel.value?.data;
    final driver = data?.driver;
    final driverPhone = (driver?.phone ?? "").trim();
    final vehicle = driver?.vehicle;

    return OnTripSheet(
      pickupName: shortPlaceName(
        data?.pickup?.address ?? data?.booking?.pickupAddress,
      ),
      dropoffName: shortPlaceName(
        data?.dropoff?.address ?? data?.booking?.dropoffAddress,
      ),
      progress: _tripProgress.value,
      driverName: driver?.name ?? "",
      driverPhoto: driver?.profilePhoto ?? "",
      // "KA 05 MJ 4821 · Hyundai Verna" — skips whatever is missing.
      vehicleInfo: _joinNonEmpty([
        vehicle?.numberPlate,
        _joinNonEmpty([vehicle?.make, vehicle?.model], " "),
      ]),
      onDriverTap: () => Navigation.pushNamed(Routes.driverDetailsScreen),
      onMessage: homeController.openBookingChat,
      onCall: driverPhone.isEmpty
          ? null
          : () => Utils().launchDialer(driverPhone),
      onShareTrip: _shareTrip,
      onSafety: _openSafety,
    );
  }

  /// "Hyundai Verna · White · 2,418 trips" — skips whatever is missing.
  String _vehicleInfo() {
    final driver = riderBookingModel.value?.data?.driver;
    final vehicle = driver?.vehicle;
    final trips = int.tryParse(driver?.totalTrips ?? "") ?? 0;
    return _joinNonEmpty([
      _joinNonEmpty([vehicle?.make, vehicle?.model], " "),
      vehicle?.color,
      if (trips > 0) AppString.tripsCount.trParams({'count': '$trips'}),
    ]);
  }

  /// [parts] that have text in them, joined with [separator].
  static String _joinNonEmpty(
    Iterable<String?> parts, [
    String separator = " · ",
  ]) => parts.where((part) => (part ?? "").trim().isNotEmpty).join(separator);

  void _openSafety() {
    SafetyToolkitSheet.show(
      context,
      onShareTrip: _shareTrip,
      onEmergencyContacts: () => Navigation.pushNamed(Routes.safetyScreen),
      onVerifyRide: () => Navigation.pushNamed(Routes.driverDetailsScreen),
    );
  }

  HomeController homeController = Get.find<HomeController>();
}
