import 'package:e_taxi/core/api/api.dart';
import 'package:e_taxi/core/constants/api_constants.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/utils/api_params.dart';

import 'package:e_taxi/features/wallet/models/bank_details_model.dart';
import 'package:e_taxi/features/wallet/models/driver_transaction_model.dart';
import 'package:e_taxi/features/wallet/models/earning_cancel_model.dart';
import 'package:e_taxi/features/wallet/models/earning_details_model.dart';
import 'package:e_taxi/features/wallet/models/earning_overview_model.dart';
import 'package:e_taxi/features/wallet/models/earning_refund_model.dart';
import 'package:e_taxi/features/wallet/models/earning_transaction_mode.dart';
import 'package:e_taxi/features/wallet/models/wallet_transaction_details_model.dart';
import 'package:e_taxi/features/wallet/models/wallet_transaction_model.dart';

class WalletService {
  static Future addBankDetails({
    required String name,
    required String accNumber,
    required String ifscCode,
    required String bank,
  }) => Api().postJson(
    ApiConstants.addBankAccount,
    bodyData: {
      "account_holder_name": name,
      "account_number": accNumber,
      "ifsc_code": ifscCode,
      "bank_name": bank,
    },
  );

  static Future<BankDetailsModel> getBankDetails() async =>
      BankDetailsModel.fromJson(await Api().getJson(ApiConstants.showBank));

  static Future addUpiId({required String upiId}) =>
      Api().postJson(ApiConstants.addUpiId, bodyData: {"upi_id": upiId});

  static Future<EarningTransactionModel> getWalletTransaction() async =>
      EarningTransactionModel.fromJson(
        await Api().getJson(ApiConstants.walletOverView),
      );

  static Future withDrawMoney({
    required String amount,
    required String accountId,
  }) => Api().postJson(
    ApiConstants.withDrawMoney,
    bodyData: {"amount": amount, "account_id": accountId},
  );

  static Future<DriverTransactionModel> getEarningTransactionList({
    required Map<String, dynamic> query,
  }) async => DriverTransactionModel.fromJson(
    await Api().getJson(
      ApiConstants.getEarningTransactionList,
      queryData: query,
    ),
  );

  static Future<EarningOverViewModel> getEarningOverViewData(
    Map<String, dynamic> query,
  ) async => EarningOverViewModel.fromJson(
    await Api().getJson(ApiConstants.earningOverview, queryData: query),
  );

  static Future<WalletTransactionModel> getWalletTransactionList(
    Map<String, dynamic> query,
  ) async => WalletTransactionModel.fromJson(
    await Api().getJson(
      ApiConstants.getWalletTransactionList,
      queryData: query,
    ),
  );

  static Future<WalletTransactionDetailsModel> getWalletTransactionDetils({
    required String transactionId,
  }) async => WalletTransactionDetailsModel.fromJson(
    await Api().getJson(
      ApiConstants.getWalletTransactionDetails,
      queryData: {ApiParams.transactionId: transactionId},
    ),
  );

  static Future earningReportIssue({
    required String bookingId,
    required String disputeReason,
    String msg = "",
    required List<String> imageList,
    required String transactionId,
  }) => Api().multiPartJson(
    ApiConstants.tripSupportTicket,
    imageList,
    fieldName: "attachments[]",
    mapBodyData: {
      "message": msg,
      "subject": disputeReason,
      ApiParams.bookingId: bookingId,
      "category": "after_ride",
      "transection_id": transactionId,
    },
  );

  static Future<EarningDetailsModel> getEarningDetailsData({
    required String bookingCode,
  }) async => EarningDetailsModel.fromJson(
    await Api().getJson(
      ApiConstants.earningDetails,
      queryData: {"booking_code": bookingCode},
    ),
  );

  static Future<EarningcancelModel> getEarningFailerData({
    required String transactionId,
  }) async => EarningcancelModel.fromJson(
    await Api().getJson(
      ApiConstants.earningCancelDetails,
      queryData: {ApiParams.transactionId: transactionId},
    ),
  );

  static Future<EarningRefundModel> getEarningRefundData({
    required String transactionId,
  }) async => EarningRefundModel.fromJson(
    await Api().getJson(
      ApiConstants.earningRefundApprove,
      queryData: {ApiParams.transactionId: transactionId},
    ),
  );

  static Future addMoneyWallet({
    required String paymentMethod,
    required String amount,
  }) => Api().postJson(
    ApiConstants.addMoneyWallet,
    bodyData: {
      ApiParams.paymentMethod: paymentMethod,
      "amount": amount,
      "currency": Constants().currency,
    },
  );
}
