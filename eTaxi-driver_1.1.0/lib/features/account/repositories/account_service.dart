import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/constants/api_constants.dart';
import 'package:e_taxi/utils/api_params.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:e_taxi/features/account/models/cash_collection_model.dart';
import 'package:e_taxi/features/account/models/location_list_model.dart';
import 'package:e_taxi/features/account/models/notification_model.dart';
import 'package:e_taxi/features/account/models/performer_model.dart';
import 'package:e_taxi/features/account/models/referral_stats_model.dart';
import 'package:e_taxi/features/account/models/user_model.dart';

class AccountService {
  static Future<UserDataModel> getUserProfile() async =>
      UserDataModel.fromJson(await Api().getJson(ApiConstants.getUserProfile));

  /// Returns `null` on failure (the error is already shown to the user).
  static Future updateProfile({
    required String name,
    required String email,
    required String dob,
    required String imagePath,
  }) async {
    try {
      return await Api().multiPartJson(
        ApiConstants.register,
        [if (imagePath.isNotEmpty) imagePath],
        fieldNames: const ['driver_profile_image'],
        mapBodyData: {
          "step": '1',
          "name": name,
          "email": email,
          "date_of_birth": dob,
        },
      );
    } catch (_) {
      return null;
    }
  }

  static Future changePassword({
    required String currentPassword,
    required String newPassword,
  }) => Api().postJson(
    ApiConstants.changePassword,
    bodyData: {
      ApiParams.currentPassword: currentPassword,
      ApiParams.newPassword: newPassword,
    },
  );

  static Future accountDelete() => Api().postJson(ApiConstants.accountDelete);

  static Future accountLogout() => Api().postJson(ApiConstants.accountLogout);

  static Future<NotificationModel> getNotificationList({int page = 1}) async =>
      NotificationModel.fromJson(
        await Api().getJson("${ApiConstants.getNotificationList}$page"),
      );

  static Future<PerformerDataModel> getPerformancedata() async =>
      PerformerDataModel.fromJson(
        await Api().getJson(ApiConstants.getPerformanceList),
      );

  static Future addLocationData({
    required String title,
    required String address,
    required LatLng latLang,
    required String name,
  }) => Api().postJson(
    ApiConstants.saveLocation,
    bodyData: {
      "name": name,
      "address": address,
      "latitude": latLang.latitude,
      "longitude": latLang.longitude,
      "type": title,
      "is_default": 1,
    },
  );

  static Future<LocationDataModel> getLocationList() async =>
      LocationDataModel.fromJson(
        await Api().getJson(ApiConstants.saveLocation),
      );

  static Future<CashCollectedModel> getCashCollectionPoint() async =>
      CashCollectedModel.fromJson(
        await Api().getJson(ApiConstants.cashCollection),
      );

  static Future licenceUpdate({required String licence}) => Api().postJson(
    ApiConstants.licenceUpdate,
    bodyData: {"registration_number": licence},
  );

  static Future<ReferralStatsModel> getReferralStats() async =>
      ReferralStatsModel.fromJson(
        await Api().getJson(ApiConstants.referralStats),
      );
}
