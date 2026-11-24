// To parse this JSON data, do
//
//     final foreignStockOutModel = foreignStockOutModelFromJson(jsonString);

import 'dart:convert';

import 'package:torn_pda/models/chaining/bars_model.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/shop_capacity.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

ForeignStockOutModel foreignStockOutModelFromJson(String str) => ForeignStockOutModel.fromJson(json.decode(str));

String foreignStockOutModelToJson(ForeignStockOutModel data) => json.encode(data.toJson());

class ForeignStockOutModel {
  String client;
  String version;
  String authorName;
  int authorId;
  String country;
  List<ForeignStockOutItem> items;
  ShopCarrying? carrying;

  ForeignStockOutModel({
    required this.client,
    required this.version,
    required this.authorName,
    required this.authorId,
    required this.country,
    required this.items,
    this.carrying,
  });

  factory ForeignStockOutModel.fromJson(Map<String, dynamic> json) => ForeignStockOutModel(
        client: json["client"],
        version: json["version"],
        authorName: json["author_name"],
        authorId: json["author_id"],
        country: json["country"],
        items: List<ForeignStockOutItem>.from(json["items"].map((x) => ForeignStockOutItem.fromJson(x))),
      );

  Map<String, dynamic> toJson() => {
        "client": client,
        "version": version,
        "author_name": authorName,
        "author_id": authorId,
        "country": country,
        "items": _itemsJson(),
      };

  // Stocks worker body, format 2
  Map<String, dynamic> toVisitJson({
    Travel? travel,
    int? statusTime,
    required int now,
    double reductionPercent = 0,
  }) {
    final shop = CountryHelper.fromCode(country);
    final arrived = travel?.timestamp ?? 0;
    final departed = travel?.departed ?? 0;
    // Older status may be another trip
    final roundTrip = shop == null
        ? 0
        : TravelTimes.travelTimeMinutesOneWay(
                countryCode: shop,
                ticket: TravelTicket.business,
                reductionPercent: reductionPercent,
              ) *
              2 *
              60;
    final freshStatus = statusTime != null && now - statusTime < roundTrip;
    // Worker rejects anything outside these
    final landedHere = freshStatus &&
        CountryHelper.fromName(travel?.destination) == shop &&
        departed > 0 &&
        arrived > departed &&
        arrived - departed <= 6 * 3600 &&
        arrived <= now &&
        now - arrived <= 30 * 86400;
    final carried = carrying?.carried ?? -1;
    final capacity = carrying?.capacity ?? 0;
    return {
      "format": 2,
      "country": country,
      "items": items.map((x) => x.toVisitJson()).toList(),
      "version": version,
      if (landedHere) ...{"arrived": arrived, "departed": departed},
      if (carried >= 0 && carried <= capacity && capacity > 0 && capacity <= 1000)
        ...{"carried": carried, "capacity": capacity},
    };
  }

  List<dynamic> _itemsJson() => List<dynamic>.from(items.map((x) => x.toJson()));
}

class ForeignStockOutItem {
  int id;
  int quantity;
  int cost;
  String? name;
  String? type;

  ForeignStockOutItem({
    required this.id,
    required this.quantity,
    required this.cost,
    this.name,
    this.type,
  });

  factory ForeignStockOutItem.fromJson(Map<String, dynamic> json) => ForeignStockOutItem(
        id: json["id"],
        quantity: json["quantity"],
        cost: json["cost"],
      );

  Map<String, dynamic> toJson() => {
        "id": id,
        "quantity": quantity,
        "cost": cost,
      };

  Map<String, dynamic> toVisitJson() => {
        ...toJson(),
        if (name != null) "name": name,
        if (type != null) "type": type,
      };
}
