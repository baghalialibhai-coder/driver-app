import 'dart:async';

import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/commons/widgets/dialog.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geocoding/geocoding.dart' as geo;
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:location/location.dart';
import 'package:permission_handler/permission_handler.dart'
    hide PermissionStatus;
import 'package:permission_handler/permission_handler.dart' as per;
import 'package:rxdart/rxdart.dart';

import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';

class LocationService {
  LocationService._();

  static final LocationService _internal = LocationService._();

  factory LocationService() => _internal;

  Rxn<LatLng> currentUserLatLg = Rxn<LatLng>();
  RxBool isLocationGranted = false.obs;
  final Location _locationController = Location();

  BehaviorSubject<LocationData> _locationStreamController =
      BehaviorSubject<LocationData>();

  Stream<LocationData> get onLocationChanged =>
      _locationStreamController.stream;

  bool isDialogOpen = false;
  bool pendingGoOnlineAfterPermission = false;
  bool _isInitialPermissionFlow = false;
  bool _isInitializing = false;
  Completer<bool>? _initCompleter;
  StreamSubscription<LocationData>? _nativeLocationSubscription;

  String country = "";

  bool get isInitialPermissionFlow => _isInitialPermissionFlow;

  Future<bool> hasForegroundLocationPermission() async {
    final phStatus = await per.Permission.location.status;
    if (phStatus.isGranted || phStatus.isLimited) {
      return true;
    }

    final geoStatus = await Geolocator.checkPermission();
    if (geoStatus == LocationPermission.whileInUse ||
        geoStatus == LocationPermission.always) {
      return true;
    }

    final locStatus = await _locationController.hasPermission();
    return locStatus == PermissionStatus.granted ||
        locStatus == PermissionStatus.grantedLimited;
  }

  Future<bool> hasBackgroundLocationPermission() async {
    final geoStatus = await Geolocator.checkPermission();
    if (geoStatus != LocationPermission.always) {
      return false;
    }

    final locationAlwaysStatus = await per.Permission.locationAlways.status;
    return locationAlwaysStatus.isGranted;
  }

  Future<void> refreshPermissionState({bool contiCheck = false}) async {
    final hasForeground = await hasForegroundLocationPermission();
    final hasBackground = await hasBackgroundLocationPermission();
    isLocationGranted.value = hasForeground;

    if (!hasForeground) return;

    await _ensureLocationServiceEnabled();
    await _getLocationPermission(hasBackground, contiCheck);
  }

  Future<void> syncPermissionFlags() async {
    isLocationGranted.value = await hasForegroundLocationPermission();
  }

  Future<per.PermissionStatus> _requestForegroundLocation({
    bool allowRequest = true,
  }) async {
    var pers = await per.Permission.location.status;

    if (pers.isGranted || pers.isLimited) {
      return pers;
    }

    if (pers.isPermanentlyDenied) {
      return pers;
    }

    if (!allowRequest) {
      return pers;
    }

    final hasDeclined = AppPreference.getBoolean(
      AppPreference.locationPermissionDeclined,
    );
    if (hasDeclined) {
      return pers;
    }

    pers = await per.Permission.location.request();

    if (pers.isDenied || pers.isPermanentlyDenied) {
      await AppPreference.setBoolean(
        AppPreference.locationPermissionDeclined,
        value: true,
      );
    }

    return pers;
  }

  Future<per.PermissionStatus> _requestBackgroundLocation({
    bool allowRequest = true,
  }) async {
    var status = await per.Permission.locationAlways.status;

    if (status.isGranted) {
      return status;
    }

    if (status.isPermanentlyDenied) {
      return status;
    }

    if (!allowRequest) {
      return status;
    }

    final hasDeclined = AppPreference.getBoolean(
      AppPreference.backgroundLocationPermissionDeclined,
    );
    if (hasDeclined) {
      return status;
    }

    status = await per.Permission.locationAlways.request();

    if (status.isDenied || status.isPermanentlyDenied) {
      await AppPreference.setBoolean(
        AppPreference.backgroundLocationPermissionDeclined,
        value: true,
      );
    }

    return status;
  }

  Future<void> _ensureLocationServiceEnabled() async {
    var serviceEnabled = await _locationController.serviceEnabled();
    if (!serviceEnabled) {
      await _locationController.requestService();
    }
  }

  Future<void> getCountryFromLatLng(double lat, double lng) async {
    if (country.isNotEmpty) return;
    try {
      List<geo.Placemark> placemarks = await geo.Geocoding()
          .placemarkFromCoordinates(lat, lng);

      if (placemarks.isNotEmpty) {
        country = placemarks.first.isoCountryCode ?? '';
      }
    } catch (e) {
      LogUtils.printAction("getCountryFromLatLng ERROR: $e");
    }
  }

