import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:math' as math;
import 'package:e_taxi/core/enums/ride_status.dart';
import 'package:e_taxi/core/enums/trip_stage.dart';
import 'package:e_taxi/utils/location_utils.dart';
import 'package:e_taxi/features/home/offer/models/offer_model.dart';
import 'package:e_taxi/features/home/payment/screens/payment_webview_screen.dart';
import 'package:e_taxi/features/home/chat/repositories/chat_service.dart';
import 'package:e_taxi/features/home/common/repositories/home_service.dart';
import 'package:e_taxi/features/profile/repositories/profile_service.dart';
import 'package:e_taxi/features/trip/controller/trip_controller.dart';
import 'package:e_taxi/features/trip/repositories/trip_service.dart';
import 'package:e_taxi/features/wallet/controller/wallet_controller.dart';
import 'package:e_taxi/core/api/api_params.dart';
import 'package:e_taxi/utils/common_api_caller.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:e_taxi/core/network/socket_channel.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/api/exception/app_exception.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/routes/routes.dart';
import 'package:e_taxi/utils/utils.dart' show Utils;
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/features/home/search/models/address_model.dart';
import 'package:e_taxi/features/home/home_map/models/banner_model.dart'
    as banner;
import 'package:e_taxi/features/home/book_vehicle/models/create_booking_model.dart';
import 'package:e_taxi/features/home/common/models/socket_data_model.dart';
import 'package:e_taxi/features/home/common/models/origin_destination_model.dart';
import 'package:e_taxi/features/home/search/models/place_autocomplete_model.dart';
import 'package:e_taxi/features/home/search/models/recent_place_model.dart';
import 'package:e_taxi/features/home/search/models/user_account_list_model.dart';
import 'package:e_taxi/features/home/common/widgets/app_dialog.dart';
import 'package:e_taxi/features/home/book_vehicle/models/ride_type_list_model.dart'
    as rideType;

Rxn<NewRideModel> riderBookingModel = Rxn<NewRideModel>();

/// Whether [value] holds a real amount/value: not empty and not zero.
bool _hasNonEmptyValue(String? value) {
  final trimmed = value?.trim() ?? '';
  return trimmed.isNotEmpty &&
      trimmed != '0' &&
      trimmed != '0.0' &&
      trimmed != '0.00';
}

String _firstNonEmptyAmount(Iterable<String?> values) {
  for (final value in values) {
    if (_hasNonEmptyValue(value)) return value!.trim();
  }
  return '0';
}

/// The JSON map saved under [key] when it was saved for [bookingId].
Map<String, dynamic>? _readBookingScopedMap(String key, String? bookingId) {
  if (bookingId == null || bookingId.isEmpty) return null;
  final raw = AppPreference.getString(key);
  if (raw.isEmpty) return null;
  try {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    if ('${map['bookingId']}' == bookingId) return map;
  } catch (_) {}
  return null;
}

void saveBookingFare(String? bookingId, String? fare) {
  if (bookingId == null || bookingId.isEmpty || !_hasNonEmptyValue(fare)) {
    return;
  }
  AppPreference.setString(
    AppPreference.bookingFare,
    jsonEncode({'bookingId': bookingId, 'fare': fare!.trim()}),
  );
}

String? getSavedBookingFare(String? bookingId) {
  return _readBookingScopedMap(
    AppPreference.bookingFare,
    bookingId,
  )?['fare']?.toString();
}

void clearSavedBookingFare() {
  AppPreference.removeKey(AppPreference.bookingFare);
}

String? _firstNonEmptyString(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

Future<void> saveDriverProfile(String? bookingId, DataDriver? driver) async {
  if (bookingId == null || bookingId.isEmpty || driver == null) {
    return;
  }

  final payload = <String, dynamic>{
    ...?getSavedDriverProfile(bookingId),
    'bookingId': bookingId,
  };

  final totalTrips = _firstNonEmptyString(driver.totalTrips);
  final vehicleYear = _firstNonEmptyString(driver.vehicle?.year);
  final vehicleModel = _firstNonEmptyString(driver.vehicle?.model);
  final vehicleMake = _firstNonEmptyString(driver.vehicle?.make);
  final numberPlate = _firstNonEmptyString(driver.vehicle?.numberPlate);
  final profilePhoto = _firstNonEmptyString(driver.profilePhoto);
  final rating = _firstNonEmptyString(driver.rating);
  final name = _firstNonEmptyString(driver.name);
  final driverId = _firstNonEmptyString(driver.id);

  if (totalTrips != null) payload['total_trips'] = totalTrips;
  if (vehicleYear != null) payload['vehicle_year'] = vehicleYear;
  if (vehicleModel != null) payload['vehicle_model'] = vehicleModel;
  if (vehicleMake != null) payload['vehicle_make'] = vehicleMake;
  if (numberPlate != null) payload['vehicle_number_plate'] = numberPlate;
  if (profilePhoto != null) payload['profile_photo'] = profilePhoto;
  if (rating != null) payload['rating'] = rating;
  if (name != null) payload['name'] = name;
  if (driverId != null) payload['id'] = driverId;

  if (!payload.containsKey('total_trips') &&
      !payload.containsKey('vehicle_year') &&
      !payload.containsKey('rating') &&
      !payload.containsKey('name')) {
    return;
  }

  await AppPreference.setString(
    AppPreference.driverProfile,
    jsonEncode(payload),
  );
}

Map<String, dynamic>? getSavedDriverProfile(String? bookingId) {
  return _readBookingScopedMap(AppPreference.driverProfile, bookingId);
}

void clearSavedDriverProfile() {
  AppPreference.removeKey(AppPreference.driverProfile);
}

DataDriver? mergeSavedDriverProfile(DataDriver? driver, String? bookingId) {
  final saved = getSavedDriverProfile(bookingId);
  if (saved == null) {
    return driver;
  }

  if (driver == null) {
    return DataDriver(
      id: saved['id']?.toString(),
      name: saved['name']?.toString(),
      totalTrips: saved['total_trips']?.toString(),
      rating: saved['rating']?.toString(),
      profilePhoto: saved['profile_photo']?.toString(),
      vehicle: Vehicle(
        year: saved['vehicle_year']?.toString(),
        model: saved['vehicle_model']?.toString(),
        make: saved['vehicle_make']?.toString(),
        numberPlate: saved['vehicle_number_plate']?.toString(),
      ),
    );
  }

  final vehicle = driver.vehicle;
  final mergedVehicle = Vehicle(
    model:
        _firstNonEmptyString(vehicle?.model) ??
        saved['vehicle_model']?.toString(),
    make:
        _firstNonEmptyString(vehicle?.make) ??
        saved['vehicle_make']?.toString(),
    year:
        _firstNonEmptyString(vehicle?.year) ??
        saved['vehicle_year']?.toString(),
    color: vehicle?.color,
    numberPlate:
        _firstNonEmptyString(vehicle?.numberPlate) ??
        saved['vehicle_number_plate']?.toString(),
    licensePlate: vehicle?.licensePlate,
    mapIcon: vehicle?.mapIcon,
  );

  return driver.copyWith(
    id: _firstNonEmptyString(driver.id) ?? saved['id']?.toString(),
    name: _firstNonEmptyString(driver.name) ?? saved['name']?.toString(),
    totalTrips:
        _firstNonEmptyString(driver.totalTrips) ??
        saved['total_trips']?.toString(),
    profilePhoto:
        _firstNonEmptyString(driver.profilePhoto) ??
        saved['profile_photo']?.toString(),
    rating: _firstNonEmptyString(driver.rating) ?? saved['rating']?.toString(),
    vehicle: mergedVehicle,
  );
}

SocketDataModel mergeSavedDriverIntoBooking(SocketDataModel data) {
  final bookingId = data.booking?.id ?? data.bookingId;
  final mergedDriver = mergeSavedDriverProfile(data.driver, bookingId);
  if (mergedDriver == data.driver) {
    return data;
  }
  return data.copyWith(driver: mergedDriver);
}

Future<void> persistDriverProfileFromModel(SocketDataModel? data) async {
  await saveDriverProfile(data?.booking?.id ?? data?.bookingId, data?.driver);
}

String resolveRideAmount([SocketDataModel? data]) {
  data ??= riderBookingModel.value?.data;
  final bookingCreateFare = Get.isRegistered<HomeController>()
      ? Get.find<HomeController>()
            .bookingCreateModel
            .value
            ?.data
            ?.fareBreakdown
            ?.total
      : null;

  return _firstNonEmptyAmount([
    data?.tripDetails?.fare,
    data?.fare?.totalAmount,
    data?.booking?.finalFare,
    data?.booking?.totalAmount,
    data?.invoice?.fareBreakdown?.totalAmount,
    getSavedBookingFare(data?.booking?.id),
    bookingCreateFare,
    data?.booking?.estimatedFare,
  ]);
}

String resolveTotalAmount([SocketDataModel? data]) {
  data ??= riderBookingModel.value?.data;
  final booking = data?.booking;
  final finalFare = booking?.finalFare?.trim() ?? '';
  if (finalFare.isNotEmpty) {
    return finalFare;
  }

  final rideAmount = resolveRideAmount(data);
  final discount = booking?.discountAmount?.trim() ?? '';
  if (!_hasNonEmptyValue(discount)) return rideAmount;

  try {
    final total =
        double.parse(rideAmount.replaceAll(',', '')) -
        double.parse(discount.replaceAll(',', ''));
    return total.toString();
  } catch (_) {
    return rideAmount;
  }
}

void persistBookingFareFromModel(SocketDataModel? data) {
  saveBookingFare(data?.booking?.id, resolveRideAmount(data));
}

bool _bookingBelongsToCurrentUser(Booking booking) {
  final bookingUserId = (booking.userId ?? '').trim();
  if (bookingUserId.isEmpty) return true;

  final currentUserId = AppPreference.getString(AppPreference.userId).trim();
  if (currentUserId.isEmpty) return true;

  return bookingUserId == currentUserId;
}

RideStatus _resolveRideStatus(Booking? booking, SocketDataModel? data) {
  final bookingStatus = booking?.rideStatus ?? RideStatus.unknown;
  if (bookingStatus != RideStatus.unknown) return bookingStatus;
  return data?.rideStatus ?? RideStatus.unknown;
}

bool _hasBookingReviewSubmitted(Booking booking) {
  return _hasNonEmptyValue(booking.userRating) ||
      _hasNonEmptyValue(booking.userReview) ||
      _hasNonEmptyValue(booking.userComment) ||
      _hasNonEmptyValue(booking.driverRating) ||
      _hasNonEmptyValue(booking.driverReview) ||
      _hasNonEmptyValue(booking.driverComment);
}

String _reviewedBookingsPreferenceKey() {
  final userId = AppPreference.getString(AppPreference.userId).trim();
  return '${AppPreference.reviewedBookingIds}_$userId';
}

/// Booking ids saved as a JSON list under [key].
Set<String> _readIdSet(String key) {
  final raw = AppPreference.getString(key);
  if (raw.isEmpty) return {};
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded
          .map((id) => id.toString().trim())
          .where((id) => id.isNotEmpty)
          .toSet();
    }
  } catch (_) {}
  return {};
}

