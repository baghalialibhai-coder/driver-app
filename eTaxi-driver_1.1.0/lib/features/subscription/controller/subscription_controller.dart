import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/core/api/common_api_caller.dart';
import 'package:e_taxi/core/api/exception/app_exception.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/api_params.dart';
import 'package:e_taxi/utils/loading_mixin.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:get/get.dart';

import 'package:e_taxi/features/subscription/models/subscription_model.dart';
import 'package:e_taxi/features/subscription/repositories/subscription_service.dart';
import 'package:e_taxi/features/wallet/widgets/payment_webview.dart';

class SubscriptionController extends GetxController
    with LoadingMixin, LoadingApiMixin {
  static SubscriptionController get instance =>
      Get.isRegistered<SubscriptionController>()
      ? Get.find<SubscriptionController>()
      : Get.put(SubscriptionController());

  /// Verify-payment polling after the payment screen closes, as agreed with
  /// the backend: every 3 seconds, up to 10 times (~30 seconds).
  static const int _verifyAttempts = 10;
  static const Duration _verifyInterval = Duration(seconds: 3);
  static const int _historyPerPage = 20;

  final Rxn<SubscriptionPlansData> plansData = Rxn<SubscriptionPlansData>();
  final RxBool plansLoading = false.obs;

  /// An online payment that was still pending when polling gave up. The
  /// screen offers "Check again" for it.
  final RxnString pendingTransactionId = RxnString();

  final RxList<Subscription> history = <Subscription>[].obs;
  final RxBool historyLoading = false.obs;
  final RxBool historyLoadingMore = false.obs;
  int _historyPage = 1;
  bool hasMoreHistory = true;

  bool get isEnabled => plansData.value?.isEnabled ?? false;

  Subscription? get activeSubscription => plansData.value?.activeSubscription;

  /// [silent] skips the loader and the error snackbar, for background
  /// refreshes (home load, drawer open). A failed refresh keeps the last data.
  Future<void> getPlans({bool silent = false}) async {
    if (!silent) plansLoading(true);
    await processApi(
      () => SubscriptionService.getPlans(showToast: !silent),
      result: (data) => plansData.value = data,
      error: (error, stack) {
        LogUtils.printError("SUBSCRIPTION PLANS ERROR ::$error, $stack");
      },
    );
    if (!silent) plansLoading(false);
  }

  /// Starts a purchase. A wallet purchase that activates straight away is
  /// finished here; a result with `requiresPayment` is returned for the
  /// screen to confirm (if it's an earlier pending payment) and pass to
  /// [completeOnlinePayment]. Returns null on an error (already shown).
  Future<SubscriptionPurchaseResult?> purchase({
    required SubscriptionPlan plan,
    required String paymentMethod,
  }) async {
    final planId = plan.id;
    if (planId == null) return null;
    SubscriptionPurchaseResult? purchaseResult;
    await processApi(
      () => SubscriptionService.purchase(
        planId: planId,
        paymentMethod: paymentMethod,
      ),
      result: (data) => purchaseResult = data,
      error: (error, stack) {
        LogUtils.printError("SUBSCRIPTION PURCHASE ERROR ::$error, $stack");
      },
      loading: handleLoading,
    );
    final result = purchaseResult;
    if (result == null) return null;
    if (!result.requiresPayment) {
      _showMessage(result.message, isError: false);
      await getPlans(silent: true);
    }
    return result;
  }

  /// Opens the payment link, then verifies once the screen closes, whether a
  /// gateway redirect closed it or the driver went back: the redirect pages
  /// don't tell success from failure, only verify-payment does.
  Future<void> completeOnlinePayment(SubscriptionPayment payment) async {
    if (payment.transactionId.isEmpty) return;
    pendingTransactionId.value = payment.transactionId;
    if (payment.paymentLink.isNotEmpty) {
      await Get.to(() => PaymentWebViewScreen(webUrl: payment.paymentLink));
    }
    await verifyPayment(payment.transactionId);
  }

  /// Polls verify-payment until the payment completes or fails. If it is
  /// still pending after [_verifyAttempts], [pendingTransactionId] stays set
  /// so the driver can check again. [poll] false checks once.
  Future<void> verifyPayment(String transactionId, {bool poll = true}) async {
    final attempts = poll ? _verifyAttempts : 1;
    handleLoading(true);
    var status = SubscriptionPaymentStatus.pending;
    var message = "";
    for (var attempt = 1; attempt <= attempts; attempt++) {
      (status, message) = await _verifyOnce(transactionId);
      if (status != SubscriptionPaymentStatus.pending) break;
      if (attempt < attempts) await Future.delayed(_verifyInterval);
    }
    handleLoading(false);

    switch (status) {
      case SubscriptionPaymentStatus.completed:
        pendingTransactionId.value = null;
        _showMessage(message, isError: false);
        await getPlans(silent: true);
      case SubscriptionPaymentStatus.failed:
        pendingTransactionId.value = null;
        _showMessage(message, isError: true);
      case SubscriptionPaymentStatus.pending:
        _showMessage(AppString.paymentPendingMessage.tr, isError: true);
    }
  }

  /// One verify-payment call. Network errors count as pending so polling
  /// continues; an unknown transaction (404) counts as failed.
  Future<(SubscriptionPaymentStatus, String)> _verifyOnce(
    String transactionId,
  ) async {
    try {
      final res = await SubscriptionService.verifyPayment(
        transactionId: transactionId,
      );
      final data = res is Map ? res[ApiParams.data] : null;
      final status = data is Map
          ? SubscriptionPaymentStatus.fromValue(
              data[ApiParams.paymentStatus]?.toString(),
            )
          : null;
      final message = res is Map ? '${res[ApiParams.message] ?? ''}' : '';
      return (status ?? SubscriptionPaymentStatus.completed, message);
    } on AppException catch (e) {
      final code = e.getErrorCode();
      if (code == 404) return (SubscriptionPaymentStatus.failed, e.message);
      return (
        SubscriptionPaymentStatus.fromHttpStatus(code) ??
            SubscriptionPaymentStatus.pending,
        e.message,
      );
    } catch (e, st) {
      LogUtils.printError("SUBSCRIPTION VERIFY ERROR ::$e, $st");
      return (SubscriptionPaymentStatus.pending, "");
    }
  }

  Future<void> getHistory({bool refresh = true}) async {
    if (refresh) {
      _historyPage = 1;
      hasMoreHistory = true;
      historyLoading(true);
    } else {
      if (!hasMoreHistory || historyLoadingMore.value || historyLoading.value) {
        return;
      }
      historyLoadingMore(true);
    }
    await processApi(
      () => SubscriptionService.getHistory(
        page: _historyPage,
        perPage: _historyPerPage,
      ),
      result: (data) {
        if (refresh) {
          history.assignAll(data.subscriptions);
        } else {
          history.addAll(data.subscriptions);
        }
        final pagination = data.pagination;
        hasMoreHistory = pagination != null
            ? (pagination.currentPage ?? 0) < (pagination.lastPage ?? 0)
            : data.subscriptions.length >= _historyPerPage;
        _historyPage++;
      },
      error: (error, stack) {
        LogUtils.printError("SUBSCRIPTION HISTORY ERROR ::$error, $stack");
      },
    );
    historyLoading(false);
    historyLoadingMore(false);
  }

  void _showMessage(String message, {required bool isError}) {
    if (message.trim().isEmpty) return;
    AppSnackBar.showErrorSnackBar(message: message, isError: isError);
  }
}
