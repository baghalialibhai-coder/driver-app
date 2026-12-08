import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/api/api_constants.dart';

import 'package:e_taxi/features/trip/models/support_chat_model.dart';
import 'package:e_taxi/features/trip/models/trip_details_model.dart';

class TripService {
  static Future<TripDetailsModel> getTripList(int page) async {
    return TripDetailsModel.fromJson(
      await Api().getJson("${ApiConstants.getTripList}$page"),
    );
  }

  static Future<SupportChatModel> getSupportChatHistory({
    required String bookingId,
  }) async {
    return SupportChatModel.fromJson(
      await Api().getJson("${ApiConstants.supportChatHistory}$bookingId"),
    );
  }

  static Future refundRequest({
    required String bookingId,
    required String reason,
    required String des,
  }) {
    return Api().postJson(
      ApiConstants.refundRequest,
      bodyData: {"booking_id": bookingId, "reason": reason, "description": des},
    );
  }
}
