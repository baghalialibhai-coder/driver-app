class ReferralStatsModel {
  bool? success;
  String? message;
  ReferralStatsData? data;

  ReferralStatsModel({this.success, this.message, this.data});

  ReferralStatsModel copyWith({
    bool? success,
    String? message,
    ReferralStatsData? data,
  }) =>
      ReferralStatsModel(
        success: success ?? this.success,
        message: message ?? this.message,
        data: data ?? this.data,
      );

  factory ReferralStatsModel.fromJson(Map<String, dynamic> json) =>
      ReferralStatsModel(

        success: json.containsKey("success") ? json["success"] : true,
        message: json["message"],
        data: json["data"] != null
            ? ReferralStatsData.fromJson(json["data"])
            : ReferralStatsData.fromJson(json),
      );

  Map<String, dynamic> toJson() => {
        "success": success,
        "message": message,
        "data": data?.toJson(),
      };
}

class ReferralStatsData {
  dynamic userReferrerReward;
  dynamic userReferredReward;
  dynamic userFriendDiscountPercent;

  ReferralStatsData({
    this.userReferrerReward,
    this.userReferredReward,
    this.userFriendDiscountPercent,
  });

  ReferralStatsData copyWith({
    dynamic userReferrerReward,
    dynamic userReferredReward,
    dynamic userFriendDiscountPercent,
  }) =>
      ReferralStatsData(
        userReferrerReward: userReferrerReward ?? this.userReferrerReward,
        userReferredReward: userReferredReward ?? this.userReferredReward,
        userFriendDiscountPercent:
            userFriendDiscountPercent ?? this.userFriendDiscountPercent,
      );

  factory ReferralStatsData.fromJson(Map<String, dynamic> json) =>
      ReferralStatsData(
        userReferrerReward: json["user_referrer_reward"],
        userReferredReward: json["user_referred_reward"],
        userFriendDiscountPercent: json["user_friend_discount_percent"],
      );

  Map<String, dynamic> toJson() => {
        "user_referrer_reward": userReferrerReward,
        "user_referred_reward": userReferredReward,
        "user_friend_discount_percent": userFriendDiscountPercent,
      };
}