  Future<bool> initialize({
    bool isopenSetting = false,
    bool contiCheck = false,
    bool requestIfNeeded = false,
  }) async {
    if (_isInitializing) {
      return _initCompleter?.future ?? Future.value(isLocationGranted.value);
    }
    _isInitializing = true;
    _initCompleter = Completer<bool>();
    try {
      if (requestIfNeeded) {
        _isInitialPermissionFlow = true;
        pendingGoOnlineAfterPermission = false;
      }

      final pers = requestIfNeeded
          ? await _requestForegroundLocation(allowRequest: true)
          : await per.Permission.location.status;

      if (pers == per.PermissionStatus.granted ||
          pers == per.PermissionStatus.limited) {
        await AppPreference.setBoolean(
          AppPreference.locationPermissionDeclined,
          value: false,
        );
        isLocationGranted.value = true;

        var hasBackground = await hasBackgroundLocationPermission();

        if (requestIfNeeded && !hasBackground) {
          final locationAlwaysStatus = await per.Permission.locationAlways
              .request();
          hasBackground =
              locationAlwaysStatus.isGranted ||
              await Geolocator.checkPermission() == LocationPermission.always;
        }

        await _ensureLocationServiceEnabled();
        await _getLocationPermission(hasBackground, contiCheck);

        _initCompleter!.complete(true);
        return true;
      }

      isLocationGranted.value = false;
      if (isopenSetting) {
        openDialog(islocation: true);
      }
      _initCompleter!.complete(false);
      return false;
    } catch (e) {
      isLocationGranted.value = false;
      _initCompleter?.complete(false);
      return false;
    } finally {
      if (requestIfNeeded) {
        _isInitialPermissionFlow = false;
      }
      _isInitializing = false;
      _initCompleter = null;
    }
  }

  Future<void> _getLocationPermission(bool check, bool streamDispose) async {
    try {
      var value = await _locationController.getLocation();
      currentUserLatLg.value = LatLng(value.latitude, value.longitude);
      if (country.isEmpty) {
        getCountryFromLatLng(
          currentUserLatLg.value?.latitude ?? 0,
          currentUserLatLg.value?.longitude ?? 0,
        );
      }
      AppPreference.setString(
        AppPreference.location,
        "${value.latitude}@${value.longitude}",
      );

      await _nativeLocationSubscription?.cancel();

      _locationStreamController.close();
      _locationStreamController = BehaviorSubject<LocationData>();

      _nativeLocationSubscription = _locationController.onLocationChanged
          .listen((LocationData currentLocation) {
            currentUserLatLg.value = LatLng(
              currentLocation.latitude,
              currentLocation.longitude,
            );
            _locationStreamController.add(currentLocation);
          });
      if (check) {
        await Location().enableBackgroundMode(enable: true);
      }
    } catch (e) {
      LogUtils.printAction("Location stream setup error: $e");
    }
  }

  Future<void> dispose() async {
    await _nativeLocationSubscription?.cancel();
    await _locationStreamController.close();
  }

  Future<bool> ensureBackgroundPermissionForOnline({
    bool showCustomDialogOnFailure = true,
  }) async {
    if (await hasBackgroundLocationPermission()) {
      return true;
    }

    // The OS may silently redirect to Settings for this request (Android 11+),
    // so mark the intent now — didChangeAppLifecycleState picks this up on
    // resume even if the custom dialog below never gets a chance to run.
    pendingGoOnlineAfterPermission = true;

    final status = await _requestBackgroundLocation();
    if (status.isGranted && await hasBackgroundLocationPermission()) {
      pendingGoOnlineAfterPermission = false;
      await AppPreference.setBoolean(
        AppPreference.backgroundLocationPermissionDeclined,
        value: false,
      );
      await _ensureLocationServiceEnabled();
      await _getLocationPermission(true, false);
      return true;
    }

    if (showCustomDialogOnFailure) {
      openDialog(islocation: true);
    } else {
      pendingGoOnlineAfterPermission = false;
    }
    return false;
  }

  Future<bool> ensureLocationPermission({
    bool requestSystemDialog = false,
    bool showCustomDialogOnFailure = true,
  }) async {
    Future<bool> onForegroundGranted() async {
      isLocationGranted.value = true;

      final hasBackground = await hasBackgroundLocationPermission();
      if (!hasBackground) {
        if (showCustomDialogOnFailure) {
          openDialog(islocation: true);
        }
        return false;
      }

      await _ensureLocationServiceEnabled();
      await _getLocationPermission(hasBackground, false);
      return true;
    }

    if (await hasForegroundLocationPermission()) {
      return onForegroundGranted();
    }

    if (requestSystemDialog) {
      final hasDeclined = AppPreference.getBoolean(
        AppPreference.locationPermissionDeclined,
      );
      if (!hasDeclined) {
        final pers = await _requestForegroundLocation(allowRequest: true);
        if (pers == per.PermissionStatus.granted ||
            pers == per.PermissionStatus.limited) {
          return onForegroundGranted();
        }
      }
    }

    isLocationGranted.value = false;
    if (showCustomDialogOnFailure) {
      openDialog(islocation: true);
    }
    return false;
  }

