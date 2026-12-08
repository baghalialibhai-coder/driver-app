import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:e_taxi/core/network/socket_channel.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/common/repositories/home_service.dart';
import 'package:e_taxi/features/home/book_vehicle/models/create_booking_model.dart';
import 'package:e_taxi/features/home/common/widgets/app_dialog.dart';
import 'package:e_taxi/features/home/common/widgets/map_sheet_widgets.dart';
import 'package:e_taxi/features/home/book_vehicle/widgets/book_vehicle_widgets.dart';
import 'package:e_taxi/features/home/book_vehicle/widgets/select_vehicle_widget.dart';
import 'package:e_taxi/features/wallet/controller/wallet_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/core/api/exception/app_exception.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/features/home/payment/widgets/pay_with_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/commons/widgets/app_map.dart';
import 'package:e_taxi/features/home/common/models/origin_destination_model.dart';

class BookVehicleScreen extends StatefulWidget {
  const BookVehicleScreen({super.key});

  @override
  State<BookVehicleScreen> createState() => _BookVehicleScreenState();
}

class _BookVehicleScreenState extends State<BookVehicleScreen>
    with SingleTickerProviderStateMixin {
  RxMap codeApply = {}.obs;
  final homeController = Get.find<HomeController>();

  StreamSubscription? _socketSub;
  final Map<String, Marker> _nearbyDriverMarkers = {};
  int _nearbyFetchToken = 0;
  BitmapDescriptor? _nearbyDriverIcon;
  String? _nearbyDriverIconKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureSheet());

    if (Get.arguments != null) {
      originDestinationModel = Get.arguments;
      sourceLatLog = originDestinationModel?.oLatLng;
      destinationLatLog = originDestinationModel?.dLatLng;
      setMapMarkerPoliline();
      _bindNearbyDriverSocket();
      initRide();
      _createCustomMarker();
    }
  }

  @override
  void dispose() {
    _measureTimer?.cancel();
    _routeController.dispose();
    _mapRevision.dispose();
    _socketSub?.cancel();
    homeController.unsubscribeRideTypeDriverChannel();
    super.dispose();
  }

  void _leaveScreen() {
    homeController.unsubscribeRideTypeDriverChannel();
    Get.back();
  }

  Future<void> initRide() async {
    debugPrint(
      '[ERROR_TRACE] BookVehicleScreen.initRide → starting booking create',
    );
    final res = await homeController.startBooking(
      origin: originDestinationModel?.oAddress ?? "",
      destination: originDestinationModel?.dAddress ?? "",
      originLatLng: originDestinationModel?.oLatLng ?? LatLng(0, 0),
      destinationLatLng: originDestinationModel?.dLatLng ?? LatLng(0, 0),
      userNameId: originDestinationModel?.userNameId ?? 0,
    );
    if (res.isNotEmpty) {
      debugPrint(
        '[ERROR_TRACE] BookVehicleScreen.initRide ← error received: $res',
      );
      Get.back();
      AppSnackBar.showErrorSnackBar(
        message: res.split(":").last,
        isError: true,
      );
      return;
    }

    await _subscribeForSelectedRideType(selectedVehicleIndex.value);
  }

  List<RideOption> get _rideOptions =>
      homeController.bookingCreateModel.value?.data?.rideOptions ?? [];

  /// Ride option at [index], or null when the list is missing or shorter
  /// (e.g. a socket event arriving before or after a reload).
  RideOption? _rideOptionAt(int index) {
    final options = _rideOptions;
    return index >= 0 && index < options.length ? options[index] : null;
  }

  RideOption? get _selectedRideOption =>
      _rideOptionAt(selectedVehicleIndex.value);

  static String _rideTypeIdOf(RideOption? option) =>
      (option?.rideTypeId ?? '').trim();

  String get _bookingId =>
      (homeController.bookingCreateModel.value?.data?.booking?.id ?? '').trim();

  /// Applied promo from the offers screen, or null when none is applied.
  Map? get _appliedPromo => codeApply.isEmpty ? null : codeApply['data'];

  /// Driver payload keys that carry an online/available flag.
  static const _onlineFlagKeys = [
    'is_online',
    'isOnline',
    'online',
    'is_available',
    'isAvailable',
  ];
  static const _onlineValues = {'1', 'true', 'yes', 'online'};
  static const _offlineValues = {'0', 'false', 'no', 'offline'};
  static const _onlineStatuses = {'online', 'active', 'available'};
  static const _offlineStatuses = {
    'offline',
    'inactive',
    'busy',
    'unavailable',
  };

  static String _driverStatusOf(Map<dynamic, dynamic> data) =>
      '${data['status'] ?? data['driver_status'] ?? ''}'.trim().toLowerCase();

  bool _driverHasOnlineField(Map<dynamic, dynamic> data) =>
      _onlineFlagKeys.any((key) => data[key] != null) ||
      [
        'status',
        'driver_status',
      ].any((key) => '${data[key] ?? ''}'.trim().isNotEmpty);

  bool _isDriverOnline(Map<dynamic, dynamic> data, {bool strict = false}) {
    final value = _onlineFlagKeys
        .map((key) => data[key])
        .firstWhere((v) => v != null, orElse: () => null);
    if (value != null) {
      if (value is bool) return value;
      if (value is num) return value != 0;
      final normalized = '$value'.trim().toLowerCase();
      if (_onlineValues.contains(normalized)) return true;
      if (_offlineValues.contains(normalized)) return false;
    }

    final status = _driverStatusOf(data);
    if (_offlineStatuses.contains(status)) return false;
    if (_onlineStatuses.contains(status)) return true;

    return !strict;
  }

  /// Car marker for a nearby driver, or null when the payload has no
  /// usable coordinates.
  Marker? _nearbyDriverMarker(
    String driverId,
    Map<dynamic, dynamic> data,
    BitmapDescriptor icon,
  ) {
    final lat = double.tryParse('${data['latitude'] ?? ''}');
    final lng = double.tryParse('${data['longitude'] ?? ''}');
    if (lat == null || lng == null) return null;
    return Marker(
      markerId: MarkerId('nearby_driver_$driverId'),
      position: LatLng(lat, lng),
      icon: icon,
      rotation: double.tryParse('${data['heading'] ?? '0'}') ?? 0.0,
      flat: true,
      anchor: const Offset(0.5, 0.5),
    );
  }

  bool _listShouldFilterByOnline(List<dynamic> drivers) {
    for (final driver in drivers) {
      if (driver is Map &&
          _driverHasOnlineField(Map<dynamic, dynamic>.from(driver))) {
        return true;
      }
    }
    return false;
  }

  void _bindNearbyDriverSocket() {
    _socketSub = SocketChannelService().onSocketDataListen.listen((
      event,
    ) async {
      try {
        final datas = jsonDecode(event);
        if (datas is! Map || datas['event'] != 'driver.location.updated') {
          return;
        }

        final eventChannel = datas['channel']?.toString();
        final activeChannel = homeController.rideTypeDriverChannel;
        if (eventChannel != null &&
            activeChannel != null &&
            eventChannel != activeChannel) {
          return;
        }

        final rawData = datas['data'];
        final eventData = rawData is String ? jsonDecode(rawData) : rawData;
        if (eventData is! Map) return;

        final eventRideTypeId = '${eventData['ride_type_id'] ?? ''}'.trim();
        final selectedRideTypeId = _rideTypeIdOf(_selectedRideOption);
        if (eventRideTypeId.isNotEmpty &&
            selectedRideTypeId.isNotEmpty &&
            eventRideTypeId != selectedRideTypeId) {
          return;
        }

        final driverId = '${eventData['driver_id'] ?? eventData['id'] ?? ''}'
            .trim();
        if (driverId.isEmpty) return;

        final driverMap = Map<dynamic, dynamic>.from(eventData);
        if (!_isDriverOnline(driverMap, strict: true)) {
          _nearbyDriverMarkers.remove(driverId);
          _syncMarkersOnMap();
          return;
        }

        final icon = await _resolveNearbyDriverIcon(_selectedRideOption);
        if (!mounted) return;
        final marker = _nearbyDriverMarker(driverId, driverMap, icon);
        if (marker == null) return;

        _nearbyDriverMarkers[driverId] = marker;
        _syncMarkersOnMap();
      } catch (_) {}
    });
  }

  Future<BitmapDescriptor> _resolveNearbyDriverIcon(
    RideOption? rideOption,
  ) async {
    final mapIcon =
        homeController.selectedRideTypeMapIcon.value ??
        rideOption?.mapIcon ??
        '';
    final cacheKey = mapIcon.isNotEmpty ? mapIcon : (rideOption?.icon ?? '');

    if (_nearbyDriverIcon != null && _nearbyDriverIconKey == cacheKey) {
      return _nearbyDriverIcon!;
    }

    final icon = mapIcon.isNotEmpty
        ? await Utils.resolveDriverMapIcon(mapIcon: mapIcon)
        : await Utils.resolveDriverMarkerIcon(rideOption?.icon);

    _nearbyDriverIcon = icon;
    _nearbyDriverIconKey = cacheKey;
    return icon;
  }

  /// Rebuilds [markers] from the route markers plus [_nearbyDriverMarkers].
  /// Only the map rebuilds, not the whole screen.
  void _syncMarkersOnMap() {
    markers = {
      ...markers.where((m) => !m.markerId.value.startsWith('nearby_driver_')),
      ..._nearbyDriverMarkers.values,
    };
    if (mounted) _mapRevision.value++;
  }

  /// Shows nearby drivers for the ride option at [index]: resets the
  /// markers, listens on its socket channel and seeds the current drivers.
  Future<void> _subscribeForSelectedRideType(int index) async {
    final rideOption = _rideOptionAt(index);
    final rideTypeId = _rideTypeIdOf(rideOption);
    if (rideOption == null || rideTypeId.isEmpty) return;

    _nearbyDriverIcon = null;
    _nearbyDriverIconKey = null;
    _nearbyDriverMarkers.clear();
    _syncMarkersOnMap();
    homeController.subscribeNearbyDriverChannelForRideType(rideTypeId);

    final token = ++_nearbyFetchToken;
    final bookingId = _bookingId;
    if (bookingId.isEmpty) return;

    final response = await homeController.fetchNearbyDriversForRideType(
      bookingId: bookingId,
      vehicleId: rideTypeId,
    );

    if (!mounted || token != _nearbyFetchToken) return;

    if (response != null) {
      await _seedNearbyDriversFromResponse(response, rideOption);
    }
  }

  Future<void> _seedNearbyDriversFromResponse(
    Map<String, dynamic> response,
    RideOption rideOption,
  ) async {
    final data = response['data'];
    if (data is! Map) return;

    final nearbyDrivers = data['nearby_drivers'];
    if (nearbyDrivers is! List || nearbyDrivers.isEmpty) return;

    final icon = await _resolveNearbyDriverIcon(rideOption);
    final filterByOnline = _listShouldFilterByOnline(nearbyDrivers);

    for (final driver in nearbyDrivers) {
      if (driver is! Map) continue;

      final driverMap = Map<dynamic, dynamic>.from(driver);
      if (!_isDriverOnline(driverMap, strict: filterByOnline)) continue;

      final driverId = '${driver['id'] ?? driver['driver_id'] ?? ''}'.trim();
      if (driverId.isEmpty) continue;

      final marker = _nearbyDriverMarker(driverId, driverMap, icon);
      if (marker != null) _nearbyDriverMarkers[driverId] = marker;
    }

    _syncMarkersOnMap();
  }

  OriginDestinationModel? originDestinationModel;

  Set<Marker> markers = {};
  Set<Polyline> _polyLines = <Polyline>{};

  void setMapMarkerPoliline() async {
    // Without a route the line is drawn straight; the markers' intro still runs.
    try {
      _routePoints = (await HomeService.getRoute(
        sourceLatLog!,
        destinationLatLog!,
      )).points;
    } catch (e) {
      debugPrint('[BookVehicleScreen] route fetch failed: $e');
      _routePoints = [sourceLatLog!, destinationLatLog!];
    }

    _routeLoaded = true;
    _maybeStartIntro();
  }

  /// Bumped whenever [markers] or [_polyLines] change during the intro, so
  /// only the map rebuilds on each animation frame, not the whole screen.
  final ValueNotifier<int> _mapRevision = ValueNotifier(0);

  List<LatLng> _routePoints = [];

  /// Distance along the route at each point, for drawing it progressively.
  List<double> _routeLengths = [];

  late final AnimationController _routeController = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 2200),
  )..addListener(_drawRouteProgress);

  bool _routeLoaded = false;
  bool _markersLoaded = false;
  bool _mapReady = false;
  bool _introStarted = false;

  /// Plays once when the route, the marker icons and the map are all ready:
  /// pickup pops in, the route draws toward the destination, then the
  /// destination pin pops in.
  Future<void> _maybeStartIntro() async {
    if (_introStarted ||
        !_routeLoaded ||
        !_markersLoaded ||
        !_mapReady ||
        !mounted) {
      return;
    }
    _introStarted = true;

    // Let the camera finish framing the route first.
    await Future.delayed(Duration(milliseconds: 350));
    await _popInMarker(_pickupMarker, _pickupFrames);
    if (!mounted) return;

    if (_routePoints.length >= 2) {
      _routeLengths = [0];
      for (var i = 1; i < _routePoints.length; i++) {
        final a = _routePoints[i - 1];
        final b = _routePoints[i];
        _routeLengths.add(
          _routeLengths.last +
              math.sqrt(
                math.pow(b.latitude - a.latitude, 2) +
                    math.pow(b.longitude - a.longitude, 2),
              ),
        );
      }
      await _routeController.forward();
    }
    if (!mounted) return;
    await _popInMarker(_destinationMarker, _destinationFrames);
  }

  void _drawRouteProgress() {
    final total = _routeLengths.last;
    final target = Curves.easeInOut.transform(_routeController.value) * total;

    final points = <LatLng>[_routePoints.first];
    for (var i = 1; i < _routePoints.length; i++) {
      if (_routeLengths[i] <= target) {
        points.add(_routePoints[i]);
        continue;
      }
      // Partway along this segment.
      final segment = _routeLengths[i] - _routeLengths[i - 1];
      final t = segment == 0 ? 0.0 : (target - _routeLengths[i - 1]) / segment;
      final a = _routePoints[i - 1];
      final b = _routePoints[i];
      points.add(
        LatLng(
          a.latitude + (b.latitude - a.latitude) * t,
          a.longitude + (b.longitude - a.longitude) * t,
        ),
      );
      break;
    }
    if (points.length < 2) points.add(points.first);

    _polyLines = {
      Polyline(
        polylineId: PolylineId('poly_outline'),
        width: 8,
        color: AppColors.whiteColor,
        points: points,
        endCap: Cap.roundCap,
        startCap: Cap.roundCap,
        jointType: JointType.round,
      ),
      Polyline(
        polylineId: PolylineId('poly'),
        width: 5,
        zIndex: 1,
        color: AppColors.mainPrimaryColor,
        points: points,
        endCap: Cap.roundCap,
        startCap: Cap.roundCap,
        jointType: JointType.round,
      ),
    };
    _mapRevision.value++;
  }

  /// Steps through a marker's pre-rendered scale frames.
  Future<void> _popInMarker(
    Marker Function(BitmapDescriptor icon) buildMarker,
    List<BitmapDescriptor> frames,
  ) async {
    for (final frame in frames) {
      if (!mounted) return;
      final marker = buildMarker(frame);
      markers = {
        ...markers.where((m) => m.markerId != marker.markerId),
        marker,
      };
      _mapRevision.value++;
      await Future.delayed(Duration(milliseconds: 32));
    }
  }

  LatLng? sourceLatLog;
  LatLng? destinationLatLog;

  GoogleMapController? _googleMapController;

  Future<void> onMapCreated(GoogleMapController controller) async {
    _googleMapController = controller;
    await Future.delayed(Duration(milliseconds: 50));
    _fitRoute();
    _mapReady = true;
    _maybeStartIntro();
  }

  /// Frames pickup and destination inside the map area left above the sheet.
  void _fitRoute() {
    final source = sourceLatLog;
    final destination = destinationLatLog;
    if (_googleMapController == null || source == null || destination == null) {
      return;
    }
    _googleMapController!.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(
            math.min(source.latitude, destination.latitude),
            math.min(source.longitude, destination.longitude),
          ),
          northeast: LatLng(
            math.max(source.latitude, destination.latitude),
            math.max(source.longitude, destination.longitude),
          ),
        ),
        60,
      ),
    );
  }

  /// Height of the collapsed bottom sheet, used as the map's bottom padding
  /// so the route stays visible above it.
  final GlobalKey _sheetKey = GlobalKey();
  double _sheetHeight = 0;
  Timer? _measureTimer;

  void _measureSheet() {
    if (!mounted || _sheetExpanded.value) return;
    final height = _sheetKey.currentContext?.size?.height;
    if (height == null || (height - _sheetHeight).abs() < 1) return;
    setState(() => _sheetHeight = height);
    _fitRoute();
  }

  /// Re-measures once the sheet has settled (e.g. after it collapses or the
  /// ride options finish loading), not on every animation frame.
  bool _onSheetSizeChanged(SizeChangedLayoutNotification _) {
    _measureTimer?.cancel();
    _measureTimer = Timer(Duration(milliseconds: 300), _measureSheet);
    return true;
  }

  /// Collapsed: one ride card plus a peek of the next, payment and confirm.
  /// Expanded: every ride option and the promo row.
  final RxBool _sheetExpanded = false.obs;
  final Map<int, GlobalKey> _rideCardKeys = {};
  static const Duration _sheetAnimation = Duration(milliseconds: 450);

  double get _collapsedListHeight => 104.h;

  void _setSheetExpanded(bool expanded) {
    if (_sheetExpanded.value == expanded) return;
    _sheetExpanded.value = expanded;
    if (expanded) return;
    // Keep the selected ride in view once the list has shrunk.
    Future.delayed(_sheetAnimation, () {
      final cardContext =
          _rideCardKeys[selectedVehicleIndex.value]?.currentContext;
      if (!mounted || cardContext == null || !cardContext.mounted) return;
      Scrollable.ensureVisible(cardContext, duration: _sheetAnimation);
    });
  }

  /// Scrolling the list up expands the sheet; pulling it down past the top
  /// collapses it.
  bool _onRideListScroll(ScrollNotification notification) {
    if (!_sheetExpanded.value) {
      final scrolledUp =
          (notification is ScrollUpdateNotification &&
              notification.dragDetails != null &&
              (notification.scrollDelta ?? 0) > 0) ||
          (notification is OverscrollNotification &&
              notification.dragDetails != null &&
              notification.overscroll > 0);
      if (scrolledUp) _setSheetExpanded(true);
    } else if (notification is OverscrollNotification &&
        notification.dragDetails != null &&
        notification.overscroll < 0) {
      _setSheetExpanded(false);
    }
    return false;
  }

  RxInt selectedVehicleIndex = 0.obs;
  RxString paymentType = "Cash".obs;

  static const double _markerPad = 24;
  static const double _pickupMarkerSize = 26;
  static const double _destinationMarkerSize = 42;

  /// Scale of each pop-in frame: grows past full size, then settles.
  static final List<double> _popScales = List.generate(
    9,
    (i) => math.max(0.05, Curves.easeOutBack.transform((i + 1) / 9)),
  );

  List<BitmapDescriptor> _pickupFrames = [];
  List<BitmapDescriptor> _destinationFrames = [];

  /// Pickup: dark rounded square. Destination: primary-color pin whose
  /// sharp bottom-left corner marks the spot. Both have a white border.
  /// Each is rendered at every pop-in scale; the last frame is full size.
  Future<void> _createCustomMarker() async {
    final frames = await Future.wait([
      for (final scale in _popScales)
        _createMarkerIcon(
          size: _pickupMarkerSize,
          radius: BorderRadius.circular(6),
          color: AppColors.woodsmoke,
          shadow: BoxShadow(
            color: AppColors.woodsmoke.withValues(alpha: 0.3),
            offset: Offset(0, 4),
            blurRadius: 12,
          ),
          scale: scale,
          pivot: Alignment.center,
        ),
      for (final scale in _popScales)
        _createMarkerIcon(
          size: _destinationMarkerSize,
          radius: BorderRadius.only(
            topLeft: Radius.circular(21),
            topRight: Radius.circular(21),
            bottomRight: Radius.circular(21),
            bottomLeft: Radius.circular(4),
          ),
          color: AppColors.mainPrimaryColor,
          shadow: BoxShadow(
            color: AppColors.mainPrimaryColor.withValues(alpha: 0.45),
            offset: Offset(0, 8),
            blurRadius: 18,
          ),
          // Grow out of the pin's point.
          scale: scale,
          pivot: Alignment.bottomLeft,
        ),
    ]);
    _pickupFrames = frames.sublist(0, _popScales.length);
    _destinationFrames = frames.sublist(_popScales.length);
    _markersLoaded = true;
    _maybeStartIntro();
  }

  Marker _pickupMarker(BitmapDescriptor icon) => Marker(
    markerId: const MarkerId('origin'),
    position: sourceLatLog!,
    icon: icon,
    anchor: const Offset(0.5, 0.5),
  );

  Marker _destinationMarker(BitmapDescriptor icon) {
    const extent = _destinationMarkerSize + _markerPad * 2;
    return Marker(
      markerId: const MarkerId('destination'),
      position: destinationLatLog!,
      onTap: _leaveScreen,
      icon: icon,
      anchor: const Offset(
        _markerPad / extent,
        (_markerPad + _destinationMarkerSize) / extent,
      ),
    );
  }

  Future<BitmapDescriptor> _createMarkerIcon({
    required double size,
    required BorderRadius radius,
    required Color color,
    required BoxShadow shadow,
    double scale = 1,
    Alignment pivot = Alignment.center,
  }) async {
    const borderWidth = 3.0;
    final extent = size + _markerPad * 2;
    final pixelRatio =
        WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;

    final recorder = ui.PictureRecorder();
    final shapeRect = Rect.fromLTWH(_markerPad, _markerPad, size, size);
    // Scale around the pivot so the anchor point stays put between frames.
    final pivotPoint = pivot.withinRect(shapeRect);
    final canvas = Canvas(recorder)
      ..scale(pixelRatio)
      ..translate(pivotPoint.dx, pivotPoint.dy)
      ..scale(scale)
      ..translate(-pivotPoint.dx, -pivotPoint.dy);
    final outer = radius.toRRect(shapeRect);

    canvas.drawRRect(
      outer.shift(shadow.offset),
      Paint()
        ..color = shadow.color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadow.blurSigma),
    );
    canvas.drawRRect(outer, Paint()..color = AppColors.whiteColor);
    canvas.drawRRect(outer.deflate(borderWidth), Paint()..color = color);

    final image = await recorder.endRecording().toImage(
      (extent * pixelRatio).ceil(),
      (extent * pixelRatio).ceil(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.bytes(
      bytes!.buffer.asUint8List(),
      width: extent,
      height: extent,
    );
  }

  /// Price of [index], or the discounted price when a promo is applied to it.
  String _amountFor(int index) {
    final promo = _appliedPromo;
    if (selectedVehicleIndex.value == index && promo != null) {
      return "${promo['final_amount']}";
    }
    return _rideOptionAt(index)?.currentPrice ?? "0";
  }

  static final RegExp _leadingNumber = RegExp(r'\d+');

  /// Option with the shortest pickup ETA, or -1 when it can't be told apart.
  int _fastestIndex(List<RideOption> options) {
    if (options.length < 2) return -1;
    int? best;
    int? bestMinutes;
    bool tie = false;
    for (var i = 0; i < options.length; i++) {
      final match = _leadingNumber.firstMatch(options[i].estimatedTime ?? "");
      final minutes = match == null ? null : int.tryParse(match.group(0)!);
      if (minutes == null) continue;
      if (bestMinutes == null || minutes < bestMinutes) {
        best = i;
        bestMinutes = minutes;
        tie = false;
      } else if (minutes == bestMinutes) {
        tie = true;
      }
    }
    return best == null || tie ? -1 : best;
  }

  /// "18 min · 7.4 km" from the booking's route estimate.
  String? _tripInfo() {
    final booking = homeController.bookingCreateModel.value?.data?.booking;
    final parts = Utils.tripDurationDistance(
      booking?.duration,
      booking?.distance,
    );
    return parts.isEmpty ? null : parts.join(" · ");
  }

  String _paymentLabel() {
    if (paymentType.value.toLowerCase() == 'wallet' &&
        Get.isRegistered<WalletController>()) {
      final balance = Get.find<WalletController>()
          .walletModel
          .value
          ?.data
          ?.walletInfo
          ?.availableBalance;
      if (balance != null) {
        return AppString.walletWithBalance.trParams({
          'amount': Utils.formatCurrency("$balance"),
        });
      }
    }
    return Utils.localizedPaymentMethod(paymentType.value);
  }

  Future<void> _openPaymentPicker() async {
    if (_selectedRideOption == null) return;
    final method = await PayWithSheet.show(
      amount: _amountFor(selectedVehicleIndex.value),
      currentMethod: paymentType.value,
    );
    if (method != null) paymentType.value = method;
  }

  Future<void> _openOffers() async {
    final rideOption = _selectedRideOption;
    if (rideOption == null) return;
    final promo = _appliedPromo;
    Map? res = await Navigation.pushNamed(
      Routes.offerScreen,
      params: {
        "vehicleId": _rideTypeIdOf(rideOption),
        "offerCode": promo == null ? "" : "${promo['promo_code']}",
      },
    );
    if (res != null) codeApply.value = res;
  }

  /// Books the selected ride, first asking to accept any unpaid
  /// cancellation charge from a previous trip.
  void _confirmRide() {
    final data = homeController.bookingCreateModel.value?.data;
    if (data == null || _selectedRideOption == null) {
      AppSnackBar.showErrorSnackBar(
        message: AppString.somethingWentWrong.tr,
        isError: true,
      );
      return;
    }

    if ("${data.debtAmount ?? ""}".isEmpty) {
      _bookSelectedRide();
      return;
    }

    AppDialog.commonDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      childs: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CustomImage(
            image: IconAsset.infoCircle,
            ht: 40.w,
            wt: 40.w,
            fit: BoxFit.cover,
          ),
          16.verticalSpace,
          CommonText(
            string: AppString.cancellationChargeForPreviousTrip.trParams({
              'amount': Utils.formatCurrency("${data.debtAmount ?? ""}"),
            }),
            softWrap: true,
            color: AppColors.redColor,
            fontSize: 18.sp,
            fontWeight: FontWeight.w500,
            textAlign: TextAlign.center,
          ),
          16.verticalSpace,
          CustomButton(
            text: AppString.goAhead.tr,
            onTap: () {
              Get.back();
              _bookSelectedRide();
            },
          ),
          12.verticalSpace,
          CustomButton(
            buttonColor: AppColors.whiteColor,
            borderColor: AppColors.mainPrimaryColor,
            text: AppString.goBack.tr,
            onTap: () {
              Get.back();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _bookSelectedRide() async {
    final data = homeController.bookingCreateModel.value?.data;
    // Fall back to the pickup this screen was opened with if the booking
    // has no usable coordinates.
    final lat =
        double.tryParse(data?.booking?.pickupLatitude ?? "") ??
        sourceLatLog?.latitude ??
        0;
    final lng =
        double.tryParse(data?.booking?.pickupLongitude ?? "") ??
        sourceLatLog?.longitude ??
        0;
    try {
      final booked = await homeController.bookVehicle(
        bookingId: _bookingId,
        vehicleId: _rideTypeIdOf(_selectedRideOption),
        latLng: LatLng(lat, lng),
        paymentType: paymentType.value.toLowerCase(),
      );
      if (booked == false) codeApply.clear();
    } catch (e, st) {
      debugPrint('[BookVehicleScreen] booking failed: $e\n$st');
      codeApply.clear();
      AppSnackBar.showErrorSnackBar(
        message: e is AppException
            ? e.message
            : AppString.somethingWentWrong.tr,
        isError: true,
      );
    }
  }

  void _onRideOptionTap(int index) {
    if (selectedVehicleIndex.value == index) return;
    selectedVehicleIndex.value = index;
    codeApply.value = {};
    _subscribeForSelectedRideType(index);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarBrightness: Brightness.light,
        statusBarColor: AppColors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) {
            return;
          }

          _leaveScreen();
        },
        child: Scaffold(
          backgroundColor: AppColors.whiteColor,
          body: Stack(
            children: [
              Positioned.fill(
                child: ValueListenableBuilder<int>(
                  valueListenable: _mapRevision,
                  builder: (context, _, _) => AppMap(
                    padding: EdgeInsets.only(
                      top: MediaQuery.paddingOf(context).top + 52.h,
                      bottom: _sheetHeight,
                    ),
                    target: originDestinationModel?.oLatLng ?? LatLng(0, 0),
                    onMapCreated: onMapCreated,
                    markers: markers,
                    polylines: _polyLines,
                  ),
                ),
              ),
              SafeArea(
                bottom: false,
                child: Obx(
                  () => BookVehicleTopBar(
                    onBack: _leaveScreen,
                    destination:
                        originDestinationModel?.dName ??
                        originDestinationModel?.dAddress ??
                        "",
                    tripInfo: homeController.bookRideLoading.value
                        ? null
                        : _tripInfo(),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: ConstrainedBox(
                  // Expanded sheet stops just below the top bar.
                  constraints: BoxConstraints(
                    maxHeight:
                        MediaQuery.sizeOf(context).height -
                        MediaQuery.paddingOf(context).top -
                        64.h,
                  ),
                  child: NotificationListener<SizeChangedLayoutNotification>(
                    onNotification: _onSheetSizeChanged,
                    child: SizeChangedLayoutNotifier(
                      child: KeyedSubtree(key: _sheetKey, child: _buildSheet()),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSheet() {
    return Container(
      padding: EdgeInsets.only(
        top: 10.h,
        bottom: 20.h + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: AppColors.whiteColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30.r)),
        boxShadow: mapSheetShadow(),
      ),
      child: Obx(() {
        final loading = homeController.bookRideLoading.value;
        final expanded = _sheetExpanded.value;
        final noService =
            !loading && homeController.bookingCreateModel.value == null;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8.h,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _setSheetExpanded(!_sheetExpanded.value),
              onVerticalDragUpdate: (details) {
                if (details.delta.dy < -2) _setSheetExpanded(true);
                if (details.delta.dy > 2) _setSheetExpanded(false);
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8.h,
                children: [
                  const Center(child: SheetHandle()),
                  Padding(
                    padding: EdgeInsets.fromLTRB(20.w, 4.h, 20.w, 2.h),
                    child: CommonText(
                      string: AppString.chooseARide.tr,
                      fontSize: 19.sp,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.38,
                      color: AppColors.woodsmoke,
                    ),
                  ),
                ],
              ),
            ),
            if (noService)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 40.h),
                child: CommonText(
                  string: AppString.noServiceAvailable.tr,
                  fontSize: 14.sp,
                  color: AppColors.manatee,
                  textAlign: TextAlign.center,
                ),
              )
            else ...[
              Flexible(
                child: AnimatedSize(
                  duration: _sheetAnimation,
                  curve: Curves.easeInOutCubic,
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: expanded
                          ? double.infinity
                          : _collapsedListHeight,
                    ),
                    child: loading ? _buildSkeletonList() : _buildRideList(),
                  ),
                ),
              ),
              Skeletonizer(
                enabled: loading,
                child: IgnorePointer(
                  ignoring: loading,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AnimatedSize(
                          duration: _sheetAnimation,
                          curve: Curves.easeInOutCubic,
                          child: expanded
                              ? Padding(
                                  padding: EdgeInsets.only(bottom: 8.h),
                                  child: _buildPromoRow(),
                                )
                              : SizedBox(width: double.infinity),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 8.h,
                          children: [
                            PaymentMethodRow(
                              label: _paymentLabel(),
                              onTap: _openPaymentPicker,
                            ),
                            _buildConfirmButton(),
                            CommonText(
                              string: AppString.pressAndHoldToConfirm.tr,
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w300,
                              color: AppColors.manatee,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      }),
    );
  }

  /// Stand-in shown by the skeleton while ride options load.
  static final RideOption _skeletonRideOption = RideOption(
    type: "Ride option",
    description: "Ride description",
    capacity: "4",
    currentPrice: "100",
    estimatedTime: "2 min",
  );

  Widget _buildSkeletonList() {
    return Skeletonizer(
      enabled: true,
      child: ListView.separated(
        shrinkWrap: true,
        physics: NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(20.w, 2.h, 20.w, 2.h),
        separatorBuilder: (context, index) => 9.verticalSpace,
        itemCount: 3,
        itemBuilder: (context, index) => SelectVehicleWidget(
          rideOption: _skeletonRideOption,
          newAmount: "",
          borderEnable: false,
          onTap: () {},
        ),
      ),
    );
  }

  Widget _buildRideList() {
    final options = _rideOptions;
    final fastest = _fastestIndex(options);
    return NotificationListener<ScrollNotification>(
      onNotification: _onRideListScroll,
      child: ListView.separated(
        shrinkWrap: true,
        physics: AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
        padding: EdgeInsets.fromLTRB(20.w, 2.h, 20.w, 12.h),
        separatorBuilder: (context, index) => 9.verticalSpace,
        itemCount: options.length,
        itemBuilder: (context, index) => Obx(
          () => SelectVehicleWidget(
            key: _rideCardKeys.putIfAbsent(index, GlobalKey.new),
            borderEnable: selectedVehicleIndex.value == index,
            rideOption: options[index],
            isFastest: index == fastest,
            onTap: () => _onRideOptionTap(index),
            newAmount: _amountFor(index),
          ),
        ),
      ),
    );
  }

  Widget _buildPromoRow() {
    final promo = _appliedPromo;
    final rideOption = _selectedRideOption;
    if (promo == null || rideOption == null) {
      return PromoCodeRow(onTap: _openOffers);
    }
    final price = double.tryParse(rideOption.currentPrice ?? "");
    final finalPrice = double.tryParse(_amountFor(selectedVehicleIndex.value));
    final saved = price != null && finalPrice != null && price > finalPrice
        ? Utils.formatCurrency("${price - finalPrice}")
        : null;
    return PromoCodeRow(
      onTap: _openOffers,
      code: "${promo['promo_code']}",
      savedAmount: saved,
    );
  }

  Widget _buildConfirmButton() {
    final rideOption = _selectedRideOption;
    return HoldToConfirmButton(
      title: AppString.confirmRideType.trParams({
        'ride': rideOption?.type ?? "",
      }),
      price: rideOption == null
          ? ""
          : Utils.formatCurrency(_amountFor(selectedVehicleIndex.value)),
      onConfirmed: _confirmRide,
      onHoldTooShort: () => AppSnackBar.showErrorSnackBar(
        message: AppString.pressAndHoldToConfirm.tr,
      ),
    );
  }
}
