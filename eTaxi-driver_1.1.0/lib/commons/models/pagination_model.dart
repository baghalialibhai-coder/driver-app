import 'package:e_taxi/utils/json_parse.dart';

/// Pagination block shared by every paginated list endpoint. Endpoints send
/// different subsets of these fields (`has_more` vs `from`/`to`), so all are
/// optional.
class Pagination {
  int? currentPage;
  int? perPage;
  int? total;
  int? lastPage;
  int? from;
  int? to;
  bool? hasMore;

  Pagination({
    this.currentPage,
    this.perPage,
    this.total,
    this.lastPage,
    this.from,
    this.to,
    this.hasMore,
  });

  Pagination copyWith({
    int? currentPage,
    int? perPage,
    int? total,
    int? lastPage,
    int? from,
    int? to,
    bool? hasMore,
  }) => Pagination(
    currentPage: currentPage ?? this.currentPage,
    perPage: perPage ?? this.perPage,
    total: total ?? this.total,
    lastPage: lastPage ?? this.lastPage,
    from: from ?? this.from,
    to: to ?? this.to,
    hasMore: hasMore ?? this.hasMore,
  );

  factory Pagination.fromJson(Map<String, dynamic> json) => Pagination(
    currentPage: JsonParse.asInt(json["current_page"]),
    perPage: JsonParse.asInt(json["per_page"]),
    total: JsonParse.asInt(json["total"]),
    lastPage: JsonParse.asInt(json["last_page"]),
    from: JsonParse.asInt(json["from"]),
    to: JsonParse.asInt(json["to"]),
    hasMore: JsonParse.asBool(json["has_more"]),
  );

  Map<String, dynamic> toJson() => {
    "current_page": currentPage,
    "per_page": perPage,
    "total": total,
    "last_page": lastPage,
    "from": from,
    "to": to,
    "has_more": hasMore,
  };
}
