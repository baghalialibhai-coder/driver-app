import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/constants/api_constants.dart';
import 'package:e_taxi/utils/app_preferences.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/features/help_center/models/emergency_model.dart';
import 'package:e_taxi/features/help_center/models/support_model.dart';
import 'package:e_taxi/features/help_center/models/ticket_support_model.dart';

class HelpCenterService {
  static Future addEmergency({required String name, required String phone}) =>
      Api().postJson(
        ApiConstants.addEmergency,
        bodyData: {"name": name, "mobile_number": phone, "is_primary": true},
      );

  static Future<EmergencyModel> getEmergency() async =>
      EmergencyModel.fromJson(await Api().getJson(ApiConstants.getEmergency));

  static Future deleteEmergency(int id) =>
      Api().deleteJson("${ApiConstants.deleteEmergency}$id");

  static Future<SupportModel> contactSupport() async {
    final saved = AppPreference.getLanguage().trim();
    final lang = saved.isNotEmpty ? saved : Constants.currentLanguageCode;
    return SupportModel.fromJson(
      await Api().getJson(
        ApiConstants.contactSupport,
        queryData: {'lang': lang},
      ),
    );
  }

  static Future<TicketSupportModel> getSupportDetails(String id) async =>
      TicketSupportModel.fromJson(
        await Api().getJson("${ApiConstants.getSupportDetails}$id"),
      );

  static Future supportDocumentUpdate({
    required String id,
    required int index,
    required List<String> imageList,
  }) => Api().multiPartJson(
    "${ApiConstants.getSupportDetails}$id/attachments/$index",
    imageList,
    fieldName: "file",
  );

  static Future supportDocDelete({required String id, required int index}) =>
      Api().deleteJson(
        "${ApiConstants.getSupportDetails}$id/attachments/$index",
      );

  static Future raiseTicket({
    required String title,
    required String des,
    required List<String> imagePath,
  }) => Api().multiPartJson(
    ApiConstants.tripSupportTicket,
    imagePath,
    fieldName: "attachments[]",
    mapBodyData: {"category": title, "subject": title, "message": des},
  );
}
