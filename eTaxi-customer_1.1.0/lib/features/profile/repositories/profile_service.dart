import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/api/api_constants.dart';

import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/features/profile/models/emergency_model.dart';
import 'package:e_taxi/features/profile/models/notification_model.dart';
import 'package:e_taxi/features/profile/models/referral_stats_model.dart';
import 'package:e_taxi/features/profile/models/user_model.dart';

class ProfileService {
  static Future<UserProfileModel> getUserProfile() async {
    return UserProfileModel.fromJson(
      await Api().getJson(ApiConstants.userProfile),
    );
  }

  static Future updateProfile({
    required Map<String, String> body,
    required List<String> imageList,
    required List<String> imageName,
  }) async {
    final res = await Api().sendMultipartRequestPost(
      ApiConstants.updateProfile,
      imageName: imageName,
      profileImage: imageList,
      bodyData: body,
    );

    if (res['success'] == false) {
      AppSnackBar.showErrorSnackBar(message: res['message'], isError: true);
      throw "ERROR::$res";
    }
    return res;
  }

  static Future addEmergency({required String name, required String phone}) {
    return Api().postJson(
      ApiConstants.addEmergency,
      bodyData: {"name": name, "mobile_number": phone},
    );
  }

  static Future<EmergencyModel> getEmergency() async {
    return EmergencyModel.fromJson(
      await Api().getJson(ApiConstants.getEmergency),
    );
  }

  static Future deleteEmergency(int id) {
    return Api().deleteJson("${ApiConstants.deleteEmergency}$id");
  }

  static Future<NotificationModel> getNotificationList({int page = 1}) async {
    return NotificationModel.fromJson(
      await Api().getJson("${ApiConstants.getNotificationList}$page"),
    );
  }

  static Future changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return Api().postJson(
      ApiConstants.changePassword,
      bodyData: {
        "current_password": currentPassword,
        "new_password": newPassword,
      },
    );
  }

  static Future deleteAccount() {
    return Api().postJson(ApiConstants.deleteAccount);
  }

  static Future logOutAccount({Map<String, String>? header}) {
    return Api().postJson(ApiConstants.logOutAccount, header: header);
  }

  static Future<ReferralStatsModel> getReferralStats() async {
    return ReferralStatsModel.fromJson(
      await Api().getJson(ApiConstants.referralStats),
    );
  }
}
