/// `data` of the place search API (`user/places/autocomplete`).
class AddressPlaceModel {
  List<Prediction>? predictions;

  AddressPlaceModel({this.predictions});

  factory AddressPlaceModel.fromJson(Map<String, dynamic> json) =>
      AddressPlaceModel(
        predictions: json["predictions"] is List
            ? List<Prediction>.from(
                (json["predictions"] as List).map(
                  (x) => Prediction.fromJson(Map<String, dynamic>.from(x)),
                ),
              )
            : [],
      );
}

class Prediction {
  String? placeId;

  /// Place name, e.g. "Iscon Cross Road".
  String title;

  /// Full address, e.g. "Iscon Cross Road, Ramdev Nagar, Ahmedabad, ...".
  String? description;

  Prediction({this.placeId, this.title = "", this.description});

  factory Prediction.fromJson(Map<String, dynamic> json) => Prediction(
    placeId: json["place_id"],
    title: "${json["title"] ?? ""}",
    description: json["description"],
  );
}
