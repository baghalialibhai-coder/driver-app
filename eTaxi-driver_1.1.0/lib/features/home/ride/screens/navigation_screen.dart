import 'dart:async';
import 'dart:convert';
import 'dart:math' as Math;

import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/utils/location_utils.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/home_map/screens/home_screen.dart';
import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart' as html;
import 'package:e_taxi/features/home/common/repositories/home_service.dart';
import 'package:e_taxi/features/home/ride/models/route_model.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/notification/firebase_notification_new.dart';
import 'package:e_taxi/core/network/socket_channel.dart';
import 'package:e_taxi/core/constants/api_constants.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/commons/widgets/dialog.dart';
import 'package:e_taxi/features/auth/models/ride_type_list_model.dart' as rideType;
import 'package:e_taxi/features/home/common/widgets/icon_widget.dart';
import 'package:e_taxi/features/home/common/widgets/list_tile_widget.dart';

class MapNavigationScreen extends StatefulWidget {
  const MapNavigationScreen({super.key});

  @override
  State<MapNavigationScreen> createState() => _MapNavigationScreenState();
}

class _MapNavigationScreenState extends State<MapNavigationScreen>
    with LoadingMixin {
  RxBool switchToggle = true.obs;

  final Completer<GoogleMapController> _controller =
  Completer<GoogleMapController>();

  Future<void> cameraPositionUpdate(LatLng post) async {
    GoogleMapController controller = await _controller.future;

    CameraPosition cameraPosition = CameraPosition(target: post, zoom: 13);

    await controller.animateCamera(
      CameraUpdate.newCameraPosition(cameraPosition),
    );
  }

  RxString _estimateDistance = "".obs;
  RxString _estimatedTime = "".obs;

  DateTime _lastApiCall = DateTime.now().subtract(Duration(seconds: 3));

  RxBool showNavigation = false.obs;

  RxBool inPlace = false.obs;
  StreamSubscription<LatLng?>? _subscription;
  Worker? _polylineRedrawWorker;
  LatLng? prevPos;
  double _driverBearing = 0;
  // Ignore GPS noise so icon doesn't jump/spin when driver is stationary.
  static const double _minMoveMetersForMarker = 5;
  static const double _minMoveMetersForBearing = 8;

  double getBearing(LatLng start, LatLng end) {
    double lat1 = start.latitude * (3.14159265359 / 180.0);
    double lon1 = start.longitude * (3.14159265359 / 180.0);
    double lat2 = end.latitude * (3.14159265359 / 180.0);
    double lon2 = end.longitude * (3.14159265359 / 180.0);

    double dLon = lon2 - lon1;
    double y = Math.sin(dLon) * Math.cos(lat2);
    double x =
        Math.cos(lat1) * Math.sin(lat2) -
            Math.sin(lat1) * Math.cos(lat2) * Math.cos(dLon);
    double bearing = Math.atan2(y, x);
    bearing = bearing * 180.0 / 3.14159265359;
    bearing = (bearing + 360) % 360;
    return bearing;
  }

  BitmapDescriptor? customIcon;
  Future<BitmapDescriptor?>? _customIconFuture;
  int _driverMarkerSeq = 0;

  Future<BitmapDescriptor?> _loadRideTypeIcon() async {
    List<rideType.RideType> data = homeController.rideTypeList
        .where(
          (_element) =>
      (_element.id ?? "") ==
          (rideDataModel.value?.booking?.rideType?.id ?? ""),
    )
        .toList();
    String url = data.isEmpty ? "" : data.first.mapIcon ?? "";
    if (url.isEmpty) return null;
    return Utils().markerUrlToSet(url);
  }

  Future<void> setDriverMarker(LatLng latLong) async {
    final int seq = ++_driverMarkerSeq;

    if (customIcon == null) {
      // Share one download across concurrent location updates.
      _customIconFuture ??= _loadRideTypeIcon();
      customIcon = await _customIconFuture;
      if (customIcon == null) {
        _customIconFuture = null;
      }
    }

    // A newer location update already drew the marker.
    if (seq != _driverMarkerSeq) return;

    final markers = _marker.value
        .where((element) => element.markerId.value != "driver")
        .toSet();
    markers.add(
      Marker(
        markerId: MarkerId("driver"),
        icon: customIcon ?? Utils().carIcon ?? BitmapDescriptor.defaultMarker,
        position: latLong,
        rotation: _driverBearing,
        flat: true,
        anchor: const Offset(0.5, 0.5),
      ),
    );
    _marker.value = markers;
  }

  void _resetRouteForRedraw() {
    homeController.isDrawPoliLine.value = false;
  }

  Future<void> _handleLocationUpdate(LatLng newPos) async {
    DateTime now = DateTime.now();
    if (now.difference(_lastApiCall).inSeconds >= 3 && isConnectionDone) {
      locationServerSend(newPos);
      _lastApiCall = now;
    }

    if (Utils().carIcon == null) {
      await Utils().setCarMarker();
    }

    final lastPos = prevPos;
    if (lastPos == null) {
      await setDriverMarker(newPos);
      prevPos = newPos;
    } else {
      final movedMeters = Geolocator.distanceBetween(
        lastPos.latitude,
        lastPos.longitude,
        newPos.latitude,
        newPos.longitude,
      );

      // Stationary / GPS jitter: keep marker fixed.
      if (movedMeters >= _minMoveMetersForMarker) {
        if (movedMeters >= _minMoveMetersForBearing) {
          _driverBearing = getBearing(lastPos, newPos);
        }
        await setDriverMarker(newPos);
        prevPos = newPos;
      }
    }

    final riderModel = rideDataModel.value;
    if (riderModel == null) return;

    final pickupLatLng = LatLng(
      double.parse(riderModel.pickup?.latitude ?? "0.0"),
      double.parse(riderModel.pickup?.longitude ?? "0.0"),
    );
    final dropoffLatLng = LatLng(
      double.parse(riderModel.dropoff?.latitude ?? "0.0"),
      double.parse(riderModel.dropoff?.longitude ?? "0.0"),
    );

    if (!homeController.isDrawPoliLine.value) {
      final bool isGoingToPickup =
          homeController.rideStatus.value == RideStatus.accepted.code;
      final LatLng routeOriginLatLng =
          LatLng(newPos.latitude, newPos.longitude);
      final LatLng routeDestinationLatLng =
          isGoingToPickup ? pickupLatLng : dropoffLatLng;

      _marker.value.removeWhere(
        (element) =>
            element.markerId.value == "destination" ||
            element.markerId.value == "pickup",
      );

      _marker.value.add(
        Marker(
          markerId: MarkerId(isGoingToPickup ? "pickup" : "destination"),
          icon: Utils().customIcon ?? BitmapDescriptor.defaultMarker,
          position: routeDestinationLatLng,
        ),
      );

      await _drawRoute(
        origin: routeOriginLatLng,
        destination: routeDestinationLatLng,
      );
      _marker.refresh();
    }

    if (homeController.rideStatus.value == RideStatus.started.code) {
      firstLat = secoundLat;
      firstLong = secoundLong;
      secoundLat = newPos.latitude;
      secoundLong = newPos.longitude;

      if (firstLat != 0 &&
          firstLong != 0 &&
          firstLat != secoundLat &&
          firstLong != secoundLong) {
        totalDistance += Geolocator.distanceBetween(
          firstLat,
          firstLong,
          secoundLat,
          secoundLong,
        );
        LogUtils.printAction("TOTAL DISTANCE:::::::${totalDistance}");
      }
    }
    if (homeController.rideStatus.value == RideStatus.arrived.code) {
      firstLat = 0.0;
      firstLong = 0.0;
      secoundLat = 0.0;
      secoundLong = 0.0;
      totalDistance = 0;
    }
  }

  Future<void> _initializeMapRoute() async {
    LatLng? location = LocationService().currentUserLatLg.value;
    if (location == null) {
      await LocationService().getCurrentLocation(requestIfNeeded: false);
      location = LocationService().currentUserLatLg.value;
    }
    if (location != null) {
      await _handleLocationUpdate(location);
    }
  }

  @override
  void initState() {
    super.initState();

    socketAuthConnection();
    chatSocketConnection();
    _listenChatSocket();
    _subscription = LocationService().currentUserLatLg.listen((data) async {
      if (data != null) {
        await _handleLocationUpdate(LatLng(data.latitude, data.longitude));
      }
    });

    _polylineRedrawWorker = ever(homeController.isDrawPoliLine, (drawn) {
      if (drawn == false) {
        // A new leg (e.g. pickup → drop) must not wait out an earlier
        // failure's cool-down.
        _routeRetryAt = null;
        final location = LocationService().currentUserLatLg.value;
        if (location != null) {
          _handleLocationUpdate(location);
        }
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeMapRoute();
    });
  }

  final SocketChannelService _socketService = SocketChannelService();

  bool isConnectionDone = false;
  StreamSubscription<dynamic>? _chatSocketStream;
  final homeController = Get.find<HomeController>();

  String get _activeBookingId => homeController.activeBookingId();

  Future<void> chatSocketConnection() async {
    try {
      if (Constants.socketId.isEmpty) {
        await Future.delayed(const Duration(seconds: 3));
      }

      final bookingId = _activeBookingId;
      if (bookingId.isEmpty) return;

      final response = await Api().post(
        ApiConstants.socketAuthentication,
        bodyData: {
          "socket_id": Constants.socketId,
          "channel_name": "private-chat.booking.$bookingId",
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _socketService.sendPusherEvent("pusher:subscribe", {
          "channel": "private-chat.booking.$bookingId",
          "auth": "${data['auth']}",
        });
      }
    } catch (e, st) {
      LogUtils.printError("CHAT SOCKET AUTH ERROR $e, $st");
    }
  }

  void _listenChatSocket() {
    _chatSocketStream?.cancel();
    _chatSocketStream = _socketService.onSocketDataListen.listen((events) {
      try {
        if (events == null) return;
        final event = jsonDecode(events);
        if (event['event'] != 'client-send-message') return;

        final bookingId = _activeBookingId;
        final channel = event['channel']?.toString() ?? '';
        if (channel.isNotEmpty && !channel.endsWith(bookingId)) return;

        final payload = jsonDecode(event['data']);
        final userId = AppPreference.getString(AppPreference.userId);
        final senderId =
            payload['sender']?['id']?.toString() ??
            payload['sender_id']?.toString() ??
            '';
        if (senderId == userId || payload['is_from_me'] == true) return;

        final notificationData = <String, dynamic>{
          'chat_id': '${payload['id'] ?? payload['chat_id'] ?? ''}',
          'booking_id': bookingId,
          'message': payload['message']?.toString() ?? '',
        };

        if (shouldSuppressChatNotification(notificationData)) return;

        FireBaseNotification().showNotificationFromData(
          title: payload['sender']?['name']?.toString() ??
              AppString.newMessage.tr,
          body: payload['message']?.toString() ?? '',
          data: notificationData,
          id: notificationData['chat_id']!.hashCode,
        );
      } catch (e, st) {
        LogUtils.printError("CHAT SOCKET listen error: $e, $st");
      }
    });
  }

  Future<void> socketAuthConnection() async {
    try {
      if (Constants.socketId.isEmpty) {
        await Future.delayed(Duration(seconds: 3));
      }

      final response = await Api().post(
        ApiConstants.driverAuthentication,
        bodyData: {
          "socket_id": Constants.socketId,
          "channel_name":
          "private-driver-location.booking.$_activeBookingId",
        },
      );

      if (response.statusCode == 200) {
        var data = jsonDecode(response.body);

        _socketService.sendPusherEvent("pusher:subscribe", {
          "channel":
          "private-driver-location.booking.$_activeBookingId",
          "auth": "${data['auth']}",
        });
        isConnectionDone = true;
      } else {
        throw "Statuscode :${response.statusCode} ::${response.body}";
      }
    } catch (e, st) {
      LogUtils.printError("SOCKET AUTH ERROR $e, $st");
    } finally {}
  }

  Future<void> locationServerSend(LatLng latLong) async {
    try {
      _socketService.sendPusherEventChanel(
        "client-driver-location-update",
        {
          "booking_id": _activeBookingId,
          "latitude": latLong.latitude,
          "longitude": latLong.longitude,
        },
        channel:
        "private-driver-location.booking.$_activeBookingId",
      );
    } catch (e) {}
  }

  double totalDistance = 0.0;
  double firstLat = 0.0;
  double firstLong = 0.0;
  double secoundLat = 0.0;
  double secoundLong = 0.0;


  Rx<Set<Polyline>> _polylines = Rx<Set<Polyline>>({});
  Rx<Set<Marker>> _marker = Rx<Set<Marker>>({});

  /// Fetches the route from the backend and updates the polyline, ETA,
  /// distance and turn instruction. Leaves [HomeController.isDrawPoliLine]
  /// false on failure so the next location update retries.
  Future<void> _drawRoute({
    required LatLng origin,
    required LatLng destination,
  }) async {
    if (_isFetchingRoute) return;
    final retryAt = _routeRetryAt;
    if (retryAt != null && DateTime.now().isBefore(retryAt)) return;

    _isFetchingRoute = true;
    RouteModel? route;
    try {
      route = await HomeServices.getRoute(
        origin: origin,
        destination: destination,
      );
    } catch (e) {
      LogUtils.printError("Route fetch failed: $e");
    } finally {
      _isFetchingRoute = false;
    }
    // Location updates arrive about every second; without a cool-down a
    // persistent failure (404 no route, 502/503 Google error) would retry
    // that often and hit the backend's 20 requests/minute limit.
    if (route == null || route.points.isEmpty) {
      _routeRetryAt = DateTime.now().add(_routeRetryDelay);
      return;
    }
    _routeRetryAt = null;

    _polylines.value = {
      Polyline(
        geodesic: true,
        visible: true,
        polylineId: PolylineId('poly'),
        width: 3,
        color: AppColors.textCaptionColor,
        points: route.points,
        endCap: Cap.roundCap,
        startCap: Cap.buttCap,
      ),
    };
    homeController.isDrawPoliLine.value = true;
    _polylines.refresh();

    _estimateDistance.value =
        "${(route.distanceMeters / 1000).toStringAsFixed(2)} Km";
    _estimatedTime.value = "${(route.durationSeconds / 60).round()} min";
    showInstractionStep.value = route.instruction ?? "";
  }

  RxString showInstractionStep = "".obs;
  bool _isFetchingRoute = false;
  DateTime? _routeRetryAt;
  static const _routeRetryDelay = Duration(seconds: 15);

  @override
  void dispose() {
    _subscription?.cancel();
    _chatSocketStream?.cancel();
    _polylineRedrawWorker?.dispose();
    super.dispose();
  }

  String timeString({required int time}) {
    final minute = (time ~/ 60);
    final second = (time % 60);
    String sec = second.toString();
    if (second < 10) {
      sec = "0$sec";
    }
    return "0$minute:$sec";
  }

  void _showFreeWaitDetails(BuildContext context) {
    final waitingTimeLimit =
        rideDataModel.value?.booking?.rideType?.waitingTimeLimit ?? "0";
    final waitingChargePerMinute =
        rideDataModel.value?.booking?.rideType?.waitingChargePerMinute ?? "0";
    final rate = Utils.formatCurrency(waitingChargePerMinute);
    final unit = AppString.min.tr;

    AppDialog.commonDialog(
      context: context,
      childs: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          CommonText(
            string: AppString.freeWaitTitle.tr,
            fontWeight: FontWeight.w600,
            fontSize: 20.sp,
          ),
          16.verticalSpace,
          CommonText(
            string: _localizedWithPlaceholders(
              translated: AppString.freeWaitDetailFreeTime.tr,
              fallback: AppString.freeWaitDetailFreeTimeTemplate,
              requiredPlaceholders: const ['@minutes'],
            )
                .replaceAll('@minutes', waitingTimeLimit)
                .replaceAll('@unit', unit),
            softWrap: true,
          ),
          8.verticalSpace,
          CommonText(
            string: _localizedWithPlaceholders(
              translated: AppString.freeWaitDetailCharge.tr,
              fallback: AppString.freeWaitDetailChargeTemplate,
              requiredPlaceholders: const ['@rate'],
            )
                .replaceAll('@rate', rate)
                .replaceAll('@unit', unit),
            softWrap: true,
          ),
          24.verticalSpace,
          CustomButton(
            text: AppString.close.tr,
            onTap: () => Get.back(),
          ),
        ],
      ),
    );
  }

  String _freeWaitSummaryText() {
    final minutes =
        rideDataModel.value?.booking?.rideType?.waitingTimeLimit ?? '0';
    final rate = Utils.formatCurrency(
      rideDataModel.value?.booking?.rideType?.waitingChargePerMinute,
    );
    return _localizedWithPlaceholders(
      translated: AppString.freeWait3mins.tr,
      fallback: AppString.freeWait3minsTemplate,
      requiredPlaceholders: const ['@minutes', '@rate'],
    )
        .replaceAll('@minutes', minutes)
        .replaceAll('@rate', rate);
  }

  /// If language file missed placeholders (static copy), use fallback template.
  String _localizedWithPlaceholders({
    required String translated,
    required String fallback,
    required List<String> requiredPlaceholders,
  }) {
    final hasAll = requiredPlaceholders.every(translated.contains);
    if (hasAll) return translated;
    return fallback;
  }

  RxBool isPop = false.obs;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Obx(
            () => PopScope(
          canPop: isPop.value,
          onPopInvokedWithResult: (didPop, result) async {
            if (didPop == false) {
              final result = await AppDialog.commonDialog(
                barrierDismiss: false,
                childs: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CommonText(
                      string: "E-Taxi",
                      fontWeight: FontWeight.w600,
                      fontSize: 26.sp,
                    ),
                    16.verticalSpace,
                    CommonText(
                      string: "Are you sure you want to back",
                      fontSize: 16.sp,
                      softWrap: true,
                    ),
                    24.verticalSpace,
                    CustomButton(
                      text: "NO",
                      onTap: () {
                        Get.back(result: false);
                      },
                    ),
                    16.verticalSpace,
                    CustomButton(
                      text: "Yes",
                      buttonColor: AppColors.transparent,
                      borderColor: AppColors.blackColor,
                      onTap: () {
                        Get.back(result: true);
                      },
                    ),
                  ],
                ),
              );
              if (result) {
                isPop.value = true;
                Get.back();
              }
            }
          },
          child: SafeArea(
            bottom: Utils().checkPlatForm,

            child: Obx(
                  () => Stack(
                clipBehavior: Clip.none,
                children: [
                  GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target:
                      LocationService().currentUserLatLg.value ??
                          LatLng(
                            double.parse(
                              rideDataModel.value?.pickup?.latitude ?? '0',
                            ),
                            double.parse(
                              rideDataModel.value?.pickup?.longitude ?? '0',
                            ),
                          ),
                      zoom: 13,
                    ),
                    onMapCreated: (controller) {
                      Future.delayed(Duration(milliseconds: 500), () {
                        _controller.complete(controller);
                      });
                    },

                    onCameraMove: (position) {
                    },
                    zoomControlsEnabled: false,
                    myLocationEnabled: false,
                    myLocationButtonEnabled: false,
                    onCameraIdle: () {},
                    mapType: MapType.normal,
                    polylines: _polylines.value,
                    markers: _marker.value,
                    padding: EdgeInsets.only(top: -8),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          margin: EdgeInsets.only(top: 52.h),
                          padding: EdgeInsets.all(16.w),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(16.r),
                            ),
                            color: AppColors.whiteGrey,
                          ),
                          child: SingleChildScrollView(
                            child: Obx(
                                  () => showNavigation.value
                                  ? Row(
                                mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      showNavigation.value = false;
                                      _resetRouteForRedraw();
                                    },
                                    child: Container(
                                      height: 40.h,
                                      width: 40.h,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppColors.blackColor,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: CustomImage(
                                        image: IconAsset.close,
                                      ),
                                    ),
                                  ),
                                  Obx(
                                        () => Column(
                                      crossAxisAlignment:
                                      CrossAxisAlignment.center,
                                      children: [
                                        CommonText(
                                          string: _estimatedTime.value,
                                          fontSize: 14.sp,
                                          fontWeight: FontWeight.w500,
                                        ),
                                        CommonText(
                                          string: _estimateDistance.value,
                                          color: AppColors.hintTextColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () {
                                      if (LocationService()
                                          .currentUserLatLg
                                          .value !=
                                          null) {
                                        cameraPositionUpdate(
                                          LocationService()
                                              .currentUserLatLg
                                              .value!,
                                        );
                                      }
                                    },
                                    child: Container(
                                      height: 40.h,
                                      width: 40.h,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppColors.blackColor,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: CustomImage(
                                        image: IconAsset.frame,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                                  : homeController.rideStatus.value ==
                                  RideStatus.accepted.code
                                  ? Column(
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                          children: [
                                            CommonText(
                                              string:
                                              "${Utils().getString(rideDataModel.value?.pickup?.address ?? "").first}",
                                              fontSize: 14.sp,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            CommonText(
                                              string:
                                              "${Utils().getString(rideDataModel.value?.dropoff?.address ?? "").first}",
                                              color: AppColors
                                                  .textCaptionColor,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        children: [
                                          IconWidgets(
                                            onTap: () {
                                              showNavigation.value = true;
                                              _resetRouteForRedraw();
                                            },
                                            icon: IconAsset.direct,
                                            ht: 40.w,
                                            bgColor: AppColors
                                                .mainPrimaryColor,
                                          ),
                                          CommonText(
                                            string:
                                            AppString.navigation.tr,
                                            fontWeight: FontWeight.w500,
                                            fontSize: 16.sp,
                                            color: AppColors
                                                .mainPrimaryColor,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),

                                  16.verticalSpace,
                                  ListTileWidget(
                                    title:
                                    "${rideDataModel.value?.customer?.customerName ?? ""}",
                                    image:
                                    rideDataModel.value?.customerProfilePhoto ??
                                        "",

                                    subtitle:
                                    "${rideDataModel.value?.customer?.distanceToCustomer ?? "0"} KM (${rideDataModel.value?.customer?.etaToCustomer ?? ""})",
                                    trailingWidget: Row(
                                      children: [
                                        IconWidgets(
                                          onTap: () {
                                            Utils().launchDialer(
                                              rideDataModel
                                                  .value
                                                  ?.passenger
                                                  ?.phone ??
                                                  "",
                                            );
                                          },
                                          icon: IconAsset.call,
                                          bgColor: AppColors
                                              .textFieldBorderColor,
                                        ),
                                        16.horizontalSpace,
                                        IconWidgets(
                                          onTap: () {
                                            Navigation.pushNamed(
                                              Routes.chatScreen,
                                              params: {
                                                "bookingId": _activeBookingId,
                                              },
                                            );
                                          },
                                          icon: IconAsset.message,
                                          bgColor: AppColors
                                              .textFieldBorderColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                  24.verticalSpace,

                                  CustomButton(
                                    text: AppString.markReach.tr,
                                    onTap: () async {
                                      handleLoading(true);

                                      bool locationPermission =
                                      await LocationService()
                                          .checkBackGroundPermission();

                                      if (locationPermission == false) {
                                        handleLoading(false);
                                        return;
                                      }
                                      handleLoading(false);
                                      await homeController
                                          .updateBookingRideStatus(
                                        bookingId: _activeBookingId,
                                        statusNo: RideStatus.arrived.code,
                                        dropLatLng: LatLng(
                                          double.parse(
                                            rideDataModel
                                                .value
                                                ?.dropoff
                                                ?.latitude ??
                                                "0",
                                          ),
                                          double.parse(
                                            rideDataModel
                                                .value
                                                ?.dropoff
                                                ?.longitude ??
                                                "0",
                                          ),
                                        ),
                                        dropAddress:
                                        rideDataModel
                                            .value
                                            ?.dropoff
                                            ?.address ??
                                            "",
                                      );
                                    },
                                  ).paddingOnly(bottom: 16.h),

                                  CustomButton(
                                    text: AppString.cancelTrip.tr,
                                    onTap: () {
                                      AppDialog.commonDialog(
                                        barrierDismiss: false,
                                        childs: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            CustomImage(
                                              image: IconAsset.infoCircle,
                                              ht: 64.h,
                                              wt: 64.h,
                                            ),
                                            16.verticalSpace,
                                            CommonText(
                                              string: AppString
                                                  .areYouSureCancelTrip
                                                  .tr,
                                              color: AppColors
                                                  .titleTextColor,
                                              softWrap: true,
                                              textAlign: TextAlign.center,
                                            ),
                                            8.verticalSpace,
                                            CommonText(
                                              string: AppString
                                                  .cancelTripAffectYourRate
                                                  .tr,
                                              color: AppColors.bodyText,
                                              softWrap: true,
                                              textAlign: TextAlign.center,
                                            ),
                                            24.verticalSpace,
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: CustomButton(
                                                    text: AppString
                                                        .close
                                                        .tr,
                                                    buttonColor: AppColors
                                                        .transparent,
                                                    borderColor: AppColors
                                                        .blackColor,
                                                    onTap: () {
                                                      Get.back();
                                                    },
                                                  ),
                                                ),
                                                16.horizontalSpace,
                                                Expanded(
                                                  child: CustomButton(
                                                    text: AppString
                                                        .cancel
                                                        .tr,
                                                    buttonColor: AppColors
                                                        .errorColor,
                                                    textColor: AppColors
                                                        .whiteColor,
                                                    onTap: () {
                                                      Navigator.pop(
                                                        context,
                                                      );
                                                      Navigation.pushNamed(
                                                        Routes
                                                            .cancelRequestScreen,
                                                      );
                                                    },
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                    buttonColor: AppColors.whiteColor,
                                    borderColor: AppColors.titleTextColor,
                                  ).paddingOnly(bottom: 10.h),
                                ],
                              )
                                  : homeController.rideStatus.value ==
                                  RideStatus.arrived.code
                                  ? Column(
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                    children: [
                                      CommonText(
                                        string:
                                        AppString.waitingForRider.tr,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      Container(
                                        padding: EdgeInsets.all(8.w),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                          BorderRadius.circular(8.r),
                                          border: Border.all(
                                            color: AppColors.warningColor,
                                          ),
                                          color: AppColors.warningBgColor,
                                        ),
                                        child: Obx(
                                              () => CommonText(
                                            string: timeString(
                                              time: homeController
                                                  .waitingTime
                                                  .value,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Divider(),
                                  24.verticalSpace,
                                  Container(
                                    padding: EdgeInsets.all(12.w),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: AppColors
                                            .textFieldBorderColor,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        12.r,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                            children: [
                                              CommonText(
                                                string:
                                                AppString
                                                    .waitingForRider
                                                    .tr +
                                                    "...",
                                              ),
                                              CommonText(
                                                string:
                                                "${rideDataModel.value?.customer?.customerName ?? ""}",
                                                fontWeight:
                                                FontWeight.w500,
                                                fontSize: 16.sp,
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconWidgets(
                                          onTap: () {
                                            Utils().launchDialer(
                                              rideDataModel
                                                  .value
                                                  ?.passenger
                                                  ?.phone ??
                                                  "",
                                            );
                                          },
                                          icon: IconAsset.call,
                                          bgColor: AppColors
                                              .textFieldBorderColor,
                                        ),
                                        16.horizontalSpace,
                                        IconWidgets(
                                          onTap: () {
                                            Navigation.pushNamed(
                                              Routes.chatScreen,
                                              params: {
                                                "bookingId": _activeBookingId,
                                              },
                                            );
                                          },
                                          icon: IconAsset.message,
                                          bgColor: AppColors
                                              .textFieldBorderColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                  16.verticalSpace,
                                  Container(
                                    padding: EdgeInsets.all(8.w),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(
                                        12.r,
                                      ),
                                      border: Border.all(
                                        color: AppColors
                                            .textFieldBorderColor,
                                      ),
                                    ),
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => _showFreeWaitDetails(context),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: CommonText(
                                              string: _freeWaitSummaryText(),
                                              softWrap: true,
                                              maxLines: 2,
                                            ),
                                          ),
                                          10.horizontalSpace,
                                          Icon(
                                            Icons.arrow_forward_ios,
                                            size: 18,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  24.verticalSpace,
                                  CustomButton(
                                    text: AppString.startTrip.tr,
                                    onTap: () async {
                                      Navigation.pushNamed(
                                        Routes.customerOtpVerify,
                                      );
                                    },
                                  ),
                                ],
                              )
                                  : Column(
                                children: [
                                  Container(
                                    padding: EdgeInsets.all(12.w),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(
                                        8.r,
                                      ),
                                      color: AppColors.successContainer,
                                    ),
                                    child: Row(
                                      children: [
                                        16.horizontalSpace,
                                        CustomImage(
                                          image: ImagesAsset.drivingCar,
                                          ht: 16.w,
                                          wt: 16.w,
                                          color: AppColors.successColor,
                                        ),
                                        8.horizontalSpace,

                                        Expanded(
                                          child: CommonText(
                                            string:
                                            "Driving ${(rideDataModel.value?.pickup?.address ?? "").split(",").first} to ${(rideDataModel.value?.dropoff?.address ?? "").split(",").first}",
                                            softWrap: true,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  8.verticalSpace,
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                          children: [
                                            CommonText(
                                              string: Utils()
                                                  .getString(
                                                rideDataModel
                                                    .value
                                                    ?.dropoff
                                                    ?.address ??
                                                    "",
                                              )
                                                  .first,
                                              fontWeight: FontWeight.w500,
                                              fontSize: 16.sp,
                                            ),
                                            CommonText(
                                              string: Utils()
                                                  .getString(
                                                rideDataModel
                                                    .value
                                                    ?.dropoff
                                                    ?.address ??
                                                    "",
                                              )
                                                  .last,
                                              color: AppColors
                                                  .textCaptionColor,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        children: [
                                          IconWidgets(
                                            onTap: () {
                                              showNavigation.value = true;
                                            },
                                            icon: IconAsset.direct,
                                            ht: 40.w,
                                            bgColor: AppColors
                                                .mainPrimaryColor,
                                          ),
                                          CommonText(
                                            string:
                                            AppString.navigation.tr,
                                            fontWeight: FontWeight.w500,
                                            fontSize: 16.sp,
                                            color: AppColors
                                                .mainPrimaryColor,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  24.verticalSpace,
                                  CustomButton(
                                    text: AppString.endTrip.tr,
                                    onTap: () async {
                                      await homeController
                                          .updateBookingRideStatus(
                                        bookingId: _activeBookingId,
                                        statusNo: RideStatus.completed.code,
                                        totalDistance: totalDistance,
                                        dropLatLng: LatLng(
                                          double.parse(
                                            rideDataModel
                                                .value
                                                ?.dropoff
                                                ?.latitude ??
                                                "0",
                                          ),
                                          double.parse(
                                            rideDataModel
                                                .value
                                                ?.dropoff
                                                ?.longitude ??
                                                "0",
                                          ),
                                        ),
                                        dropAddress:
                                        rideDataModel
                                            .value
                                            ?.dropoff
                                            ?.address ??
                                            "",
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          right: 16,
                          child: Column(
                            children: [
                              IconWidgets(
                                onTap: () {
                                  reportIssue();
                                },
                                icon: IconAsset.danger,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  Positioned(
                    top: 45.h,
                    left: 16.w,
                    right: 16.w,
                    child: Obx(
                          () => showInstractionStep.value.isEmpty
                          ? SizedBox.shrink()
                          : Container(
                        padding: EdgeInsets.all(8.w),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16.r),
                          color: AppColors.greenColor,
                        ),
                        child: html.Html(
                          data: showInstractionStep.value,
                          style: {
                            "*": html.Style(
                              color: AppColors.whiteColor,
                              fontSize: html.FontSize(14.sp),
                              fontWeight: FontWeight.w500,
                            ),
                          },
                        ),

                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<String> reportIssueList = [
    AppString.riderNotShowUp,
    AppString.wrongPickUp,
    AppString.riderIsDelayed,
    AppString.trafficIssue,
    AppString.navigationProblem,
  ];

  reportIssue() {
    RxInt selectedIndex = (-1).obs;
    TextEditingController controller = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          child: Container(
            width: double.infinity,
            height: Get.height * (0.6),
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(12.r)),
              color: AppColors.whiteColor,
            ),
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      height: 8.h,
                      width: 40.w,
                      decoration: BoxDecoration(
                        color: AppColors.textFieldBorderColor,
                        borderRadius: BorderRadius.circular(16.r),
                      ),
                    ),
                    24.verticalSpace,

                    Align(
                      alignment: Alignment.topLeft,
                      child: CommonText(
                        string: AppString.reportIssue.tr,
                        fontWeight: FontWeight.w500,
                        fontSize: 18.sp,
                        color: AppColors.titleTextColor,
                      ),
                    ),
                    3.verticalSpace,

                    const Divider(),
                    12.verticalSpace,
                    Obx(
                          () => Wrap(
                        runSpacing: 16.w,
                        spacing: 16.w,
                        children: [
                          GestureDetector(
                            onTap: () {
                              selectedIndex.value = 0;
                            },
                            child: Container(
                              padding: EdgeInsets.all(12.w),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12.r),
                                color: selectedIndex.value == 0
                                    ? AppColors.primaryContainer
                                    : AppColors.transparent,
                                border: Border.all(
                                  color: selectedIndex.value == 0
                                      ? AppColors.mainPrimaryColor
                                      : AppColors.textFieldBorderColor,
                                ),
                              ),
                              child: CommonText(string: reportIssueList[0].tr),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              selectedIndex.value = 1;
                            },
                            child: Container(
                              padding: EdgeInsets.all(12.w),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12.r),
                                color: selectedIndex.value == 1
                                    ? AppColors.primaryContainer
                                    : AppColors.transparent,
                                border: Border.all(
                                  color: selectedIndex.value == 1
                                      ? AppColors.mainPrimaryColor
                                      : AppColors.textFieldBorderColor,
                                ),
                              ),
                              child: CommonText(string: reportIssueList[1].tr),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              selectedIndex.value = 2;
                            },
                            child: Container(
                              padding: EdgeInsets.all(12.w),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12.r),
                                color: selectedIndex.value == 2
                                    ? AppColors.primaryContainer
                                    : AppColors.transparent,
                                border: Border.all(
                                  color: selectedIndex.value == 2
                                      ? AppColors.mainPrimaryColor
                                      : AppColors.textFieldBorderColor,
                                ),
                              ),
                              child: CommonText(string: reportIssueList[2].tr),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              selectedIndex.value = 3;
                            },
                            child: Container(
                              padding: EdgeInsets.all(12.w),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12.r),
                                color: selectedIndex.value == 3
                                    ? AppColors.primaryContainer
                                    : AppColors.transparent,
                                border: Border.all(
                                  color: selectedIndex.value == 3
                                      ? AppColors.mainPrimaryColor
                                      : AppColors.textFieldBorderColor,
                                ),
                              ),
                              child: CommonText(string: reportIssueList[3].tr),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              selectedIndex.value = 4;
                            },
                            child: Container(
                              padding: EdgeInsets.all(12.w),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12.r),
                                color: selectedIndex.value == 4
                                    ? AppColors.primaryContainer
                                    : AppColors.transparent,
                                border: Border.all(
                                  color: selectedIndex.value == 4
                                      ? AppColors.mainPrimaryColor
                                      : AppColors.textFieldBorderColor,
                                ),
                              ),
                              child: CommonText(string: reportIssueList[4].tr),
                            ),
                          ),
                        ],
                      ),
                    ),
                    16.verticalSpace,

                    CustomTextField(
                      controller: controller,
                      hintText: AppString.writeIssue.tr,
                      fillColor: AppColors.dividerColor,
                      hintTextStyle: TextStyle(
                        color: AppColors.textCaptionColor,
                      ),
                    ),
                    24.verticalSpace,
                    CustomButton(
                      text: AppString.submitIssue.tr,
                      onTap: () async {
                        if (selectedIndex.value == -1 &&
                            controller.text.trim().isEmpty) {
                          AppSnackBar.showErrorSnackBar(
                            message: AppString.enterTheIssue.tr,
                            isError: true,
                          );
                          return;
                        }

                        final map = await homeController.reportSubmit(
                          bookingId: int.parse(
                            rideDataModel.value?.booking?.id ?? "0",
                          ),
                          selected: selectedIndex.value,
                          description: controller.text.trim(),
                        );

                        if (map.isNotEmpty) {
                          AppSnackBar.showErrorSnackBar(
                            message: map['message'],
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
