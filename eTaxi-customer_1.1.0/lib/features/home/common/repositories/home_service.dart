import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/api/exception/app_exception.dart';
import 'package:e_taxi/features/home/search/models/address_model.dart';
import 'package:e_taxi/features/home/search/models/place_autocomplete_model.dart';
import 'package:e_taxi/core/api/api_constants.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/features/home/home_map/models/banner_model.dart';
import 'package:e_taxi/features/home/book_vehicle/models/create_booking_model.dart';
import 'package:e_taxi/features/home/offer/models/offer_model.dart';
import 'package:e_taxi/features/home/book_vehicle/models/ride_type_list_model.dart';
import 'package:e_taxi/features/home/search/models/user_account_list_model.dart';

class HomeService {
  static Future addAddress({
    required String name,
    required String address,
    required LatLng latLng,
  }) {
    return Api().postJson(
      ApiConstants.addAddress,
      bodyData: {
        "name": name,
        "address": address,
        "latitude": latLng.latitude,
        "longitude": latLng.longitude,
      },
    );
  }

  static Future<UserAddressModel> getAddress() async {
    return UserAddressModel.fromJson(
      await Api().getJson(ApiConstants.getAddress),
    );
  }

  static Future<BookingCreateModel> bookingCreate({
    required int bookingContactId,
    required String originAddress,
    required destinationAddress,
    required LatLng originLatLng,
    required LatLng destinationLatLng,
  }) async {
    const apiTag = 'POST ${ApiConstants.baseUrl}${ApiConstants.bookingCreate}';
    final data = await Api().postJson(
      ApiConstants.bookingCreate,
      bodyData: {
        "pickup_latitude": originLatLng.latitude,
        "pickup_longitude": originLatLng.longitude,
        "pickup_address": originAddress,
        "dropoff_latitude": destinationLatLng.latitude,
        "dropoff_longitude": destinationLatLng.longitude,
        "dropoff_address": destinationAddress,
        "booking_contact_id": bookingContactId,
      },
      showException: false,
      apiTag: apiTag,
    );
    return BookingCreateModel.fromJson(data);
  }

  static Future updatePickUpLocation({
    required String bookingId,
    required String address,
    required LatLng latLng,
  }) {
    return Api().postJson(
      "${ApiConstants.bookingPrefix}$bookingId/update-pickup",
      bodyData: {
        "pickup_latitude": latLng.latitude,
        "pickup_longitude": latLng.longitude,
        "pickup_address": address,
      },
    );
  }

  static Future vehicleBook({
    required String bookingId,
    required String vehicleId,
    required String paymentType,
    bool showException = true,
  }) {
    return Api().postJson(
      ApiConstants.vehicleBook,
      bodyData: {
        "booking_id": bookingId,
        "ride_type_id": vehicleId,
        "payment_type": paymentType,
      },
      showException: showException,
    );
  }

  static Future confirmRide(String bookingId) {
    return Api().postJson("${ApiConstants.bookingPrefix}$bookingId/is-conform");
  }

  static Future cancelRide(String bookingId, String reason) {
    return Api().postJson(
      ApiConstants.cancelRide,
      bodyData: {"booking_id": bookingId, "reason": reason},
    );
  }

  static Future<OfferModel> getOfferList({
    required int pageNo,
    required String bookingID,
    required String rideType,
  }) async {
    final data = await Api().getJson(
      "${ApiConstants.getOfferList}$pageNo&booking_id=$bookingID&ride_type_id=$rideType",
      includeAuthToken: false,
    );
    return OfferModel.fromJson(data);
  }

  static Future<Map<String, dynamic>?> applyCode({
    required String code,
    required int bookingId,
    required String rideTypeId,
  }) async {
    final decoded = await Api().postJson(
      ApiConstants.promoCodeApply,
      bodyData: {
        "promo_code": code,
        "booking_id": bookingId,
        "ride_type_id": rideTypeId,
      },
    );
    return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
  }

  static Future<BannerModel> getBannerList({
    double? latitude,
    double? longitude,
  }) async {
    final queryData = <String, dynamic>{'code': AppPreference.getLanguage()};
    if (latitude != null && longitude != null) {
      // The backend picks the banners for the user's city.
      queryData['filter_by_city'] = 1;
      queryData['latitude'] = latitude;
      queryData['longitude'] = longitude;
    }
    return BannerModel.fromJson(
      await Api().getJson(ApiConstants.banner, queryData: queryData),
    );
  }

  static Future removePromoCode(int bookingId) {
    return Api().postJson(
      ApiConstants.removePromoCode,
      bodyData: {"booking_id": bookingId},
    );
  }

  static Future driverRating({
    required int bookingId,
    required double rating,
    required String comment,
  }) {
    return Api().postJson(
      ApiConstants.driverRating,
      bodyData: {"booking_id": bookingId, "rating": rating, "comment": comment},
    );
  }

