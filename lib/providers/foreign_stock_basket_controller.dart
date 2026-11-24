import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/items_model.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart';
import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/basket_fill.dart';
import 'package:torn_pda/models/travel/basket_trip.dart';
import 'package:torn_pda/models/travel/basket_usage.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/models/travel/trip_profit.dart';
import 'package:torn_pda/providers/foreign_stock_forecast_controller.dart';
import 'package:torn_pda/providers/territory_map_usage.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

typedef BasketCapacity = ({int? shop, int manual});

typedef BasketLine = ({BasketStock stock, int quantity, int profit, ItemForecast? forecast});

// Not timed: flight unknown, no forecasts
typedef BasketView = ({List<BasketLine> lines, Map<int, int> notOnSale, BasketTrip trip, bool timed});

class ForeignStockBasketController extends ChangeNotifier {
  ForeignStockBasketController({
    required ForeignStockForecastController forecasts,
    required bool Function() tourismDay,
    void Function(String feature) count = countMapUse,
  }) : _forecasts = forecasts,
       _tourismDay = tourismDay,
       _count = count;

  final ForeignStockForecastController _forecasts;
  final bool Function() _tourismDay;
  final void Function(String feature) _count;

  final _baskets = <String, Basket>{};
  BasketCapacity _capacity = (shop: null, manual: 1);
  bool _disposed = false;

  Basket? basket(String countryCode) => _baskets[countryCode];

  // Newest first
  List<String> get countries =>
      _baskets.keys.toList()..sort((a, b) => _baskets[b]!.savedAt.compareTo(_baskets[a]!.savedAt));

  int get itemCount => _baskets.values.fold(0, (sum, basket) => sum + basket.items.length);

  // Without Tourism Day
  int get baseCapacity => _capacity.shop ?? _capacity.manual;

  int get capacity => baseCapacity * (_tourismDay() ? 2 : 1);

  // Manual wins until the next shop read
  Future<void> setCapacity(int manual) async {
    _capacity = (shop: null, manual: manual);
    _changed();
    await Prefs().setStockCapacity(manual);
    // Shop writes it again on landing
    await Prefs().setForeignStocksShopCapacity(0);
  }

  Future<void> load() async {
    _capacity = (shop: await Prefs().getForeignStocksShopCapacity(), manual: await Prefs().getStockCapacity());
    final saved = await Prefs().getForeignStocksBaskets();
    _baskets
      ..clear()
      ..addAll(saved);
    _changed();
  }

  // Room left by default, at least one
  Future<void> add(String countryCode, int itemId, {int? quantity, int? alternativeId, ItemType? type, DateTime? now}) {
    final basket = _baskets[countryCode];
    if (basket?.items.containsKey(itemId) != true) _count(basketAddFeature(type));
    final alternatives = {...?basket?.alternatives}..remove(itemId);
    if (alternativeId != null) alternatives[itemId] = alternativeId;
    final units = quantity ?? max(1, capacity - (basket?.units ?? 0));
    return _save(countryCode, {...?basket?.items, itemId: units}, alternatives, now);
  }

  // Zero takes the item out
  Future<void> setQuantity(String countryCode, int itemId, int quantity, {DateTime? now}) {
    final basket = _baskets[countryCode];
    if (basket == null || !basket.items.containsKey(itemId)) return Future.value();
    return _save(countryCode, {...basket.items, itemId: quantity}, basket.alternatives, now);
  }

  Future<void> clear(String countryCode) async {
    if (_baskets.remove(countryCode) == null) return;
    _changed();
    await Prefs().setForeignStocksBaskets(Map.of(_baskets));
  }

  // Same quantities, saved for a new trip
  Future<void> repeat(String countryCode, {DateTime? now}) {
    final basket = _baskets[countryCode];
    if (basket == null) return Future.value();
    return _save(countryCode, basket.items, basket.alternatives, now);
  }

  // Leaving from the app with this basket
  void countTrip(String countryCode, {required int? profit}) {
    if (!_baskets.containsKey(countryCode)) return;
    _count(basketTripFeature);
    if (profit != null) _count(basketProfitFeature(profit));
  }

  // False if any history failed to load
  Future<bool> loadForecasts(String countryCode, Iterable<BasketStock> stocks, {bool retry = true}) async {
    final items = _baskets[countryCode]?.items ?? const {};
    final codeNames = [
      for (final stock in stocks)
        if (items.containsKey(stock.itemId)) stock.codeName,
    ];
    await Future.wait(codeNames.map((codeName) => _forecasts.load(codeName, retry: retry)));
    return codeNames.every(
      (codeName) => switch (_forecasts.status(codeName)) {
        StockHistoryStatus.ready || StockHistoryStatus.missing => true,
        _ => false,
      },
    );
  }

