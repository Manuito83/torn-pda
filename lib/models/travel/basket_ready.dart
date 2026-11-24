import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/basket_trip.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/travel_window.dart';

enum BasketReadiness { ready, partial, notReady }

typedef NextTrip = ({DateTime leaveAt, DateTime arrival});

typedef BasketReady = ({
  String countryCode,
  BasketReadiness readiness,
  DateTime leaveAt,
  DateTime arrival,
  BasketTrip trip,
});

typedef ReadySummary = ({int ready, int partial});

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
}) {
  final country = CountryHelper.fromCode(basket.countryCode);
  if (country == null || basket.items.isEmpty) return null;
  final (:leaveAt, :arrival) = nextBasketTrip(country, flight, now: now);

  final lines = <({BasketItem item, int quantity})>[];
  var covered = 0;
  var someArrive = false;
  for (final MapEntry(key: itemId, value: quantity) in basket.items.entries) {
    final item = items[itemId];
    if (item == null) continue;
    lines.add((item: item, quantity: quantity));
    final units = item.forecast?.arrival?.units;
    if (units == null) continue;
    if (units >= quantity) covered++;
    if (units > 0) someArrive = true;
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
    readiness: covered == basket.items.length
        ? BasketReadiness.ready
        : (someArrive ? BasketReadiness.partial : BasketReadiness.notReady),
    leaveAt: leaveAt,
    arrival: arrival,
    trip: trip,
  );
}

ReadySummary readySummary(Iterable<BasketReady> baskets) {
  return (
    ready: baskets.where((basket) => basket.readiness == BasketReadiness.ready).length,
    partial: baskets.where((basket) => basket.readiness == BasketReadiness.partial).length,
  );
}
