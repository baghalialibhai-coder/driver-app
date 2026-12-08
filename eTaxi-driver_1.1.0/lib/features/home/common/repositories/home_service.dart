import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/constants/api_constants.dart';
import 'package:e_taxi/utils/api_params.dart';
import 'package:e_taxi/utils/json_parse.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:e_taxi/features/auth/models/ride_type_list_model.dart';
import 'package:e_taxi/features/home/cancel_request/models/cancellation_charge_model.dart';
import 'package:e_taxi/features/home/ride/models/route_model.dart';

class HomeServices {
  static Future userOnlineOffline(LatLng latLng, int online) => Api().postJson(
    ApiConstants.onlineOffline,
    bodyData: {
      "latitude": latLng.latitude,
      "longitude": latLng.longitude,
      "online": online,
    },
  );

  static Future updateDriverLocation(LatLng latLng) => Api().postJson(
    ApiConstants.driverLocationUpdate,
    bodyData: {"latitude": latLng.latitude, "longitude": latLng.longitude},
    showToast: false,
  );

  /// Driving route from [origin] to [destination], or `null` when the backend
  /// reports no route. Called repeatedly in the background, so failures are
  /// not shown to the user.
  static Future<RouteModel?> getRoute({
    required LatLng origin,
    required LatLng destination,
  }) async {
    final json = await Api().postJson(
      ApiConstants.driverRoute,
      bodyData: {
        ApiParams.originLatitude: origin.latitude,
        ApiParams.originLongitude: origin.longitude,
        ApiParams.destinationLatitude: destination.latitude,
        ApiParams.destinationLongitude: destination.longitude,
      },
      showToast: false,
    );
    if (json is! Map || JsonParse.asBoolOr(json[ApiParams.error])) {
      LogUtils.printError(
        "Route not found: ${json is Map ? json[ApiParams.message] : json}",
      );
      return null;
    }
    final data = json[ApiParams.data];
    return data is Map
        ? RouteModel.fromJson(Map<String, dynamic>.from(data))
        : null;
  }

  static Future<CancellationChargeModel> getCancellationCharge({
    required String bookingId,
  }) async => CancellationChargeModel.fromJson(
    await Api().getJson(
      ApiConstants.cancellationCharge,
      queryData: {ApiParams.bookingId: bookingId},
    ),
  );

  static Future updateBookingRideStatus({
    required double totalDistance,
    required String bookingId,
    required int status,
    required String address,
    required LatLng latLng,
    required String otp,
    required String cancelReason,
  }) async {
    final url =
        "${ApiConstants.updateBookingRideStatus}$bookingId/update-status";
    final bodyData = {
      ApiParams.status: status,
      "dropoff_latitude": latLng.latitude,
      "dropoff_longitude": latLng.longitude,
      "dropoff_address": address,
      "otp": otp,
      "reason": cancelReason,
      "total_distance": totalDistance * (0.001),
    };

    final isCancel = status == RideStatus.cancelled.code;
    if (isCancel) {
      LogUtils.printAction(
        "CANCEL_REQUEST → API request | POST $url | body: $bodyData",
      );
    }

    final decoded = await Api().postJson(url, bodyData: bodyData);
    if (isCancel) {
      LogUtils.printSuccess("CANCEL_REQUEST → API response | body: $decoded");
    }
    return decoded;
  }

  static Future customerOtpVerify({
    required String otp,
    required String bookingId,
  }) => Api().postJson(
    ApiConstants.customerOtpVerify,
    bodyData: {ApiParams.bookingId: bookingId, "otp": otp},
  );

  static Future driverReview({
    required int bookingId,
    required double rating,
    required String comment,
  }) => Api().postJson(
    ApiConstants.reviewDriver,
    bodyData: {
      ApiParams.bookingId: bookingId,
      "rating": rating,
      "comment": comment,
    },
  );

  static Future driverAcceptPayment({
    required int paymentId,
    required double amount,
  }) => Api().postJson(
    ApiConstants.driverPaymentAccept,
    bodyData: {"payment_method_id": paymentId, "amount": amount},
  );

  static Future reportIssueSubmit({
    required int bookingId,
    required String issueType,
    required String description,
  }) => Api().postJson(
    ApiConstants.reportIssue,
    bodyData: {
      ApiParams.bookingId: bookingId,
      "issue_type": issueType,
      "custom_issue": description,
    },
  );

  static Future driverConfirmCashPayment({
    required String transactionId,
    required String status,
  }) => Api().postJson(
    ApiConstants.driverPaymentAccept,
    bodyData: {
      ApiParams.transactionId: transactionId,
      ApiParams.status: status,
    },
  );

  static Future<RideTypeListModel> getRideTypeList() async =>
      RideTypeListModel.fromJson(
        await Api().getJson(ApiConstants.rideTypeList),
      );
}