Future<void> _writeIdSet(String key, Set<String> ids) async {
  if (ids.isEmpty) {
    AppPreference.removeKey(key);
    return;
  }
  await AppPreference.setString(key, jsonEncode(ids.toList()));
}

final Set<String> _reviewedBookingIdsMemory = {};

Set<String> _getLocallyReviewedBookingIds() {
  _reviewedBookingIdsMemory.addAll(
    _readIdSet(_reviewedBookingsPreferenceKey()),
  );
  return {..._reviewedBookingIdsMemory};
}

bool isBookingReviewSubmittedLocally(String bookingId) {
  final normalizedId = bookingId.trim();
  if (normalizedId.isEmpty) return false;
  if (_reviewedBookingIdsMemory.contains(normalizedId)) return true;
  return _getLocallyReviewedBookingIds().contains(normalizedId);
}

Future<void> markBookingReviewSubmitted(String bookingId) async {
  final normalizedId = bookingId.trim();
  if (normalizedId.isEmpty) return;

  _reviewedBookingIdsMemory.add(normalizedId);
  await _writeIdSet(
    _reviewedBookingsPreferenceKey(),
    _getLocallyReviewedBookingIds(),
  );
}

String _paidBookingsPreferenceKey() {
  final userId = AppPreference.getString(AppPreference.userId).trim();
  return '${AppPreference.paidBookingIds}_$userId';
}

bool isBookingPaymentSettledLocally(String bookingId) {
  final normalizedId = bookingId.trim();
  if (normalizedId.isEmpty) return false;
  return _readIdSet(_paidBookingsPreferenceKey()).contains(normalizedId);
}

void markBookingPaymentSettledLocally(String bookingId) {
  final normalizedId = bookingId.trim();
  if (normalizedId.isEmpty) return;

  final key = _paidBookingsPreferenceKey();
  _writeIdSet(key, _readIdSet(key)..add(normalizedId));
}

void clearLocalBookingPaymentSettled(String bookingId) {
  final normalizedId = bookingId.trim();
  if (normalizedId.isEmpty) return;

  final key = _paidBookingsPreferenceKey();
  _writeIdSet(key, _readIdSet(key)..remove(normalizedId));
}

void clearCompletedBookingFromMemory(String bookingId) {
  final normalizedId = bookingId.trim();
  if (normalizedId.isEmpty) return;

  final currentId =
      riderBookingModel.value?.data?.booking?.id ??
      riderBookingModel.value?.data?.bookingId ??
      '';
  if (currentId.trim() != normalizedId) return;

  riderBookingModel.value = null;
  AppConstant().bookingId = "";
}

Future<void> markBookingReviewSubmittedAndClear({
  required String bookingId,
  double? rating,
  String? comment,
}) async {
  await markBookingReviewSubmitted(bookingId);
  clearPendingDriverReview();

  final currentBooking = riderBookingModel.value?.data?.booking;
  if (currentBooking != null &&
      (currentBooking.id ?? '').trim() == bookingId.trim()) {
    riderBookingModel.value?.data?.booking = currentBooking.copyWith(
      userRating: rating?.toString() ?? currentBooking.userRating ?? 'skipped',
      userReview: comment ?? currentBooking.userReview,
      userComment: comment ?? currentBooking.userComment,
    );
    riderBookingModel.refresh();
  }

  clearCompletedBookingFromMemory(bookingId);
}

/// Whether the rate-driver screen should open for this booking: a completed,
/// paid ride with a driver, by the current user, not yet reviewed.
bool shouldPromptDriverReview({Booking? booking, SocketDataModel? data}) {
  final resolvedBooking = booking ?? data?.booking;
  if (resolvedBooking == null) return false;

  final status = _resolveRideStatus(resolvedBooking, data);
  if (status != RideStatus.completed) return false;

  final bookingId = (resolvedBooking.id ?? data?.bookingId ?? '').trim();
  if (bookingId.isEmpty) return false;

  if (isBookingReviewSubmittedLocally(bookingId)) return false;
  if (!_bookingBelongsToCurrentUser(resolvedBooking)) return false;

  final driverId = (resolvedBooking.driverId ?? '').trim();
  final hasDriver = driverId.isNotEmpty || data?.driver != null;
  if (!hasDriver) return false;

  if (!isBookingPaymentSettled(
    paymentStatus: resolvedBooking.paymentStatus,
    bookingId: bookingId,
  )) {
    return false;
  }

  if (_hasBookingReviewSubmitted(resolvedBooking)) return false;

  return true;
}

void clearStalePendingDriverReview({SocketDataModel? currentBooking}) {
  final saved = getSavedPendingDriverReview();
  if (saved != null) {
    final savedBookingId = (saved.booking?.id ?? saved.bookingId ?? '').trim();
    if (savedBookingId.isNotEmpty &&
        isBookingReviewSubmittedLocally(savedBookingId)) {
      clearPendingDriverReview();
      return;
    }
  }

  if (saved == null) return;

  if (!shouldPromptDriverReview(data: saved)) {
    clearPendingDriverReview();
    return;
  }

  final savedBookingId = saved.booking?.id ?? saved.bookingId ?? '';
  if (savedBookingId.trim().isEmpty) {
    clearPendingDriverReview();
    return;
  }

  if (currentBooking == null) return;

  final currentId =
      currentBooking.booking?.id ?? currentBooking.bookingId ?? '';
  final normalizedCurrentId = currentId.trim();
  if (normalizedCurrentId.isNotEmpty &&
      isBookingReviewSubmittedLocally(normalizedCurrentId)) {
    clearPendingDriverReview();
    return;
  }

  if (currentId.isNotEmpty &&
      currentId == savedBookingId &&
      !shouldPromptDriverReview(data: currentBooking)) {
    clearPendingDriverReview();
  }
}

Future<void> savePendingDriverReviewFromModel(SocketDataModel? data) async {
  if (data == null || !shouldPromptDriverReview(data: data)) return;

  final merged = mergeSavedDriverIntoBooking(data);
  await AppPreference.setString(
    AppPreference.pendingDriverReview,
    jsonEncode(merged.toJson()),
  );
}

