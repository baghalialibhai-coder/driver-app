import 'package:e_taxi/commons/models/pagination_model.dart';

class WalletTransactionModel {
  bool? success;
  Data? data;

  WalletTransactionModel({this.success, this.data});

  WalletTransactionModel copyWith({bool? success, Data? data}) =>
      WalletTransactionModel(
        success: success ?? this.success,
        data: data ?? this.data,
      );

  factory WalletTransactionModel.fromJson(Map<String, dynamic> json) =>
      WalletTransactionModel(
        success: json["success"],
        data: json["data"] == null ? null : Data.fromJson(json["data"]),
      );

  Map<String, dynamic> toJson() => {"success": success, "data": data?.toJson()};
}

class Data {
  Filters? filters;
  List<DataTransaction>? transactions;
  Pagination? pagination;

  Data({this.filters, this.transactions, this.pagination});

  Data copyWith({
    Filters? filters,
    List<DataTransaction>? transactions,
    Pagination? pagination,
  }) => Data(
    filters: filters ?? this.filters,
    transactions: transactions ?? this.transactions,
    pagination: pagination ?? this.pagination,
  );

  factory Data.fromJson(Map<String, dynamic> json) => Data(
    filters: json["filters"] == null ? null : Filters.fromJson(json["filters"]),
    transactions: json["transactions"] == null
        ? []
        : List<DataTransaction>.from(
            json["transactions"]!.map((x) => DataTransaction.fromJson(x)),
          ),
    pagination: json["pagination"] == null
        ? null
        : Pagination.fromJson(json["pagination"]),
  );

  Map<String, dynamic> toJson() => {
    "filters": filters?.toJson(),
    "transactions": transactions == null
        ? []
        : List<dynamic>.from(transactions!.map((x) => x.toJson())),
    "pagination": pagination?.toJson(),
  };
}

class Filters {
  String? date;
  String? transactionType;
  String? amount;

  Filters({this.date, this.transactionType, this.amount});

  Filters copyWith({String? date, String? transactionType, String? amount}) =>
      Filters(
        date: date ?? this.date,
        transactionType: transactionType ?? this.transactionType,
        amount: amount ?? this.amount,
      );

  factory Filters.fromJson(Map<String, dynamic> json) => Filters(
    date: json["date"],
    transactionType: json["transaction_type"],
    amount: json["amount"],
  );

  Map<String, dynamic> toJson() => {
    "date": date,
    "transaction_type": transactionType,
    "amount": amount,
  };
}


class DataTransaction {
  String? date;
  String? dailyTotal;
  List<TransactionTransaction>? transactions;

  DataTransaction({this.date, this.dailyTotal, this.transactions});

  DataTransaction copyWith({
    String? date,
    String? dailyTotal,
    List<TransactionTransaction>? transactions,
  }) => DataTransaction(
    date: date ?? this.date,
    dailyTotal: dailyTotal ?? this.dailyTotal,
    transactions: transactions ?? this.transactions,
  );


  double get computedDailyTotal {
    final txs = transactions ?? [];
    if (txs.isEmpty) {
      return _parseAmount(dailyTotal);
    }
    double sum = 0;
    for (final t in txs) {
      final raw = '${t.amount ?? 0}'.trim();
      final amt = _parseAmount(raw);
      final alreadySigned = raw.startsWith('-');
      if (alreadySigned) {
        sum += amt;
      } else if (t.isPositive == 1) {
        sum += amt.abs();
      } else {
        sum -= amt.abs();
      }
    }
    return sum;
  }

  String get displayDailyTotal => computedDailyTotal.toStringAsFixed(2);

  static double _parseAmount(String? value) {
    if (value == null || value.trim().isEmpty) return 0;
    final cleaned = value.replaceAll(RegExp(r'[^0-9.\-]'), '');
    return double.tryParse(cleaned) ?? 0;
  }

  factory DataTransaction.fromJson(Map<String, dynamic> json) =>
      DataTransaction(
        date: json["date"]?.toString(),
        dailyTotal: (json["daily_total"] ??
                json["daily_total_amount"] ??
                json["day_total"] ??
                json["total_amount"])
            ?.toString(),
        transactions: json["transactions"] == null
            ? []
            : List<TransactionTransaction>.from(
                json["transactions"]!.map(
                  (x) => TransactionTransaction.fromJson(x),
                ),
              ),
      );

  Map<String, dynamic> toJson() => {
    "date": date,
    "daily_total": dailyTotal,
    "transactions": transactions == null
        ? []
        : List<dynamic>.from(transactions!.map((x) => x.toJson())),
  };
}

class TransactionTransaction {
  int? id;
  String? type;
  String? description;
  String? time;
  String? amount;
  String? currency;
  int? isPositive;
  String? createdAt;

  TransactionTransaction({
    this.id,
    this.type,
    this.description,
    this.time,
    this.amount,
    this.currency,
    this.isPositive,
    this.createdAt,
  });

  TransactionTransaction copyWith({
    int? id,
    String? type,
    String? description,
    String? time,
    String? amount,
    String? currency,
    int? isPositive,
    String? createdAt,
  }) => TransactionTransaction(
    id: id ?? this.id,
    type: type ?? this.type,
    description: description ?? this.description,
    time: time ?? this.time,
    amount: amount ?? this.amount,
    currency: currency ?? this.currency,
    isPositive: isPositive ?? this.isPositive,
    createdAt: createdAt ?? this.createdAt,
  );

  factory TransactionTransaction.fromJson(Map<String, dynamic> json) =>
      TransactionTransaction(
        id: json["id"],
        type: json["type"]?.toString(),
        description: json["description"],
        time: json["time"],
        amount: json["amount"]?.toString(),
        currency: json["currency"],
        isPositive: json["is_positive"],
        createdAt: json["created_at"],
      );

  Map<String, dynamic> toJson() => {
    "id": id,
    "type": type,
    "description": description,
    "time": time,
    "amount": amount,
    "currency": currency,
    "is_positive": isPositive,
    "created_at": createdAt,
  };
}
