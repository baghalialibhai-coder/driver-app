import 'dart:convert';
import 'package:e_taxi/utils/json_parse.dart';

ReferralStatsModel referralStatsModelFromJson(String str) =>
    ReferralStatsModel.fromJson(json.decode(str));

String referralStatsModelToJson(ReferralStatsModel data) =>
    json.encode(data.toJson());

class ReferralStatsModel {
  bool? success;
  String? message;
  Data? data;

  ReferralStatsModel({this.success, this.message, this.data});

  ReferralStatsModel copyWith({
    bool? success,
    String? message,
    Data? data,
  }) =>
      ReferralStatsModel(
        success: success ?? this.success,
        message: message ?? this.message,
        data: data ?? this.data,
      );

  factory ReferralStatsModel.fromJson(Map<String, dynamic> json) {
    final rawData = json["data"];
    Map<String, dynamic>? dataJson;

    if (rawData is Map<String, dynamic>) {
      dataJson = rawData;
    } else if (rawData is Map) {
      dataJson = Map<String, dynamic>.from(rawData);
    } else if (json.containsKey("driver_referrer_reward") ||
        json.containsKey("referral_code")) {
      dataJson = json;
    }

    return ReferralStatsModel(
      success: json["success"],
      message: json["message"],
      data: dataJson == null ? null : Data.fromJson(dataJson),
    );
  }

  Map<String, dynamic> toJson() => {
    "success": success,
    "message": message,
    "data": data?.toJson(),
  };
}

class Data {
  String? referralCode;
  int? referredUsers;
  num? totalBonuses;
  num? creditedBonuses;
  num? pendingBonuses;
  num? totalEarned;
  String? driverReferrerReward;
  String? driverReferredReward;
  String? driverFriendDiscountPercent;

  Data({
    this.referralCode,
    this.referredUsers,
    this.totalBonuses,
    this.creditedBonuses,
    this.pendingBonuses,
    this.totalEarned,
    this.driverReferrerReward,
    this.driverReferredReward,
    this.driverFriendDiscountPercent,
  });

  Data copyWith({
    String? referralCode,
    int? referredUsers,
    num? totalBonuses,
    num? creditedBonuses,
    num? pendingBonuses,
    num? totalEarned,
    String? driverReferrerReward,
    String? driverReferredReward,
    String? driverFriendDiscountPercent,
  }) =>
      Data(
        referralCode: referralCode ?? this.referralCode,
        referredUsers: referredUsers ?? this.referredUsers,
        totalBonuses: totalBonuses ?? this.totalBonuses,
        creditedBonuses: creditedBonuses ?? this.creditedBonuses,
        pendingBonuses: pendingBonuses ?? this.pendingBonuses,
        totalEarned: totalEarned ?? this.totalEarned,
        driverReferrerReward: driverReferrerReward ?? this.driverReferrerReward,
        driverReferredReward:
            driverReferredReward ?? this.driverReferredReward,
        driverFriendDiscountPercent: driverFriendDiscountPercent ??
            this.driverFriendDiscountPercent,
      );

  factory Data.fromJson(Map<String, dynamic> json) => Data(
    referralCode: json["referral_code"]?.toString(),
    referredUsers: json["referred_users"] is int
        ? json["referred_users"]
        : int.tryParse(json["referred_users"]?.toString() ?? ""),
    totalBonuses: JsonParse.asNum(json["total_bonuses"]),
    creditedBonuses: JsonParse.asNum(json["credited_bonuses"]),
    pendingBonuses: JsonParse.asNum(json["pending_bonuses"]),
    totalEarned: JsonParse.asNum(json["total_earned"]),
    driverReferrerReward: json["driver_referrer_reward"]?.toString(),
    driverReferredReward: json["driver_referred_reward"]?.toString(),
    driverFriendDiscountPercent:
        json["driver_friend_discount_percent"]?.toString(),
  );

  Map<String, dynamic> toJson() => {
    "referral_code": referralCode,
    "referred_users": referredUsers,
    "total_bonuses": totalBonuses,
    "credited_bonuses": creditedBonuses,
    "pending_bonuses": pendingBonuses,
    "total_earned": totalEarned,
    "driver_referrer_reward": driverReferrerReward,
    "driver_referred_reward": driverReferredReward,
    "driver_friend_discount_percent": driverFriendDiscountPercent,
  };
}