  // False if a read failed
  Future<bool> fill(
    String countryCode,
    Iterable<BasketStock> stocks, {
    required BasketFlight flight,
    required int feePercent,
    required OwnProfileExtended? profile,
    DateTime? now,
  }) async {
    if (!await loadForecasts(countryCode, stocks)) return false;
    final basket = _baskets[countryCode];
    final country = CountryHelper.fromCode(countryCode);
    if (basket == null || country == null) return true;
    final time = now ?? DateTime.now();
    final lines = _lines(basket, stocks, _arrival(country, flight, time), time, feePercent);
    // Not on sale: kept as is
    final kept = _notOnSale(basket, lines);
    final keptUnits = kept.values.fold(0, (sum, quantity) => sum + quantity);

    final result = fillBasket(
      _items(lines).map((line) => fillOption(line.item, feePercent: feePercent)),
      capacity: max(0, capacity - keptUnits),
      money: profile?.moneyOnHand,
    );
    await _save(countryCode, {...kept, ...result.quantities}, basket.alternatives, time);
    return true;
  }

  BasketView? view(
    String countryCode,
    Iterable<BasketStock> stocks, {
    required BasketFlight? flight,
    required int feePercent,
    TravelLimit? limit,
    DateTime? now,
  }) {
    final basket = _baskets[countryCode];
    final country = CountryHelper.fromCode(countryCode);
    if (basket == null || country == null) return null;
    final time = now ?? DateTime.now();
    final arrival = flight == null ? null : _arrival(country, flight, time);
    final lines = _lines(basket, stocks, arrival, time, feePercent);
    final notOnSale = _notOnSale(basket, lines);
    final trip = basketTrip(
      _items(lines),
      feePercent: feePercent,
      now: time,
      arrival: arrival ?? time,
      country: country,
      // Trip in progress: back with its ticket
      ticket: flight == null
          ? TravelTicket.private
          : (country == flight.traveling ? flight.flightTicket : flight.ticket),
      reductionPercent: flight?.reductionPercent ?? 0,
      limit: limit,
      notOnSale: notOnSale.values.fold(0, (sum, quantity) => sum + quantity),
    );
    return (lines: lines, notOnSale: notOnSale, trip: trip, timed: flight != null);
  }

  Map<int, BasketItem> itemsAt(
    String countryCode,
    Iterable<BasketStock> stocks, {
    required DateTime arrival,
    DateTime? now,
  }) {
    final basket = _baskets[countryCode];
    if (basket == null) return const {};
    return {
      for (final line in _items(_lines(basket, stocks, arrival, now ?? DateTime.now(), 0))) line.item.itemId: line.item,
    };
  }

  Map<int, int> _notOnSale(Basket basket, List<BasketLine> lines) =>
      {...basket.items}..removeWhere((itemId, _) => lines.any((line) => line.stock.itemId == itemId));

  List<({BasketItem item, int quantity})> _items(List<BasketLine> lines) => [
    for (final line in lines)
      (
        item: (
          itemId: line.stock.itemId,
          cost: line.stock.cost,
          marketValue: line.stock.marketValue,
          forecast: line.forecast,
        ),
        quantity: line.quantity,
      ),
  ];

  List<BasketLine> _lines(Basket basket, Iterable<BasketStock> stocks, DateTime? arrival, DateTime now, int fee) {
    return [
      for (final stock in stocks)
        if (basket.items[stock.itemId] case final quantity?)
          (
            stock: stock,
            quantity: quantity,
            profit: quantity * unitProfit(marketValue: stock.marketValue, cost: stock.cost, feePercent: fee),
            forecast: arrival == null
                ? null
                : _forecasts.forecast(
                    stock.codeName,
                    quantity: stock.quantity,
                    quantityAt: stock.quantityAt,
                    arrival: arrival,
                    now: now,
                  ),
          ),
    ];
  }

  DateTime _arrival(CountryName country, BasketFlight flight, DateTime now) {
    final trip = countryArrival(
      country: country,
      traveling: flight.traveling,
      landsAt: flight.landsAt,
      ticket: flight.ticket,
      flightTicket: flight.flightTicket,
      reductionPercent: flight.reductionPercent,
      now: now,
    );
    // Already there: buying now
    return trip.landed && trip.leg == TripLeg.toThisCountry ? now : trip.arrival;
  }

  Future<void> _save(String countryCode, Map<int, int> items, Map<int, int> alternatives, DateTime? now) async {
    final basket = Basket(
      countryCode: countryCode,
      items: items,
      alternatives: alternatives,
      savedAt: now ?? DateTime.now(),
    );
    if (basket.items.isEmpty) {
      _baskets.remove(countryCode);
    } else {
      _baskets[countryCode] = basket;
    }
    _changed();
    await Prefs().setForeignStocksBaskets(Map.of(_baskets));
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
