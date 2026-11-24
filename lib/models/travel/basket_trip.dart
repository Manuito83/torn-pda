import 'dart:math';

import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/models/travel/trip_profit.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

typedef BasketTrip = ({
  int units,
  int cost,
  int profit,
  int notOnSale,
  ({DateTime from, DateTime to, int confidence})? wait,
  bool waitUnknown,
  ({DateTime from, DateTime to}) back,
  DateTime? lastDeparture,
  bool late,
});

BasketTrip basketTrip(
  Iterable<({BasketItem item, int quantity})> lines, {
  required int feePercent,
  required DateTime now,
  required DateTime arrival,
  required CountryName country,
  required TravelTicket ticket,
  double reductionPercent = 0,
  TravelLimit? limit,
  int notOnSale = 0,
}) {
  var units = notOnSale;
  var cost = 0;
  var profit = 0;
  DateTime? waitFrom;
  DateTime? waitTo;
  var confidence = 100;
  var waitUnknown = false;

  for (final (:item, :quantity) in lines) {
    if (quantity <= 0) continue;
    units += quantity;
    cost += quantity * item.cost;
    profit += quantity * unitProfit(marketValue: item.marketValue, cost: item.cost, feePercent: feePercent);

    final forecast = item.forecast;
    if (forecast == null) continue;
    final (:unknown, :window) = restockWait(forecast, now: now, arrival: arrival);
    if (unknown) {
      waitUnknown = true;
      continue;
    }
    if (window == null) continue;
    // Wait for the latest of them
    if (waitFrom == null || window.from.isAfter(waitFrom)) waitFrom = window.from;
    if (waitTo == null || window.to.isAfter(waitTo)) waitTo = window.to;
    confidence = min(confidence, forecast.restock.confidence);
  }

  final wait = waitFrom == null ? null : (from: waitFrom, to: waitTo!, confidence: confidence);
  // Already landed: leave from now
  final start = arrival.isAfter(now) ? arrival : now;
  final leaveFrom = wait == null || wait.from.isBefore(start) ? start : wait.from;
  final leaveTo = wait == null || wait.to.isBefore(start) ? start : wait.to;
  final flightBack = Duration(
    minutes: TravelTimes.travelTimeMinutesOneWay(
      countryCode: country,
      ticket: ticket,
      reductionPercent: reductionPercent,
    ),
  );
  final lastDeparture = limit == null
      ? null
      : lastDepartureFrom(country: country, limit: limit.at, ticket: ticket, reductionPercent: reductionPercent);

  return (
    units: units,
    cost: cost,
    profit: profit,
    notOnSale: notOnSale,
    wait: wait,
    waitUnknown: waitUnknown,
    back: (from: leaveFrom.add(flightBack), to: leaveTo.add(flightBack)),
    lastDeparture: lastDeparture,
    late: lastDeparture != null && leaveTo.isAfter(lastDeparture),
  );
}
