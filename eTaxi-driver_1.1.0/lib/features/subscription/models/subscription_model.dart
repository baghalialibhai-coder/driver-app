import 'package:e_taxi/commons/models/enums/enum.dart';
import 'package:e_taxi/commons/models/pagination_model.dart';
import 'package:e_taxi/utils/api_params.dart';
import 'package:e_taxi/utils/json_parse.dart';

/// A plan from `GET /driver/subscription/plans`. Money fields are JSON
/// numbers here (whole prices arrive as `499`, others as `499.5`), unlike the
/// string-typed login/profile APIs.
class SubscriptionPlan {
  final int? id;
  final String name;
  final String description;
  final num price;
  final String currencySymbol;
  final String durationType;
  final int durationDays;
  final num commissionRate;

  SubscriptionPlan({
    this.id,
    this.name = "",
    this.description = "",
    this.price = 0,
    this.currencySymbol = "",
    this.durationType = "",
    this.durationDays = 0,
    this.commissionRate = 0,
  });

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) =>
      SubscriptionPlan(
        id: JsonParse.asInt(json[ApiParams.id]),
        name: JsonParse.asString(json[ApiParams.name]) ?? "",
        description: JsonParse.asString(json[ApiParams.description]) ?? "",
        price: JsonParse.asNum(json[ApiParams.price]) ?? 0,
        currencySymbol: JsonParse.asString(json[ApiParams.currencySymbol]) ?? "",
        durationType: JsonParse.asString(json[ApiParams.durationType]) ?? "",
        durationDays: JsonParse.asInt(json[ApiParams.durationDays]) ?? 0,
        commissionRate: JsonParse.asNum(json[ApiParams.commissionRate]) ?? 0,
      );
}

/// The payment behind a subscription, in history items (`transaction`).
/// Null for plans with no payment record (e.g. assigned by the admin).
/// `source` is `gateway` for online payments.
class SubscriptionTransaction {
  final int? id;
  final String transactionId;
  final String source;
  final String paymentMethod;
  final num amount;
  final String currency;
  final String status;
  final String statusLabel;
  final String paidAt;

  SubscriptionTransaction({
    this.id,
    this.transactionId = "",
    this.source = "",
    this.paymentMethod = "",
    this.amount = 0,
    this.currency = "",
    this.status = "",
    this.statusLabel = "",
    this.paidAt = "",
  });

  factory SubscriptionTransaction.fromJson(Map<String, dynamic> json) =>
      SubscriptionTransaction(
        id: JsonParse.asInt(json[ApiParams.id]),
        transactionId: JsonParse.asString(json[ApiParams.transactionId]) ?? "",
        source: JsonParse.asString(json[ApiParams.source]) ?? "",
        paymentMethod: JsonParse.asString(json[ApiParams.paymentMethod]) ?? "",
        amount: JsonParse.asNum(json[ApiParams.amount]) ?? 0,
        currency: JsonParse.asString(json[ApiParams.currency]) ?? "",
        status: JsonParse.asString(json[ApiParams.status]) ?? "",
        statusLabel: JsonParse.asString(json[ApiParams.statusLabel]) ?? "",
        paidAt: JsonParse.asString(json[ApiParams.paidAt]) ?? "",
      );
}

/// A driver's subscription, as returned by the plans (`active_subscription`),
/// purchase, verify-payment and history APIs. `startsAt`/`endsAt` are the
/// server's local time (`Y-m-d H:i:s`, no offset; the timezone differs per
/// install), so they're shown as sent and never converted.
class Subscription {
  final int? id;
  final int? planId;
  final String planName;
  final num price;
  final String currencySymbol;
  final int durationDays;
  final String startsAt;
  final String endsAt;
  final int remainingDays;
  final String status;
  final String statusLabel;
  final String paymentMethod;
  final num commissionRate;

  /// Only sent in history items.
  final SubscriptionTransaction? transaction;

  Subscription({
    this.id,
    this.planId,
    this.planName = "",
    this.price = 0,
    this.currencySymbol = "",
    this.durationDays = 0,
    this.startsAt = "",
    this.endsAt = "",
    this.remainingDays = 0,
    this.status = "",
    this.statusLabel = "",
    this.paymentMethod = "",
    this.commissionRate = 0,
    this.transaction,
  });

  SubscriptionStatus? get subscriptionStatus =>
      SubscriptionStatus.fromValue(status);

  factory Subscription.fromJson(Map<String, dynamic> json) => Subscription(
    id: JsonParse.asInt(json[ApiParams.id]),
    planId: JsonParse.asInt(json[ApiParams.planId]),
    planName: JsonParse.asString(json[ApiParams.planName]) ?? "",
    price: JsonParse.asNum(json[ApiParams.price]) ?? 0,
    currencySymbol: JsonParse.asString(json[ApiParams.currencySymbol]) ?? "",
    durationDays: JsonParse.asInt(json[ApiParams.durationDays]) ?? 0,
    startsAt: JsonParse.asString(json[ApiParams.startsAt]) ?? "",
    endsAt: JsonParse.asString(json[ApiParams.endsAt]) ?? "",
    remainingDays: JsonParse.asInt(json[ApiParams.remainingDays]) ?? 0,
    status: JsonParse.asString(json[ApiParams.status]) ?? "",
    statusLabel: JsonParse.asString(json[ApiParams.statusLabel]) ?? "",
    paymentMethod: JsonParse.asString(json[ApiParams.paymentMethod]) ?? "",
    commissionRate: JsonParse.asNum(json[ApiParams.commissionRate]) ?? 0,
    transaction: json[ApiParams.transaction] is Map<String, dynamic>
        ? SubscriptionTransaction.fromJson(json[ApiParams.transaction])
        : null,
  );

