import 'package:torn_pda/models/items_model.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

typedef BasketItem = ({int itemId, int cost, int? marketValue, ItemForecast? forecast});

typedef BasketStock = ({int itemId, String codeName, int cost, int? marketValue, int quantity, int quantityAt});

// flightTicket only for the way back
typedef BasketFlight = ({
  CountryName traveling,
  DateTime landsAt,
  TravelTicket ticket,
  TravelTicket flightTicket,
  double reductionPercent,
});

List<BasketStock> basketStocks(ForeignStockInModel model, ItemsModel? items, String countryCode) => [
  for (final stock in model.countries?[countryCode]?.stocks ?? <ForeignStock>[])
    if (stock.id != null && stock.cost != null)
      (
        itemId: stock.id!,
        codeName: stockCodeName(stock),
        cost: stock.cost!,
        marketValue: items?.items?['${stock.id}']?.marketValue,
        quantity: stock.quantity ?? 0,
        quantityAt: stock.timestamp ?? 0,
      ),
];

BasketFlight? basketFlight(Travel? travel, {required TravelTicket? ticket, required double reductionPercent}) {
  final timestamp = travel?.timestamp;
  if (timestamp == null) return null;
  final traveling = CountryHelper.fromName(travel!.destination);
  final usual = ticket ?? TravelTicket.private;
  return (
    traveling: traveling,
    landsAt: DateTime.fromMillisecondsSinceEpoch(timestamp * 1000),
    ticket: usual,
    flightTicket: traveling == CountryName.TORN ? usual : returnTicket(travel, ticket),
    reductionPercent: reductionPercent,
  );
}

class Basket {
  Basket({
    required this.countryCode,
    required Map<int, int> items,
    Map<int, int> alternatives = const {},
    required this.savedAt,
  }) : items = Map.unmodifiable({
         for (final entry in items.entries)
           if (entry.value > 0) entry.key: entry.value,
       }),
       alternatives = Map.unmodifiable({
         for (final entry in alternatives.entries)
           if ((items[entry.key] ?? 0) > 0) entry.key: entry.value,
       });

  final String countryCode;
  // Item id to quantity
  final Map<int, int> items;
  // Item id to the one bought instead
  final Map<int, int> alternatives;
  final DateTime savedAt;

  int get units => items.values.fold(0, (sum, quantity) => sum + quantity);

  factory Basket.fromJson(Map<String, dynamic> json) => Basket(
    countryCode: json["countryCode"],
    items: _idMap(json["items"]),
    alternatives: _idMap(json["alternatives"]),
    savedAt: DateTime.fromMillisecondsSinceEpoch(json["savedAt"]),
  );

  Map<String, dynamic> toJson() => {
    "countryCode": countryCode,
    "items": {for (final entry in items.entries) "${entry.key}": entry.value},
    "alternatives": {for (final entry in alternatives.entries) "${entry.key}": entry.value},
    "savedAt": savedAt.millisecondsSinceEpoch,
  };
}

Map<int, int> _idMap(Object? json) => {
  for (final entry in (json as Map? ?? const {}).entries)
    if (int.tryParse(entry.key.toString()) case final id? when entry.value is int) id: entry.value as int,
};
