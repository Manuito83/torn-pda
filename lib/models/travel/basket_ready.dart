import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/basket_trip.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/models/travel/trip_profit.dart';

enum BasketReadiness { ready, partial, notReady }

typedef NextTrip = ({DateTime leaveAt, DateTime arrival});

typedef ReadyLine = ({int itemId, int quantity, int profit, ItemForecast? forecast});

// Short null: no line forecast
typedef BasketHere = ({BasketReadiness readiness, int? short, List<ReadyLine> lines, BasketTrip trip});

typedef BasketReady = ({
  String countryCode,
  BasketReadiness readiness,
  DateTime leaveAt,
  DateTime arrival,
  BasketTrip trip,
  List<ReadyLine> lines,
  BasketHere? here,
});

// Now when here, else next trip
BasketReadiness effectiveReadiness(BasketReady basket) => basket.here?.readiness ?? basket.readiness;

BasketReadiness readinessOf(Iterable<({int quantity, int? units})> lines, {required int total}) {
  final covered = lines.where((line) => line.units != null && line.units! >= line.quantity).length;
  if (covered == total) return BasketReadiness.ready;
  return lines.any((line) => (line.units ?? 0) > 0) ? BasketReadiness.partial : BasketReadiness.notReady;
}

// Landed in the country of the basket
bool isHere(CountryName country, BasketFlight flight, DateTime now) =>
    flight.traveling == country && !flight.landsAt.isAfter(now);

BasketHere basketHere(Basket basket, List<ReadyLine> lines, BasketTrip trip) {
  var short = trip.notOnSale;
  var unknown = false;
  for (final line in lines) {
    final stock = line.forecast?.stock;
    if (stock == null) {
      unknown = true;
    } else if (stock < line.quantity) {
      short += line.quantity - stock;
    }
  }
  return (
    readiness: readinessOf([
      for (final line in lines) (quantity: line.quantity, units: line.forecast?.stock),
    ], total: basket.items.length),
    short: short == 0 && unknown ? null : short,
    lines: lines,
    trip: trip,
  );
}

String leaveInText(DateTime leaveAt, DateTime now) {
  final left = leaveAt.difference(now);
  if (left.inMinutes < 1) return 'Leave now';
  final minutes = left.inMinutes.remainder(60);
  return left.inHours == 0 ? 'Leave in ${minutes}m' : 'Leave in ${left.inHours}h ${minutes}m';
}

typedef ReadySummary = ({int ready, int partial, int buyNow});

/// Next departure once this trip ends
NextTrip nextBasketTrip(CountryName country, BasketFlight flight, {required DateTime now}) {
  // Torn is zero minutes away: landing home
  final home = countryArrival(
    country: CountryName.TORN,
    traveling: flight.traveling,
    landsAt: flight.landsAt,
    ticket: flight.ticket,
    flightTicket: flight.flightTicket,
    reductionPercent: flight.reductionPercent,
    now: now,
  ).arrival;
  final trip = countryArrival(
    country: country,
    traveling: CountryName.TORN,
    landsAt: home,
    ticket: flight.ticket,
    reductionPercent: flight.reductionPercent,
    now: now,
  );
  return (leaveAt: home, arrival: trip.arrival);
}

/// [items] forecast for the [nextBasketTrip] arrival
BasketReady? basketReady(
  Basket basket,
  Map<int, BasketItem> items, {
  required BasketFlight flight,
  required int feePercent,
  required DateTime now,
  TravelLimit? limit,
  BasketHere? here,
}) {
  final country = CountryHelper.fromCode(basket.countryCode);
  if (country == null || basket.items.isEmpty) return null;
  final (:leaveAt, :arrival) = nextBasketTrip(country, flight, now: now);

  final lines = <({BasketItem item, int quantity})>[];
  for (final MapEntry(key: itemId, value: quantity) in basket.items.entries) {
    final item = items[itemId];
    if (item != null) lines.add((item: item, quantity: quantity));
  }

  final onSale = lines.fold(0, (sum, line) => sum + line.quantity);
  final trip = basketTrip(
    lines,
    feePercent: feePercent,
    now: now,
    arrival: arrival,
    country: country,
    ticket: flight.ticket,
    reductionPercent: flight.reductionPercent,
    limit: limit,
    notOnSale: basket.units - onSale,
  );
  return (
    countryCode: basket.countryCode,
    readiness: readinessOf([
      for (final (:item, :quantity) in lines) (quantity: quantity, units: item.forecast?.arrival?.units),
    ], total: basket.items.length),
    leaveAt: leaveAt,
    arrival: arrival,
    trip: trip,
    lines: [
      for (final (:item, :quantity) in lines)
        (
          itemId: item.itemId,
          quantity: quantity,
          profit: quantity * unitProfit(marketValue: item.marketValue, cost: item.cost, feePercent: feePercent),
          forecast: item.forecast,
        ),
    ],
    here: here,
  );
}

ReadySummary readySummary(Iterable<BasketReady> baskets) {
  return (
    ready: baskets.where((basket) => effectiveReadiness(basket) == BasketReadiness.ready).length,
    partial: baskets.where((basket) => effectiveReadiness(basket) == BasketReadiness.partial).length,
    buyNow: baskets.where((basket) => basket.here?.readiness == BasketReadiness.ready).length,
  );
}