  static Subscription? fromJsonOrNull(dynamic json) =>
      json is Map<String, dynamic> ? Subscription.fromJson(json) : null;
}

/// `data` of `GET /driver/subscription/plans`. `isEnabled` is false when the
/// admin has turned subscriptions off (plans and methods are then empty).
class SubscriptionPlansData {
  final bool isEnabled;
  final List<SubscriptionPlan> plans;
  final List<String> paymentMethods;
  final num walletBalance;
  final String currencySymbol;
  final Subscription? activeSubscription;

  SubscriptionPlansData({
    this.isEnabled = false,
    this.plans = const [],
    this.paymentMethods = const [],
    this.walletBalance = 0,
    this.currencySymbol = "",
    this.activeSubscription,
  });

  factory SubscriptionPlansData.fromJson(Map<String, dynamic> json) =>
      SubscriptionPlansData(
        isEnabled: JsonParse.asBoolOr(json[ApiParams.isEnabled]),
        plans: [
          for (final plan in json[ApiParams.plans] as List? ?? [])
            if (plan is Map<String, dynamic>) SubscriptionPlan.fromJson(plan),
        ],
        paymentMethods: [
          for (final method in json[ApiParams.paymentMethods] as List? ?? [])
            method.toString(),
        ],
        walletBalance: JsonParse.asNum(json[ApiParams.walletBalance]) ?? 0,
        currencySymbol: JsonParse.asString(json[ApiParams.currencySymbol]) ?? "",
        activeSubscription: Subscription.fromJsonOrNull(
          json[ApiParams.activeSubscription],
        ),
      );
}

/// An online payment started by `POST /driver/subscription/purchase`.
/// `isExistingPayment` is true when purchase returned the driver's earlier
/// payment (still pending, under 30 minutes old) instead of starting a new
/// one; `planId`/`planName` then name that payment's plan, which may differ
/// from the plan the driver just tapped.
class SubscriptionPayment {
  final String transactionId;
  final num amount;
  final String paymentMethod;
  final String paymentLink;
  final int? planId;
  final String planName;
  final bool isExistingPayment;

  SubscriptionPayment({
    this.transactionId = "",
    this.amount = 0,
    this.paymentMethod = "",
    this.paymentLink = "",
    this.planId,
    this.planName = "",
    this.isExistingPayment = false,
  });

  factory SubscriptionPayment.fromJson(Map<String, dynamic> json) =>
      SubscriptionPayment(
        transactionId: JsonParse.asString(json[ApiParams.transactionId]) ?? "",
        amount: JsonParse.asNum(json[ApiParams.amount]) ?? 0,
        paymentMethod: JsonParse.asString(json[ApiParams.paymentMethod]) ?? "",
        paymentLink: JsonParse.asString(json[ApiParams.paymentLink]) ?? "",
        planId: JsonParse.asInt(json[ApiParams.planId]),
        planName: JsonParse.asString(json[ApiParams.planName]) ?? "",
        isExistingPayment: JsonParse.asBoolOr(
          json[ApiParams.isExistingPayment],
        ),
      );
}

/// Response of `POST /driver/subscription/purchase`. When `requiresPayment`
/// is false the plan is already active (`subscription`); otherwise the driver
/// must complete `payment` online. Decide from `requiresPayment`, not from
/// the method picked: a wallet purchase can return an earlier pending online
/// payment.
class SubscriptionPurchaseResult {
  final String message;
  final bool requiresPayment;
  final SubscriptionPayment? payment;
  final Subscription? subscription;

  SubscriptionPurchaseResult({
    this.message = "",
    this.requiresPayment = false,
    this.payment,
    this.subscription,
  });

  factory SubscriptionPurchaseResult.fromJson(Map<String, dynamic> json) {
    final data = json[ApiParams.data] is Map<String, dynamic>
        ? json[ApiParams.data] as Map<String, dynamic>
        : <String, dynamic>{};
    final payment = data[ApiParams.payment];
    return SubscriptionPurchaseResult(
      message: JsonParse.asString(json[ApiParams.message]) ?? "",
      requiresPayment: JsonParse.asBoolOr(data[ApiParams.requiresPayment]),
      payment: payment is Map<String, dynamic>
          ? SubscriptionPayment.fromJson(payment)
          : null,
      subscription: Subscription.fromJsonOrNull(data[ApiParams.subscription]),
    );
  }
}

/// `data` of `GET /driver/subscription/history`.
class SubscriptionHistoryData {
  final List<Subscription> subscriptions;
  final Pagination? pagination;

  SubscriptionHistoryData({this.subscriptions = const [], this.pagination});

  factory SubscriptionHistoryData.fromJson(Map<String, dynamic> json) {
    final pagination = json[ApiParams.pagination];
    return SubscriptionHistoryData(
      subscriptions: [
        for (final item in json[ApiParams.subscriptions] as List? ?? [])
          if (item is Map<String, dynamic>) Subscription.fromJson(item),
      ],
      pagination: pagination is Map<String, dynamic>
          ? Pagination.fromJson(pagination)
          : null,
    );
  }
}