  static Future<Map> paymentInt({
    required String bookingId,
    required double amount,
    required String method,
    required bool isSplit,
    required String tip,
  }) async {
    final tipValue = num.tryParse(tip.trim()) ?? 0;
    return await Api().postJson(
      ApiConstants.onlinePaymentInt,
      bodyData: {
        "booking_id": bookingId,
        "payment_method": method,
        "amount": amount,
        "currency": AppConstant().currency,
        "is_split": isSplit,
        "tip_amount": tipValue,
      },
    );
  }

  static Future<Map> verifyPayment({required String transactionID}) async {
    return await Api().postJson(
      ApiConstants.verifyPayment,
      bodyData: {"transaction_id": transactionID},
    );
  }

  static Future<Map> updatePaymentMode({
    required String paymentMode,
    required String bookingId,
  }) async {
    return await Api().postJson(
      ApiConstants.paymentModeUpdate,
      bodyData: {"booking_id": bookingId, "payment_method": paymentMode},
    );
  }

  static Future<UserAccountListModel> getUserNameList() async {
    return UserAccountListModel.fromJson(
      await Api().getJson(ApiConstants.forMeGetList),
    );
  }

  static Future addUserName({
    required String name,
    required String phone,
    required String imagePath,
  }) async {
    final res = await Api().sendMultipartRequestPost(
      ApiConstants.forMeAdd,
      bodyData: {'name': name, "mobile_number": phone},
      imageName: ['profile_pic'],
      profileImage: imagePath.isEmpty ? [] : [imagePath],
    );

    if (res['success'] == false) {
      AppSnackBar.showErrorSnackBar(message: res['message'], isError: true);
      throw "ERROR::$res";
    }
    return res;
  }

  /// Driving route from [origin] to [destination], fetched by the backend
  /// from Google. Throws [AppException] when there is no route; [showError]
  /// shows its message.
  static Future<({List<LatLng> points, int? durationSeconds})> getRoute(
    LatLng origin,
    LatLng destination, {
    bool showError = true,
  }) async {
    final res = await Api().postJson(
      ApiConstants.route,
      bodyData: {
        "origin_latitude": origin.latitude,
        "origin_longitude": origin.longitude,
        "destination_latitude": destination.latitude,
        "destination_longitude": destination.longitude,
      },
      showToast: false,
      showException: showError,
      apiTag: 'POST ${ApiConstants.baseUrl}${ApiConstants.route}',
    );
    final data = res["data"];
    final encoded = data is Map ? "${data["encoded_polyline"] ?? ""}" : "";
    if (res["error"] == true || encoded.isEmpty) {
      final exception = AppException(
        message: "${res["message"] ?? ""}",
        errorCode: 404,
      );
      if (showError && exception.message.isNotEmpty) exception.show();
      throw exception;
    }
    return (
      points: PolylinePoints.decodePolyline(
        encoded,
      ).map((point) => LatLng(point.latitude, point.longitude)).toList(),
      durationSeconds: int.tryParse("${data["duration_seconds"] ?? ""}"),
    );
  }

  /// Place suggestions for [input], nearest to [near] first. Errors are not
  /// shown; the search just has no results.
  static Future<List<Prediction>> searchPlaces(
    String input, {
    LatLng? near,
    String? sessionToken,
  }) async {
    final res = await Api().postJson(
      ApiConstants.placesAutocomplete,
      bodyData: {
        "input": input,
        if (near != null) "latitude": near.latitude,
        if (near != null) "longitude": near.longitude,
        if (sessionToken != null) "session_token": sessionToken,
      },
      showToast: false,
      showException: false,
    );
    final data = res["data"];
    if (res["error"] == true || data is! Map) return [];
    return AddressPlaceModel.fromJson(
          Map<String, dynamic>.from(data),
        ).predictions ??
        [];
  }

  /// Coordinates and address of [placeId]. Throws [AppException] and shows
  /// its message when the place isn't found.
  static Future<({LatLng? latLng, String formattedAddress})> getPlaceDetails(
    String placeId, {
    String? sessionToken,
  }) async {
    final res = await Api().postJson(
      ApiConstants.placeDetails,
      bodyData: {
        "place_id": placeId,
        if (sessionToken != null) "session_token": sessionToken,
      },
    );
    final data = res["data"];
    if (res["error"] == true || data is! Map) {
      final exception = AppException(
        message: "${res["message"] ?? ""}",
        errorCode: 404,
      );
      if (exception.message.isNotEmpty) exception.show();
      throw exception;
    }
    final lat = double.tryParse("${data["latitude"] ?? ""}");
    final lng = double.tryParse("${data["longitude"] ?? ""}");
    return (
      latLng: lat == null || lng == null ? null : LatLng(lat, lng),
      formattedAddress: "${data["formatted_address"] ?? ""}",
    );
  }

  static Future<RideTypeListModel> getRideTypeList() async {
    return RideTypeListModel.fromJson(
      await Api().getJson(
        ApiConstants.rideTypeList,
        queryData: {'code': AppPreference.getLanguage()},
      ),
    );
  }
}