SocketDataModel? getSavedPendingDriverReview() {
  final raw = AppPreference.getString(AppPreference.pendingDriverReview);
  if (raw.isEmpty) return null;

  try {
    return SocketDataModel.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
}

void clearPendingDriverReview() {
  AppPreference.removeKey(AppPreference.pendingDriverReview);
}

String _bookingPaymentMethodKey(String bookingId) =>
    'booking_payment_method_$bookingId';

bool isBookingPaymentSettled({String? paymentStatus, String? bookingId}) {
  final id = (bookingId ?? '').trim();
  if (id.isNotEmpty && isBookingPaymentSettledLocally(id)) {
    return true;
  }

  return Utils.isPaymentStatusSettled(paymentStatus);
}

String? resolveBookingPaymentStatus({Booking? booking, SocketDataModel? data}) {
  final fromBooking = (booking?.paymentStatus ?? '').toString().trim();
  if (fromBooking.isNotEmpty) return fromBooking;

  final fromInvoice = (data?.invoice?.paymentDetails?.paymentStatus ?? '')
      .toString()
      .trim();
  if (fromInvoice.isNotEmpty) return fromInvoice;

  return booking?.paymentStatus ?? data?.invoice?.paymentDetails?.paymentStatus;
}

bool isBookingAwaitingPayment({Booking? booking, SocketDataModel? data}) {
  final resolvedBooking = booking ?? data?.booking;
  if (resolvedBooking == null) return false;

  final status = resolvedBooking.rideStatus;
  if (status != RideStatus.completed) return false;

  final bookingId = (resolvedBooking.id ?? data?.bookingId ?? '').trim();

  return !isBookingPaymentSettled(
    paymentStatus: resolveBookingPaymentStatus(
      booking: resolvedBooking,
      data: data,
    ),
    bookingId: bookingId,
  );
}

Future<String?> fetchLatestPaymentStatusFromTrips(String bookingId) async {
  final normalizedId = bookingId.trim();
  if (normalizedId.isEmpty) return null;

  try {
    final trips = await TripService.getTripList(1);
    final history = trips.data?.tripHistory ?? [];
    for (final trip in history) {
      final id = (trip.tripInfo?.id ?? '').trim();
      if (id == normalizedId) {
        return trip.tripInfo?.paymentStatus?.toString();
      }
    }
  } catch (e) {
    LogUtils.printError("fetchLatestPaymentStatusFromTrips: $e");
  }
  return null;
}

Future<bool> confirmBookingPaymentSettledFromBackend({
  required String bookingId,
  SocketDataModel? currentBooking,
}) async {
  final latestStatus = await fetchLatestPaymentStatusFromTrips(bookingId);
  if (latestStatus == null) return false;

  if (!isBookingPaymentSettled(
    paymentStatus: latestStatus,
    bookingId: bookingId,
  )) {
    return false;
  }

  markBookingPaymentSettledLocally(bookingId);

  if (currentBooking?.booking != null) {
    final corrected = currentBooking!.copyWith(
      booking: currentBooking.booking?.copyWith(paymentStatus: latestStatus),
    );
    riderBookingModel.value = NewRideModel(data: corrected);
    riderBookingModel.refresh();
  } else {
    final existing = riderBookingModel.value?.data?.booking;
    if (existing != null && (existing.id ?? '').trim() == bookingId.trim()) {
      riderBookingModel.value?.data?.booking = existing.copyWith(
        paymentStatus: latestStatus,
      );
      riderBookingModel.refresh();
    }
  }

  return true;
}

const String kDeferredSelectRidePaymentType = 'cash';

class HomeController extends GetxController with LoadingMixin, LoadingApiMixin {
  /// ID of the booking in progress, from the live booking data first, then
  /// the booking just created, then the saved one.
  String get activeBookingId =>
      "${riderBookingModel.value?.data?.booking?.id ?? riderBookingModel.value?.data?.bookingId ?? bookingCreateModel.value?.data?.booking?.id ?? AppConstant().bookingId}";

  /// Opens the chat with the driver of the active booking.
  void openBookingChat() {
    Navigation.pushNamed(
      Routes.chatScreen,
      params: {'bookingId': activeBookingId},
    );
  }

  Timer? debounce;
  Timer? _bannerLocationDebounce;
  LatLng? _lastBannerLatLng;
  final SocketChannelService _socketService = SocketChannelService();
  String? pendingBookingPaymentMethod;
  String? _handledTripCompletionBookingId;
  bool _isPaymentInProgress = false;
  bool _isOpeningPendingPayment = false;

  Future<void> savePendingBookingPaymentMethod(
    String bookingId,
    String method,
  ) async {
    final normalized = method.trim().toLowerCase();
    if (normalized.isEmpty) return;
    pendingBookingPaymentMethod = normalized;
    if (bookingId.isNotEmpty) {
      await AppPreference.setString(
        _bookingPaymentMethodKey(bookingId),
        normalized,
      );
    }
  }

  String getPendingBookingPaymentMethod(String bookingId) {
    final cached = pendingBookingPaymentMethod?.trim() ?? '';
    if (cached.isNotEmpty) return cached;
    if (bookingId.isEmpty) return '';
    return AppPreference.getString(_bookingPaymentMethodKey(bookingId));
  }

  void clearPendingBookingPaymentMethod(String bookingId) {
    pendingBookingPaymentMethod = null;
    if (bookingId.isNotEmpty) {
      AppPreference.removeKey(_bookingPaymentMethodKey(bookingId));
    }
  }

  bool isCurrentBookingPaymentSettled() {
    final booking = riderBookingModel.value?.data?.booking;
    return isBookingPaymentSettled(
      paymentStatus: booking?.paymentStatus ?? '',
      bookingId: booking?.id ?? riderBookingModel.value?.data?.bookingId ?? '',
    );
  }

  void _showTripCompleteDialog() {
    Future.delayed(const Duration(milliseconds: 300), () {
      AppDialog.commonDialog(
        childs: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            CustomImage(image: ImagesAsset.tripComplete, wt: 200.w, ht: 110.h),
            16.verticalSpace,
            CommonText(
              string: AppString.tripCompleteSuccessfully.tr,
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
            ),
            12.verticalSpace,
            CommonText(
              string: AppString.yourTripSummaryRecord.tr,
              softWrap: true,
              color: AppColors.textCaptionColor,
            ),
            16.verticalSpace,
            CustomButton(
              text: AppString.done.tr,
              onTap: () {
                Get.back();
              },
            ),
          ],
        ),
      );
    });
  }

  bool _isOnPaymentSelectScreen() {
    final route = Get.currentRoute;
    return route == Routes.paymentSelectScreen ||
        route.contains('PaymentSelect');
  }

  void _leavePaymentSelectScreen({required bool openRateDriver}) {
    void navigate() {
      if (Get.currentRoute == Routes.rateDriverScreen) return;

      if (_isOnPaymentSelectScreen()) {
        if (openRateDriver) {
          Navigation.popAndPushNamed(Routes.rateDriverScreen);
        } else {
          Navigation.popUntilRoute(Routes.dashboardScreen);
        }
        return;
      }

      if (openRateDriver) {
        Navigation.pushNamed(Routes.rateDriverScreen);
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      navigate();
    });
  }

  void navigateAfterPaymentSuccess({SocketDataModel? data}) {
    SocketDataModel? reviewData = data ?? riderBookingModel.value?.data;

    if (!shouldPromptDriverReview(data: reviewData)) {
      final saved = getSavedPendingDriverReview();
      if (saved != null && shouldPromptDriverReview(data: saved)) {
        reviewData = saved;
      }
    }

    final canRate = shouldPromptDriverReview(data: reviewData);

    if (canRate && reviewData != null) {
      final merged = mergeSavedDriverIntoBooking(reviewData);
      riderBookingModel.value = NewRideModel(data: merged);
      savePendingDriverReviewFromModel(merged);
      _leavePaymentSelectScreen(openRateDriver: true);
      return;
    }

    clearPendingDriverReview();
    _leavePaymentSelectScreen(openRateDriver: false);
  }

  Future<void> openRateDriverScreen({
    bool savePending = true,
    SocketDataModel? data,
  }) async {
    SocketDataModel? reviewData = data ?? riderBookingModel.value?.data;
    final onPaymentScreen = _isOnPaymentSelectScreen();

    if (!shouldPromptDriverReview(data: reviewData)) {
      final saved = getSavedPendingDriverReview();
      if (saved != null && shouldPromptDriverReview(data: saved)) {
        reviewData = saved;
      } else if (onPaymentScreen) {
        clearPendingDriverReview();
        _leavePaymentSelectScreen(openRateDriver: false);
        return;
      } else {
        clearPendingDriverReview();
        return;
      }
    }

    final merged = mergeSavedDriverIntoBooking(reviewData!);
    riderBookingModel.value = NewRideModel(data: merged);

    if (savePending) {
      await savePendingDriverReviewFromModel(merged);
    }

    if (Get.currentRoute == Routes.rateDriverScreen) {
      return;
    }

    if (onPaymentScreen) {
      _leavePaymentSelectScreen(openRateDriver: true);
      return;
    }

    Navigation.pushNamed(Routes.rateDriverScreen);
  }

  Future<void> checkPendingDriverReview() async {
    clearStalePendingDriverReview(
      currentBooking: riderBookingModel.value?.data,
    );

    final currentStatus =
        riderBookingModel.value?.data?.booking?.rideStatus ??
        RideStatus.unknown;
    if (currentStatus != RideStatus.unknown && !currentStatus.isTerminal) {
      return;
    }

    if (isBookingAwaitingPayment(data: riderBookingModel.value?.data)) {
      return;
    }

    SocketDataModel? pendingData;

    if (shouldPromptDriverReview(data: riderBookingModel.value?.data)) {
      pendingData = riderBookingModel.value?.data;
    } else {
      final saved = getSavedPendingDriverReview();
      if (saved != null) {
        if (shouldPromptDriverReview(data: saved)) {
          pendingData = saved;
        } else {
          clearPendingDriverReview();
        }
      }
    }

    if (pendingData == null) return;

    final merged = mergeSavedDriverIntoBooking(pendingData);
    riderBookingModel.value = NewRideModel(data: merged);
    await savePendingDriverReviewFromModel(merged);

    if (Get.currentRoute == Routes.rateDriverScreen) return;

    await Future.delayed(const Duration(milliseconds: 800));
    if (Get.currentRoute == Routes.rateDriverScreen) return;
    if (Get.currentRoute == Routes.paymentSelectScreen) return;

    await openRateDriverScreen(savePending: false, data: merged);
  }

  Future<bool> checkPendingPayment() async {
    if (_isOpeningPendingPayment || _isPaymentInProgress) return false;
    if (Get.currentRoute == Routes.paymentSelectScreen) return false;

    final data = riderBookingModel.value?.data;
    if (!isBookingAwaitingPayment(data: data)) return false;

    final bookingId = data?.booking?.id ?? data?.bookingId ?? '';

    _isOpeningPendingPayment = true;
    try {
      if (bookingId.isNotEmpty) {
        _handledTripCompletionBookingId = bookingId;
      }
      _openPaymentSelect(bookingId, data);
      return true;
    } finally {
      Future.delayed(const Duration(milliseconds: 500), () {
        _isOpeningPendingPayment = false;
      });
    }
  }

  Future<void> _handleTripCompleted({required bool isFirstTime}) async {
    final booking = riderBookingModel.value?.data?.booking;
    final bookingId = booking?.id ?? '';

    if (bookingId.isNotEmpty && _handledTripCompletionBookingId == bookingId) {
      return;
    }
    if (Get.currentRoute == Routes.paymentSelectScreen) {
      if (bookingId.isNotEmpty) {
        _handledTripCompletionBookingId = bookingId;
      }
      return;
    }
    if (bookingId.isNotEmpty) {
      _handledTripCompletionBookingId = bookingId;
    }

    final paymentSettled = isBookingPaymentSettled(
      paymentStatus: booking?.paymentStatus,
      bookingId: bookingId,
    );
    if (paymentSettled) {
      final current = riderBookingModel.value?.data;
      if (current != null) {
        final merged = mergeSavedDriverIntoBooking(current);
        riderBookingModel.value = NewRideModel(data: merged);
        await savePendingDriverReviewFromModel(merged);
      }
    }

    AppConstant().reportString.value = "";
    AppConstant().bookingId = "";
    AppPreference.removeKey(AppPreference.driverLastLocation);
    clearSavedDriverProfile();

    if (paymentSettled) {
      clearSavedBookingFare();
      if (bookingId.isNotEmpty) {
        clearPendingBookingPaymentMethod(bookingId);
      }
      await openRateDriverScreen(
        savePending: true,
        data: riderBookingModel.value?.data,
      );
      _showTripCompleteDialog();
      return;
    }

    _openPaymentSelect(bookingId, riderBookingModel.value?.data);
    _showTripCompleteDialog();
  }

  /// Opens the payment screen for [data] with the method picked for
  /// [bookingId], or the booking's own method.
  void _openPaymentSelect(String bookingId, SocketDataModel? data) {
    final pending = getPendingBookingPaymentMethod(bookingId);
    Navigation.pushNamed(
      Routes.paymentSelectScreen,
      arg: {
        "method": pending.isNotEmpty
            ? pending
            : (data?.booking?.paymentMethod ?? ''),
        "finalAmount": resolveTotalAmount(data),
      },
    );
  }

  void _scheduleBannerForLocation(LatLng latLng) {
    if (latLng.latitude == 0 && latLng.longitude == 0) return;

    if (_lastBannerLatLng != null) {
      final distance = Geolocator.distanceBetween(
        _lastBannerLatLng!.latitude,
        _lastBannerLatLng!.longitude,
        latLng.latitude,
        latLng.longitude,
      );
      if (distance < 500) return;
    }

    _bannerLocationDebounce?.cancel();
    _bannerLocationDebounce = Timer(const Duration(milliseconds: 500), () {
      _lastBannerLatLng = latLng;
      getBanner(lat: latLng.latitude, lng: latLng.longitude);
    });
  }

  @override
  void onInit() {
    super.onInit();

    final currentLocation = LocationService().currentUserLatLg.value;
    if (currentLocation != null) {
      _scheduleBannerForLocation(currentLocation);
    }
    ever(LocationService().currentUserLatLg, (LatLng? latLng) {
      if (latLng != null) {
        _scheduleBannerForLocation(latLng);
      }
    });

    getAddress();
    getUserNameList();
    getRideTypeList();
    _initializeSocket();
    _listenToSocket();
    _listenToConnection();
  }

  final RxBool isConnected = false.obs;

  @override
  void onClose() {
    _socketService.disconnect();
    _socketSubscription?.cancel();
    _bannerLocationDebounce?.cancel();
    super.onClose();
  }

  void _initializeSocket() {
    final url = AppConstant().pusherWebsocketUrl;
    if (url.isEmpty) {
      LogUtils.printError('Pusher URL empty — waiting for settings');
      return;
    }
    _socketService.initSocket(
      url: url,
      subscriptionData: {"channel": "user.all"},
      reconnectInterval: const Duration(seconds: 5),
      maxReconnectAttempts: -1,
    );
  }

  StreamSubscription? _socketSubscription;

  Future<void> _subscribeActiveBookingChat() async {
    final bookingId = AppConstant().bookingId;
    if (bookingId.isEmpty) return;

    try {
      await ChatService.subscribeToBookingChat(bookingId);
    } catch (e) {
      LogUtils.printError('Home chat subscribe error: $e');
    }
  }

  Future<void> _handleIncomingChatFromSocket(dynamic data) async {
    final bookingId = AppConstant().bookingId;
    if (bookingId.isEmpty) return;

    await ChatService.handleIncomingSocketEvent(data, bookingId);
  }

  void _listenToSocket() {
    _socketSubscription?.cancel();
    _socketSubscription = _socketService.onSocketDataListen.listen((
      event,
    ) async {
      try {
        final data = jsonDecode(event);

        if (data is Map && data.containsKey('event')) {
          final eventName = data['event']?.toString() ?? '';

          if (eventName == 'pusher:connection_established' ||
              eventName == 'connection_established') {
            LogUtils.printAction(">>>>${(data['data'])}");
            final payload = SocketChannelService.parseEventPayload(
              data['data'],
            );
            if (payload != null) {
              AppConstant().socketId =
                  payload[ApiParams.socketId]?.toString() ?? '';
            }
            ChatService.clearChatSubscriptionTracking();
            _subscribeActiveBookingChat();
            return;
          }

          if (eventName.startsWith('pusher:')) return;

          unawaited(_handleIncomingChatFromSocket(data));

          if (data['event'] == "new.ride.request") {
            final rideEventData = jsonDecode(data[ApiParams.data]);
            final rideBooking = rideEventData[ApiParams.booking];
            log(
              "SOCKET USER ID :::${rideBooking[ApiParams.user][ApiParams.id]}:::${(rideBooking[ApiParams.user][ApiParams.id]).runtimeType}>:::${AppPreference.getString(AppPreference.userId)}:::::>${(rideBooking[ApiParams.id])}:${(rideBooking[ApiParams.id]).runtimeType}:::${AppConstant().bookingId}",
            );
            log("SOCKET USER ID :::${data[ApiParams.data]}>>");
            if ((rideBooking[ApiParams.user][ApiParams.id]).toString() ==
                    AppPreference.getString(AppPreference.userId) &&
                (rideBooking[ApiParams.id]).toString() ==
                    AppConstant().bookingId) {
              riderBookingModel.value = NewRideModel.fromJson(
                data as Map<String, dynamic>,
              );
              final bookingData = riderBookingModel.value?.data;
              if (bookingData != null) {
                final merged = mergeSavedDriverIntoBooking(bookingData);
                riderBookingModel.value = riderBookingModel.value?.copyWith(
                  data: merged,
                );
                persistBookingFareFromModel(merged);
                await persistDriverProfileFromModel(merged);
              }
              socketData();
            }
          } else if (data['event'] == "issue.reported") {
            final issueEventData = jsonDecode(data[ApiParams.data]);
            if (issueEventData[ApiParams.booking][ApiParams.userId] ==
                    AppPreference.getString(AppPreference.userId) &&
                issueEventData[ApiParams.bookingId] ==
                    AppConstant().bookingId) {
              final issueReport = issueEventData[ApiParams.issueReport];
              AppConstant().reportString.value =
                  issueReport[ApiParams.issueTypeLabel] +
                  "@@${issueReport[ApiParams.customIssue]}";
            }
          }
        }
      } catch (e, st) {
        log(">>>>>>>----------------__$e, $st");
      }
    });
  }

  void _listenToConnection() {
    _socketService.connectionStream.listen((connected) {
      log("CONNECTION :::::::${connected}");
      isConnected.value = connected;
    });
  }

  bool changePolyLine = false;

  bool get _expiredSheetDemoMode => AppConstant().demoMode;

  String get _expiredRideSheetTitle => _expiredSheetDemoMode
      ? AppString.driverNotFoundDemoTitle.tr
      : AppString.noRideAvailable.tr;

  String get _expiredRideSheetMessage => _expiredSheetDemoMode
      ? AppString.noDriverFoundDemoMessage.tr
      : AppString.noRideAvailableRightNow.tr;

  String get _expiredRideSheetSubMessage => _expiredSheetDemoMode
      ? AppString.noDriverFoundDemoSubMessage.tr
      : AppString.pleaseTryAgainAfter.tr;

  void socketData({bool isFirstTime = false}) {
    // Keep Trip / Member Since available after kill/reopen.
    unawaited(persistDriverProfileFromModel(riderBookingModel.value?.data));

    final RideStatus status =
        riderBookingModel.value?.data?.booking?.rideStatus ??
        RideStatus.unknown;
    log("STATUS::::::::${status.name}:${Get.currentRoute}:");
    if (isFirstTime && (status != RideStatus.completed)) {
      final data = riderBookingModel.value?.data;
      Navigation.pushNamed(
        Routes.rideTrackingScreen,
        arg: {
          "origin": _latLngOf(data?.pickup?.latitude, data?.pickup?.longitude),
          "destination": _latLngOf(
            data?.dropoff?.latitude,
            data?.dropoff?.longitude,
          ),
        },
      );
    }
    try {
      if (status == RideStatus.accepted) {
        isDriverCome.value = false;
        tripStage.value = TripStage.arriving;

        changePolyLine = true;

        AppPreference.removeKey(AppPreference.RideTime);
      } else if (status == RideStatus.arrived) {
        changePolyLine = false;
        tripStage.value = TripStage.arriving;
        isDriverCome.value = true;
        getRideTimer(
          int.tryParse(
                riderBookingModel
                        .value
                        ?.data
                        ?.booking
                        ?.rideType
                        ?.waitingTimeLimit ??
                    "",
              ) ??
              0,
        );
      } else if (status == RideStatus.started) {
        tripStage.value = TripStage.onTrip;
        AppPreference.removeKey(AppPreference.RideTime);
      } else if (status == RideStatus.completed) {
        _handleTripCompleted(isFirstTime: isFirstTime);
      } else if (status == RideStatus.cancelled) {
        AppDialog.commonDialog(
          barrierDismissible: false,
          childs: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomImage(image: ImagesAsset.rideCancel),
              16.verticalSpace,
              CommonText(
                string: AppString.weAreSadToCancel.tr,
                fontSize: 16.sp,
                fontWeight: FontWeight.w500,
                textAlign: TextAlign.center,
                softWrap: true,
              ),
              12.verticalSpace,
              CommonText(
                string: AppString.makeYourNextRideHappiest.tr,
                fontSize: 14.sp,
                fontWeight: FontWeight.w400,
                color: AppColors.textCaptionColor,
                softWrap: true,
                textAlign: TextAlign.center,
              ),
              16.verticalSpace,
              CustomButton(
                text: AppString.backToHome.tr,
                onTap: () {
                  Get.back();
                  AppConstant().bookingId = "";
                  AppPreference.removeKey(AppPreference.driverLastLocation);
                  clearSavedBookingFare();
                  clearSavedDriverProfile();
                  Navigation.popUntilRoute(Routes.dashboardScreen);
                },
              ),
            ],
          ),
        );
      } else if (status == RideStatus.expired) {
        AppDialog.commonBottomSheetWidget(
          isDismiss: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: AlignmentDirectional.topStart,
                child: CommonText(
                  string: _expiredRideSheetTitle,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: AppColors.titleTextColor,
                ),
              ),
              SizedBox(height: 8.h),

              Container(height: 1.h, color: AppColors.textFieldBorderColor),
              24.verticalSpace,

              Center(
                child: CustomImage(
                  image: ImagesAsset.noRide,
                  ht: 160.h,
                  wt: 180.w,
                ),
              ),
              20.verticalSpace,

              Center(
                child: CommonText(
                  string: _expiredRideSheetMessage,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w500,
                  color: AppColors.titleTextColor,
                  textAlign: TextAlign.center,
                ),
              ),
              6.verticalSpace,
              CommonText(
                string: _expiredRideSheetSubMessage,
                softWrap: true,
                fontSize: 14.sp,
                color: AppColors.textCaptionColor,
                textAlign: TextAlign.center,
              ).paddingSymmetric(horizontal: 42.w),
              32.verticalSpace,

              CustomButton(
                text: AppString.tryAgain.tr,
                buttonColor: AppColors.mainPrimaryColor,
                height: 48.h,
                width: double.infinity,
                onTap: () {
                  Navigator.pop(context);
                  Navigation.popUntilRoute(Routes.dashboardScreen);
                },
              ),
              12.verticalSpace,
            ],
          ),
        );
      }
    } catch (e, st) {
      log("SOCKET STATUS ERROR ::$e, $st");
    }
  }

  void closeDebounce() {
    if (debounce?.isActive ?? false) debounce?.cancel();
  }

  /// Searches [value] once typing pauses; an empty value only cancels the
  /// pending search.
  void userSearchPlace(String value) {
    closeDebounce();
    if (value.isEmpty) return;
    debounce = Timer(const Duration(milliseconds: 300), () {
      searchPlace(value);
    });
  }

  /// Keyboard search button: picks the top result already shown for [query],
  /// otherwise searches [query] right away.
  void submitPlaceSearch(String query, ValueChanged<Prediction> onPick) {
    closeDebounce();
    if (query.isEmpty) return;
    if (searchedQuery.value == query && searchList.isNotEmpty) {
      onPick(searchList.first);
    } else {
      searchPlace(query);
    }
  }

  /// Whether the search for [query] finished with no results.
  bool hasNoResultsFor(String query) =>
      query.isNotEmpty &&
      searchList.isEmpty &&
      !searchLoading.value &&
      searchedQuery.value == query;

  RxList<Prediction> searchList = <Prediction>[].obs;

  /// Pickups and destinations picked from place search, newest first
  /// (stored locally).
  RxList<RecentPlace> recentPlaces = <RecentPlace>[].obs;

  static const int _maxRecentPlaces = 10;

  void loadRecentPlaces() {
    try {
      final raw = AppPreference.getString(AppPreference.recentPlaces);
      if (raw.isEmpty) {
        recentPlaces.clear();
        return;
      }
      recentPlaces.value = (jsonDecode(raw) as List)
          .map((e) => RecentPlace.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      LogUtils.printError("load recent places :$e");
      recentPlaces.clear();
    }
  }

  /// Moves [place] to the top of the recent list and saves it.
  void addRecentPlace(RecentPlace place) {
    if (place.latitude == 0 && place.longitude == 0) return;
    final list = [
      place,
      ...recentPlaces.where((e) => !e.isSamePlace(place)),
    ].take(_maxRecentPlaces).toList();
    recentPlaces.value = list;
    AppPreference.setString(
      AppPreference.recentPlaces,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  RxBool searchLoading = false.obs;

  /// Query the current [searchList] results belong to.
  RxString searchedQuery = ''.obs;

  OriginDestinationModel selectedLocationModel = OriginDestinationModel();

  /// Groups the searches and the details call of one pick into a single
  /// billed Google session; a new one starts after each details call.
  String? _placesSessionToken;

  static String _newSessionToken() {
    final random = math.Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return "${hex.substring(0, 8)}-${hex.substring(8, 12)}-"
        "${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}";
  }

  Future<void> searchPlace(String value) async {
    final input = value.trim();
    if (input.isEmpty) return;
    try {
      searchLoading(true);
      searchList.value = await HomeService.searchPlaces(
        input,
        // Ranks places near the user first without hiding the rest.
        near: LocationService().currentUserLatLg.value,
        sessionToken: _placesSessionToken ??= _newSessionToken(),
      );
    } catch (e, st) {
      LogUtils.printError("Error;$e , $st");
      searchList.clear();
    } finally {
      searchedQuery.value = value;
      searchLoading(false);
    }
  }

  RxBool getLatLngLoading = false.obs;

  /// Coordinates and address of a place search result; ends the current
  /// search session.
  Future<({LatLng? latLng, String formattedAddress})> _getPlaceDetails(
    String placeId,
  ) async {
    getLatLngLoading(true);
    try {
      return await HomeService.getPlaceDetails(
        placeId,
        sessionToken: _placesSessionToken,
      );
    } finally {
      _placesSessionToken = null;
      getLatLngLoading(false);
    }
  }

  /// Sets the pickup ([isOrigin]) or destination to a place search result,
  /// fetching its coordinates, and adds it to recent places. Returns whether
  /// it was set.
  Future<bool> selectSearchedPlace({
    required bool isOrigin,
    required Prediction place,
  }) async {
    if (getLatLngLoading.value) return false;
    try {
      final details = await _getPlaceDetails(place.placeId ?? "");
      final latLng = details.latLng;
      if (latLng == null) return false;

      final name = place.title;
      final description = place.description ?? "";
      final address = description.isNotEmpty
          ? description
          : details.formattedAddress;
      setSelectedLocation(
        isOrigin: isOrigin,
        name: name,
        address: address,
        latLng: latLng,
      );
      addRecentPlace(
        RecentPlace(
          name: name,
          address: address,
          latitude: latLng.latitude,
          longitude: latLng.longitude,
        ),
      );
      return true;
    } catch (e) {
      LogUtils.printError("select searched place :$e");
      return false;
    }
  }

  bool get hasOrigin => selectedLocationModel.oLatLng != null;

  bool get hasDestination => selectedLocationModel.dLatLng != null;

  int get defaultUserNameId =>
      userNameList.isEmpty ? 0 : userNameList.first.id ?? 0;

  /// Starts a fresh trip search: clears the previous trip and uses the
  /// device's current location as pickup when it's available.
  void startTripSearch() {
    selectedLocationModel = OriginDestinationModel();
    setOriginFromCurrentLocation();
  }

  /// Sets pickup to the device's current location. Returns false when the
  /// location (or its address) isn't available yet.
  bool setOriginFromCurrentLocation() {
    final latLng = LocationService().currentUserLatLg.value;
    final address = LocationService().currentAddress.value;
    if (latLng == null ||
        (latLng.latitude == 0 && latLng.longitude == 0) ||
        address.isEmpty) {
      return false;
    }
    setSelectedLocation(
      isOrigin: true,
      name: LocationService().currentAddressUse.value.split("**").first,
      address: address,
      latLng: latLng,
    );
    return true;
  }

  void openBookVehicle(int userNameId) {
    LogUtils.printAction(
      "origin:${selectedLocationModel.oAddress}, ${selectedLocationModel.dAddress}, ${selectedLocationModel.oLatLng}, ${selectedLocationModel.dLatLng}",
    );
    Navigation.pushNamed(
      Routes.bookVehicleScreen,
      arg: OriginDestinationModel(
        oAddress: selectedLocationModel.oAddress,
        oLatLng: selectedLocationModel.oLatLng,
        dAddress: selectedLocationModel.dAddress,
        dLatLng: selectedLocationModel.dLatLng,
        userNameId: userNameId,
        dName: selectedLocationModel.dName,
        oName: selectedLocationModel.oName,
      ),
    );
  }

  void setSelectedLocation({
    bool isOrigin = true,
    required String name,
    required String address,
    required LatLng latLng,
  }) {
    if (isOrigin) {
      selectedLocationModel = selectedLocationModel.copyWith(
        oName: name,
        oAddress: address,
        oLatLng: latLng,
      );
    } else {
      selectedLocationModel = selectedLocationModel.copyWith(
        dName: name,
        dAddress: address,
        dLatLng: latLng,
      );
    }
  }

  RxList<AddressModel> userAddressList = <AddressModel>[].obs;

  /// Saves a place picked from search under [name].
  Future<bool> addAddress(String placeId, String name) {
    return _saveAddress(() async {
      final details = await _getPlaceDetails(placeId);
      final latLng = details.latLng;
      if (latLng == null) throw "Try Again";
      return HomeService.addAddress(
        name: name,
        address: details.formattedAddress,
        latLng: latLng,
      );
    });
  }

  Future<bool> addAddressFromPickUpScreen({
    required String name,
    required String address,
    required LatLng latLng,
  }) {
    return _saveAddress(
      () =>
          HomeService.addAddress(name: name, address: address, latLng: latLng),
    );
  }

  /// Runs [request] and adds the saved address to [userAddressList].
  /// Returns whether it was saved.
  Future<bool> _saveAddress(Future<dynamic> Function() request) async {
    bool saved = false;
    await processApi(
      request,
      result: (data) {
        saved = true;
        try {
          userAddressList.add(AddressModel.fromJson(data['data']));
        } catch (e, st) {
          LogUtils.printAction("ERROR:::$e\n$st");
        }
      },
      loading: handleLoading,
    );
    getLatLngLoading(false);
    return saved;
  }

  Future<void> getAddress() async {
    processApi(
      () => HomeService.getAddress(),
      result: (data) {
        userAddressList.value = data.data ?? [];
      },
    );
  }

  RxBool bookRideLoading = false.obs;
  Rxn<BookingCreateModel> bookingCreateModel = Rxn<BookingCreateModel>();

  String? _rideTypeDriverChannel;
  final Rxn<String> selectedRideTypeMapIcon = Rxn<String>();
  String? _cachedRideTypeBookingId;
  String? _cachedRideTypeId;
  Map<String, dynamic>? _cachedSelectRideTypeResponse;

  String? get rideTypeDriverChannel => _rideTypeDriverChannel;

  void _clearSelectedRideTypeCache() {
    _cachedRideTypeBookingId = null;
    _cachedRideTypeId = null;
    _cachedSelectRideTypeResponse = null;
  }

  void _cacheSelectRideTypeResponse({
    required String bookingId,
    required String rideTypeId,
    required dynamic response,
  }) {
    if (response is! Map) return;
    _cachedRideTypeBookingId = bookingId;
    _cachedRideTypeId = rideTypeId;
    _cachedSelectRideTypeResponse = response is Map<String, dynamic>
        ? response
        : Map<String, dynamic>.from(response);
  }

  bool _hasCachedSelectRideType({
    required String bookingId,
    required String rideTypeId,
  }) {
    return _cachedSelectRideTypeResponse != null &&
        _cachedRideTypeBookingId == bookingId &&
        _cachedRideTypeId == rideTypeId;
  }

  void _handleBookVehicleSuccess({
    required Map<String, dynamic> data,
    required String bookingId,
    required LatLng latLng,
  }) {
    AppConstant().bookingId = bookingId;
    bookingCreateModel.value?.data?.booking?.rideTypeId =
        data['data']['booking']['ride_type_id'];

    bookingCreateModel.value?.data?.fareBreakdown = FareBreakdown.fromJson(
      data['data']['fare_breakdown'],
    );

    saveBookingFare(
      bookingId,
      bookingCreateModel.value?.data?.fareBreakdown?.total,
    );

    bookingCreateModel.refresh();
    Navigation.pushNamed(
      Routes.pickupPointScreen,
      arg: {"pickUpLatLng": latLng},
    );
  }

  void unsubscribeRideTypeDriverChannel() {
    if (_rideTypeDriverChannel == null || _rideTypeDriverChannel!.isEmpty) {
      return;
    }
    _socketService.unsubscribeChannel(_rideTypeDriverChannel!);
    _rideTypeDriverChannel = null;
  }

  void subscribeNearbyDriverChannelForRideType(
    String rideTypeId, {
    String? channel,
  }) {
    final newChannel = (channel != null && channel.isNotEmpty)
        ? channel
        : 'drivers.ride_type.$rideTypeId';

    if (_rideTypeDriverChannel == newChannel) return;

    unsubscribeRideTypeDriverChannel();
    _socketService.subscribeChannel(newChannel);
    _rideTypeDriverChannel = newChannel;
  }

  void _subscribeRideTypeDriverFromResponse(Map<String, dynamic> data) {
    final pusher = data['pusher'];
    String? channel;
    if (pusher is Map) {
      channel = pusher['channel']?.toString();
    }

    var rideTypeId = '';
    final booking = data['booking'];
    if (booking is Map) {
      rideTypeId = booking['ride_type_id']?.toString() ?? '';
    }
    if (rideTypeId.isEmpty && channel != null && channel.contains('.')) {
      rideTypeId = channel.split('.').last;
    }

    if (channel != null && channel.isNotEmpty) {
      subscribeNearbyDriverChannelForRideType(rideTypeId, channel: channel);
    } else if (rideTypeId.isNotEmpty) {
      subscribeNearbyDriverChannelForRideType(rideTypeId);
    }
  }

  Future<Map<String, dynamic>?> fetchNearbyDriversForRideType({
    required String bookingId,
    required String vehicleId,
  }) async {
    try {
      final response = await HomeService.vehicleBook(
        bookingId: bookingId,
        vehicleId: vehicleId,
        paymentType: kDeferredSelectRidePaymentType,
        showException: false,
      );

      _cacheSelectRideTypeResponse(
        bookingId: bookingId,
        rideTypeId: vehicleId,
        response: response,
      );

      final data = response['data'];
      if (data is Map) {
        final dataMap = Map<String, dynamic>.from(data);
        final mapIcon = dataMap['map_icon']?.toString();
        if (mapIcon != null && mapIcon.isNotEmpty) {
          selectedRideTypeMapIcon.value = mapIcon;
        }
        _subscribeRideTypeDriverFromResponse(dataMap);
      }

      if (response is Map<String, dynamic>) return response;
      if (response is Map) return Map<String, dynamic>.from(response);
      return null;
    } catch (e, st) {
      LogUtils.printError('[NEARBY_DRIVER] fetch failed: $e, $st');
      return null;
    }
  }

  Future<String> startBooking({
    required String origin,
    required String destination,
    required LatLng originLatLng,
    required LatLng destinationLatLng,
    required int userNameId,
  }) async {
    String res = "";
    bookingCreateModel.value = null;
    _clearSelectedRideTypeCache();
    isDriverCome.value = false;
    bookRideLoading(true);
    LogUtils.printAction(
      '[ERROR_TRACE] HomeController.startBooking → origin: $origin, destination: $destination',
    );
    await processApi(
      () => HomeService.bookingCreate(
        originAddress: origin,
        destinationAddress: destination,
        originLatLng: originLatLng,
        destinationLatLng: destinationLatLng,
        bookingContactId: userNameId,
      ),
      result: (data) {
        bookingCreateModel.value = data;
        AppConstant().bookingId =
            bookingCreateModel.value?.data?.booking?.id ?? "";
        riderBookingModel.value = null;
        clearSavedDriverProfile();
        isDriverCome.value = false;
        tripStage.value = TripStage.searching;
      },
      error: (error, stack) {
        handleLoading(false);
        LogUtils.printAction(
          '[ERROR_TRACE] HomeController.startBooking FAILED → $error',
        );
        LogUtils.printAction("ERROR:::$error ,$stack");
        res = error.toString();
      },
    );

    bookRideLoading(false);
    return res;
  }

  Future<bool> bookVehicle({
    required String bookingId,
    required String vehicleId,
    required LatLng latLng,
    required String paymentType,
  }) async {
    bool res = false;
    await savePendingBookingPaymentMethod(bookingId, paymentType);

    if (_hasCachedSelectRideType(bookingId: bookingId, rideTypeId: vehicleId)) {
      handleLoading(true);
      try {
        log("SUCCESS _vehicle Book (cached) -- $_cachedSelectRideTypeResponse");
        _handleBookVehicleSuccess(
          data: _cachedSelectRideTypeResponse!,
          bookingId: bookingId,
          latLng: latLng,
        );
        res = true;
      } finally {
        handleLoading(false);
      }
      return res;
    }

    await processApi(
      () => HomeService.vehicleBook(
        bookingId: bookingId,
        vehicleId: vehicleId,
        paymentType: kDeferredSelectRidePaymentType,
      ),
      result: (data) {
        res = true;
        log("SUCCESS _vehicle Book -- $data");
        LogUtils.printSuccess("DATA::::$data");

        _cacheSelectRideTypeResponse(
          bookingId: bookingId,
          rideTypeId: vehicleId,
          response: data,
        );
        _handleBookVehicleSuccess(
          data: data is Map<String, dynamic>
              ? data
              : Map<String, dynamic>.from(data as Map),
          bookingId: bookingId,
          latLng: latLng,
        );
      },
      loading: handleLoading,
      error: (error, stack) {
        handleLoading(false);
        LogUtils.printError("bookVehicle: $error, $stack");
        // API errors were already shown by the network layer; anything else
        // (e.g. an unexpected response shape) would otherwise fail silently.
        if (error is! AppException) {
          AppSnackBar.showErrorSnackBar(
            message: AppString.somethingWentWrong.tr,
            isError: true,
          );
        }
      },
    );
    return res;
  }

  Future<void> updatePickUpLocation({
    required String bookingId,
    required String address,
    required LatLng latLng,
  }) async {
    AppConstant().bookingId = bookingId;
    _openRideTracking(latLng);
    processApi(
      () async {
        final response = await HomeService.updatePickUpLocation(
          bookingId: bookingId,
          address: address,
          latLng: latLng,
        );

        BookingModel booking = BookingModel.fromJson(
          response['data']['booking'],
        );
        bookingCreateModel.value?.data?.booking = booking;
        bookingCreateModel.value?.data?.fareBreakdown = FareBreakdown.fromJson(
          response['data']['fare_breakdown'],
        );
        bookingCreateModel.refresh();
        return await HomeService.confirmRide(bookingId);
      },
      result: (data) {
        saveBookingFare(
          bookingId,
          bookingCreateModel.value?.data?.fareBreakdown?.total,
        );
      },
      error: (error, stack) {
        LogUtils.printAction("ERROR:::$error \n $stack");
        _leaveRideTracking();
      },
    );
  }

  /// Opens ride tracking straight away so its "Finding your driver" view
  /// covers the wait, instead of a loading dialog over the pickup screen.
  Future<void> confirmRide({
    required String bookingId,
    required LatLng latLng,
  }) async {
    AppConstant().bookingId = bookingId;
    _openRideTracking(latLng);
    processApi(
      () => HomeService.confirmRide(bookingId),
      result: (data) {
        LogUtils.printSuccess("DATA::::$data");
        if (RideStatus.fromString(data['data']['status']) ==
            RideStatus.expired) {
          _leaveRideTracking();
        }
      },
      error: (error, stack) {
        LogUtils.printAction("ERROR:::$error \n $stack");
        _leaveRideTracking();
      },
    );
  }

  void _openRideTracking(LatLng origin) {
    final booking = bookingCreateModel.value?.data?.booking;
    Navigation.pushNamed(
      Routes.rideTrackingScreen,
      arg: {
        "origin": origin,
        "destination": _latLngOf(
          booking?.dropoffLatitude,
          booking?.dropoffLongitude,
        ),
      },
    );
  }

  /// [lat]/[lng] strings as a [LatLng]; 0 for a missing or malformed value.
  static LatLng _latLngOf(String? lat, String? lng) =>
      LatLng(double.tryParse(lat ?? "") ?? 0, double.tryParse(lng ?? "") ?? 0);

  /// Back to the pickup screen when confirming failed, unless the user
  /// already left ride tracking.
  void _leaveRideTracking() {
    if (Get.currentRoute == Routes.rideTrackingScreen) Navigation.pop();
  }

  Future<void> cancelRide({
    required String bookingId,
    required String reason,
  }) async {
    processApi(
      () => HomeService.cancelRide(bookingId, reason),
      result: (data) {
        Navigation.popUntilRoute(Routes.dashboardScreen);
      },
      loading: handleLoading,
    );
  }

  final Rx<TripStage> tripStage = TripStage.searching.obs;

  RxBool isDriverCome = false.obs;

  RxInt freeWaintingTime = 0.obs;
  Timer? timer;

  void getRideTimer(int time) {
    String lastTime = AppPreference.getString(AppPreference.RideTime);
    int diffSeconds = 0;

    if (lastTime.isNotEmpty) {
      Map getData = jsonDecode(lastTime);
      if (getData['bookingId'] ==
          "${riderBookingModel.value?.data?.booking?.id}") {
        DateTime lastshowTime = DateTime.fromMillisecondsSinceEpoch(
          getData['time'],
        );
        DateTime now = DateTime.now();
        diffSeconds = now.difference(lastshowTime).inSeconds;
        log(
          "TIME::::::${getData['time']}>>>${lastshowTime}::::$now:::::::$diffSeconds:::::${time * 60}:::::::${(time * 60) - diffSeconds}",
        );
      }
    }

    if (diffSeconds > time * 60) {
      freeWaintingTime.value = 0;
    } else {
      freeWaintingTime.value = (time * 60) - diffSeconds;
      if (lastTime.isEmpty) {
        AppPreference.setString(
          AppPreference.RideTime,
          jsonEncode({
            'bookingId': "${riderBookingModel.value?.data?.booking?.id}",
            'time': DateTime.now().millisecondsSinceEpoch,
          }),
        );
      }
    }

    if (timer?.isActive ?? false) timer?.cancel();
    timer = Timer.periodic(Duration(seconds: 1), (timer) {
      if (freeWaintingTime.value > 0) {
        freeWaintingTime.value--;
      } else {
        timer.cancel();
        this.timer?.cancel();
        AppPreference.removeKey(AppPreference.RideTime);
      }
    });
  }

  int pageNo = 1;
  bool isMoreOfferList = true;
  RxList<Offer> offerList = <Offer>[].obs;
  RxBool offerLoading = false.obs;
  RxBool offerPaginationLoading = false.obs;

  Future<void> getOfferList({
    bool isFirst = true,
    required String rideType,
  }) async {
    if (isFirst) {
      pageNo = 1;
      isMoreOfferList = true;
      if (offerList.isEmpty) {
        offerLoading(true);
      }
    }

    await processApi(
      () => HomeService.getOfferList(
        pageNo: pageNo,
        bookingID: bookingCreateModel.value?.data?.booking?.id ?? "",
        rideType: rideType,
      ),
      result: (data) {
        LogUtils.printAction("DATA:::${data.toJson()}");
        if (isFirst) {
          offerList.value = data.data?.offers ?? [];
        } else {
          offerList.addAll(data.data?.offers ?? []);
        }

        if ((data.data?.offers ?? []).length != 10) {
          isMoreOfferList = false;
        }
        pageNo++;
      },
      error: (error, stack) {
        log("OFFER ERROR :$error, $stack");
      },
    );

    offerPaginationLoading(false);
    offerLoading(false);
  }

  Future<Map> applyCouponCode({
    required String code,
    required String bookingId,
    required String rideTypeId,
  }) async {
    Map res = {};
    await processApi(
      () => HomeService.applyCode(
        code: code,
        bookingId: int.parse(bookingId),
        rideTypeId: rideTypeId,
      ),
      result: (data) {
        if (data != null) {
          res = Map<String, dynamic>.from(data);
          LogUtils.printAction("data:::$data");
        }
      },
      error: (error, stack) {
        LogUtils.printError("applyCouponCode: $error, $stack");
      },
      loading: handleLoading,
    );

    return res;
  }

  int _bannerRequestId = 0;

  RxBool bannerLoading = false.obs;
  Rxn<banner.BannerModel> bannerModel = Rxn<banner.BannerModel>();

  Future<void> getBanner({double? lat, double? lng}) async {
    final latLong = AppPreference.getString(AppPreference.location);

    final resolvedLat =
        lat ??
        LocationService().currentUserLatLg.value?.latitude ??
        (latLong.isNotEmpty
            ? double.tryParse(latLong.split("@").first) ?? 0
            : 0);
    final resolvedLng =
        lng ??
        LocationService().currentUserLatLg.value?.longitude ??
        (latLong.isNotEmpty
            ? double.tryParse(latLong.split("@").last) ?? 0
            : 0);

    if (resolvedLat == 0 && resolvedLng == 0) {
      LogUtils.printAction("getBanner skipped: location not available");
      return;
    }

    LogUtils.printAction("getBanner: lat=$resolvedLat, lng=$resolvedLng");

    final requestId = ++_bannerRequestId;
    bannerLoading(true);
    await processApi(
      () => HomeService.getBannerList(
        latitude: resolvedLat,
        longitude: resolvedLng,
      ),
      result: (data) {
        if (requestId != _bannerRequestId) return;

        bannerModel.value = data;
      },
    );
    if (requestId == _bannerRequestId) {
      bannerLoading(false);
    }
  }

  Future<Map> removePromoCode(int bookingId) async {
    Map res = {};
    await processApi(
      () => HomeService.removePromoCode(bookingId),
      result: (data) {
        res = data;
      },
      loading: handleLoading,
    );
    return res;
  }

  Future<Map> ratingDriver({
    required int bookingId,
    required double rating,
    required String comment,
  }) async {
    Map res = {};
    await processApi(
      () => HomeService.driverRating(
        bookingId: bookingId,
        rating: rating,
        comment: comment,
      ),
      result: (data) {
        res = data;
        markBookingReviewSubmittedAndClear(
          bookingId: bookingId.toString(),
          rating: rating,
          comment: comment,
        );
      },
      loading: handleLoading,
    );
    return res;
  }

  String transactionId = "";

  void _markLocalPaymentSettled({
    required String bookingId,
    required String method,
  }) {
    clearPendingBookingPaymentMethod(bookingId);
    markBookingPaymentSettledLocally(bookingId);
    _handledTripCompletionBookingId = bookingId;
    riderBookingModel.value?.data?.booking = riderBookingModel
        .value
        ?.data
        ?.booking
        ?.copyWith(
          paymentStatus: 'paid',
          paymentMethod: method.isEmpty
              ? riderBookingModel.value?.data?.booking?.paymentMethod
              : method,
        );
    riderBookingModel.refresh();
  }

  double _parsePayableAmount(String? raw) {
    return double.tryParse((raw ?? '').replaceAll(',', '').trim()) ?? 0;
  }

  Future<void> _refreshBookingForPayment() async {
    try {
      final profile = await ProfileService.getUserProfile();
      final current = profile.currentBooking;
      if (current == null) return;
      if (!isBookingAwaitingPayment(data: current)) return;

      final merged = mergeSavedDriverIntoBooking(current);
      riderBookingModel.value = NewRideModel.fromJson({
        "data": jsonEncode(merged.toJson()),
      });
      persistBookingFareFromModel(riderBookingModel.value?.data);
      riderBookingModel.refresh();
    } catch (e) {
      LogUtils.printError("refreshBookingForPayment: $e");
    }
  }

  Future paymentInt({
    required String bookingId,
    required double amount,
    required String method,
    required bool isSplit,
    required String tip,
  }) async {
    if (_isPaymentInProgress) return;

    if (isCurrentBookingPaymentSettled()) {
      navigateAfterPaymentSuccess();
      return;
    }

    _isPaymentInProgress = true;
    transactionId = "";
    Map? paymentResult;
    try {
      await _refreshBookingForPayment();

      final data = riderBookingModel.value?.data;
      final resolvedBookingId =
          (data?.booking?.id ?? data?.bookingId ?? bookingId).trim();
      var resolvedAmount = _parsePayableAmount(resolveTotalAmount(data));
      if (resolvedAmount <= 0 && amount > 0) {
        resolvedAmount = amount;
      }
      final tipAmount = tip.trim().isEmpty ? '0' : tip.trim();

      if (resolvedBookingId.isEmpty || resolvedAmount <= 0) {
        LogUtils.printError(
          "paymentInt skipped — bookingId='$resolvedBookingId' amount=$resolvedAmount",
        );
        return;
      }

      await processApi(
        () => HomeService.paymentInt(
          bookingId: resolvedBookingId,
          amount: resolvedAmount,
          method: method,
          isSplit: isSplit,
          tip: tipAmount,
        ),
        result: (data) {
          paymentResult = data;
          transactionId = data['data']['transaction_id']?.toString() ?? '';
          LogUtils.printAction("ID:::::::$transactionId");

          if (method == "cash" || method == "wallet") {
            _markLocalPaymentSettled(
              bookingId: resolvedBookingId,
              method: method,
            );
          }
        },
        loading: handleLoading,
      );

      if (paymentResult == null) return;

      if (method == "cash" || method == "wallet") {
        clearSavedBookingFare();
        navigateAfterPaymentSuccess();
        Get.find<WalletController>().getWalletData();
        Get.find<TripController>().getTripHistory();
      } else {
        final paymentLink =
            paymentResult?['data']?['payment_link']?.toString() ?? '';
        if (paymentLink.isEmpty) return;

        final bool? webResult = await Get.to(
          () => PaymentWebViewScreen(webUrl: paymentLink),
        );
        if (webResult == true) {
          await paymentVerify(transactionId);
        }
      }
    } finally {
      _isPaymentInProgress = false;
    }
  }

  Future paymentVerify(String transactionId) async {
    Map? verifyResult;
    await processApi(
      () => HomeService.verifyPayment(transactionID: transactionId),
      result: (data) {
        verifyResult = data;
        LogUtils.printAction(">>>>>>$data");

        if (data['data']['status'] == "completed") {
          final bookingId = riderBookingModel.value?.data?.booking?.id ?? '';
          _markLocalPaymentSettled(bookingId: bookingId, method: '');
          clearSavedBookingFare();
        }
      },
      loading: handleLoading,
    );

    if (verifyResult == null) return;

    final status =
        verifyResult?['data']?['status']?.toString().toLowerCase() ?? '';
    final message = verifyResult?['message']?.toString() ?? '';

    if (status == "completed") {
      if (message.trim().isNotEmpty) {
        AppSnackBar.showErrorSnackBar(message: message);
      }
      navigateAfterPaymentSuccess();
      Get.find<TripController>().getTripHistory();
    } else if (message.trim().isNotEmpty) {
      AppSnackBar.showErrorSnackBar(message: message);
    }
  }

  Future<Map> updatePaymentMode({
    required String paymentMode,
    required String bookingId,
  }) async {
    Map res = {};

    await processApi(
      () => HomeService.updatePaymentMode(
        bookingId: bookingId,
        paymentMode: paymentMode,
      ),
      result: (data) {
        res = data;
        LogUtils.printAction("reult:::$data");
      },
      loading: handleLoading,
      error: (error, stack) {
        LogUtils.printAction("PAYMENT UPDATEW :ER :$error");
      },
    );
    return res;
  }

  RxList<ContactModel> userNameList = <ContactModel>[].obs;

  Future<void> getUserNameList() async {
    processApi(
      () => HomeService.getUserNameList(),
      result: (data) {
        userNameList.value = data.data?.contacts ?? [];
      },
    );
  }

  Future<void> addUserName({
    required String name,
    required String phone,
    required String imagePath,
  }) async {
    processApi(
      () => HomeService.addUserName(
        name: name,
        phone: phone,
        imagePath: imagePath,
      ),
      result: (data) {
        handleLoading(false);
        Get.back();
        userNameList.add(
          ContactModel(
            id: data['data']['contact']['id'],
            mobileNumber: data['data']['contact']['mobile_number'],
            name: data['data']['contact']['name'],
            profilePic: data['data']['contact']['profile_pic'],
          ),
        );
        userNameList.refresh();
        AppSnackBar.showErrorSnackBar(message: data['message']);
      },
      loading: handleLoading,
    );
  }

  RxList<rideType.RideType> rideTypeList = <rideType.RideType>[].obs;

  Future<void> getRideTypeList() async {
    String dbData = AppPreference.getString(AppPreference.rideType);
    if (dbData.isNotEmpty) {
      rideTypeList.value =
          rideType.RideTypeListModel.fromJson(
            jsonDecode(dbData),
          ).data?.rideTypes ??
          [];
    }

    processApi(
      () => HomeService.getRideTypeList(),
      result: (data) {
        rideTypeList.value = data.data?.rideTypes ?? [];

        AppPreference.setString(
          AppPreference.rideType,
          jsonEncode(data.toJson()),
        );
      },
    );
  }
}
