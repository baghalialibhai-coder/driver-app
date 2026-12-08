import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/constants/api_constants.dart';
import 'package:e_taxi/utils/api_params.dart';

import 'package:e_taxi/features/subscription/models/subscription_model.dart';

class SubscriptionService {
  static Future<SubscriptionPlansData> getPlans({bool showToast = true}) async {
    final res = await Api().getJson(
      ApiConstants.subscriptionPlans,
      showToast: showToast,
    );
    return SubscriptionPlansData.fromJson(res[ApiParams.data] ?? {});
  }

  static Future<SubscriptionPurchaseResult> purchase({
    required int planId,
    required String paymentMethod,
  }) async => SubscriptionPurchaseResult.fromJson(
    await Api().postJson(
      ApiConstants.subscriptionPurchase,
      bodyData: {
        ApiParams.planId: planId,
        ApiParams.paymentMethod: paymentMethod,
      },
    ),
  );

  /// Returns the decoded body for a completed payment. Pending (202), failed
  /// (402) and unknown transactions (404) throw an `AppException` with that
  /// code and the backend message, without a snackbar: callers poll this.
  static Future verifyPayment({required String transactionId}) =>
      Api().postJson(
        ApiConstants.subscriptionVerifyPayment,
        bodyData: {ApiParams.transactionId: transactionId},
        showToast: false,
      );

  static Future<SubscriptionHistoryData> getHistory({
    required int page,
    required int perPage,
  }) async {
    final res = await Api().getJson(
      ApiConstants.subscriptionHistory,
      queryData: {
        ApiParams.page: page.toString(),
        ApiParams.perPage: perPage.toString(),
      },
    );
    return SubscriptionHistoryData.fromJson(res[ApiParams.data] ?? {});
  }
}
