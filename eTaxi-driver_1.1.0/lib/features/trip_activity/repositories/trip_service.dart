import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/constants/api_constants.dart';
import 'package:e_taxi/utils/api_params.dart';

import 'package:e_taxi/features/trip_activity/models/trip_activity_model.dart';

class TripService {
  static Future<TripActivityModel> getTripList(
    Map<String, dynamic> query,
  ) async => TripActivityModel.fromJson(
    await Api().getJson(ApiConstants.getTripDetails, queryData: query),
  );

  static Future tripSupport({
    required List<String> imageList,
    required String bookingId,
    required String subject,
    required String msg,
  }) => Api().multiPartJson(
    ApiConstants.tripSupportTicket,
    imageList,
    fieldName: "attachments[]",
    mapBodyData: {
      "subject": subject,
      "message": msg,
      "category": "booking",
      ApiParams.bookingId: bookingId,
    },
  );
}