  Future<bool> checkBackGroundPermission() async {
    var hasForeground = await hasForegroundLocationPermission();

    if (!hasForeground) {
      final hasDeclined = AppPreference.getBoolean(
        AppPreference.locationPermissionDeclined,
      );
      if (!hasDeclined) {
        final pers = await _requestForegroundLocation(allowRequest: true);
        hasForeground =
            pers == per.PermissionStatus.granted ||
            pers == per.PermissionStatus.limited;
      }
    }

    if (!hasForeground) {
      isLocationGranted.value = false;
      openDialog(islocation: true);
      return false;
    }

    await _ensureLocationServiceEnabled();

    if (await hasBackgroundLocationPermission()) {
      isLocationGranted.value = true;
      await _getLocationPermission(true, true);
      return true;
    }

    isLocationGranted.value = false;
    openDialog(islocation: true);
    return false;
  }

  openDialog({bool islocation = false}) {
    if (isDialogOpen) {
      return;
    }
    isDialogOpen = true;
    AppDialog.commonDialog(
      barrierDismiss: false,
      childs: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CustomImage(image: IconAsset.infoCircle, ht: 64.w, wt: 6.w),
          16.verticalSpace,
          CommonText(
            string: AppString.locationPermissionRequired.tr,
            softWrap: true,
          ),
          24.verticalSpace,
          Row(
            children: [
              Expanded(
                child: CustomButton(
                  buttonColor: AppColors.transparent,
                  borderColor: AppColors.blackColor,
                  text: AppString.deny.tr,
                  onTap: () {
                    isDialogOpen = false;
                    pendingGoOnlineAfterPermission = false;
                    Get.back();
                  },
                ),
              ),
              16.horizontalSpace,
              Expanded(
                child: CustomButton(
                  text: AppString.allow.tr,
                  onTap: () {
                    isDialogOpen = false;
                    pendingGoOnlineAfterPermission = true;
                    Get.back();
                    if (islocation) {
                      openAppSettings();
                    } else {
                      Geolocator.openAppSettings();
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> getCurrentLocation({bool requestIfNeeded = true}) async {
    PermissionStatus permissionStatus = await _locationController
        .hasPermission();

    if (permissionStatus == PermissionStatus.denied && requestIfNeeded) {
      final hasDeclined = AppPreference.getBoolean(
        AppPreference.locationPermissionDeclined,
      );
      if (!hasDeclined) {
        permissionStatus = await _locationController.requestPermission();
        if (permissionStatus == PermissionStatus.denied ||
            permissionStatus == PermissionStatus.deniedForever) {
          await AppPreference.setBoolean(
            AppPreference.locationPermissionDeclined,
            value: true,
          );
        }
      }
      if (permissionStatus == PermissionStatus.denied ||
          permissionStatus == PermissionStatus.deniedForever) {
        isLocationGranted.value = false;
        return;
      }
    } else if (permissionStatus != PermissionStatus.granted &&
        permissionStatus != PermissionStatus.grantedLimited) {
      isLocationGranted.value = false;
      return;
    }

    isLocationGranted.value = true;
    await _ensureLocationServiceEnabled();
    try {
      var value = await _locationController.getLocation();
      currentUserLatLg.value = LatLng(value.latitude, value.longitude);
      await getAddressFromLatLng(currentUserLatLg.value);
    } catch (e) {
      LogUtils.printAction("getCurrentLocation ERROR: $e");
    }
  }

  Map locationSelect = {};

  Future<void> getAddressFromLatLng(LatLng? latLng) async {
    if (latLng == null) {
      return;
    }
    try {
      List<geo.Placemark> placemarks = await geo.Geocoding()
          .placemarkFromCoordinates(latLng.latitude, latLng.longitude);
      geo.Placemark place = placemarks[0];

      locationSelect['name'] = (place.subLocality ?? "").isNotEmpty
          ? place.subLocality
          : place.locality;
    } catch (e) {
      LogUtils.printAction("ERROR:::$e");
    }
  }

  Future<String?> getCurrentCityName() async {
    if (currentUserLatLg.value == null) {
      await getCurrentLocation();
    }

    final latLng = currentUserLatLg.value;
    if (latLng == null) return null;

    try {
      final placemarks = await geo.Geocoding().placemarkFromCoordinates(
        latLng.latitude,
        latLng.longitude,
      );
      if (placemarks.isEmpty) return null;

      final place = placemarks.first;
      return place.locality ??
          place.subAdministrativeArea ??
          place.administrativeArea;
    } catch (e) {
      LogUtils.printAction("getCurrentCityName ERROR: $e");
      return null;
    }
  }
}
