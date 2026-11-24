import 'dart:math';

import 'package:torn_pda/models/travel/restock_forecast.dart';
import 'package:torn_pda/models/travel/stock_history.dart';

const notSeenEmptyFor = Duration(hours: 36);
// Times units sold in flight
const arrivalMarginFactor = 1.25;

// Top caps the range
typedef ArrivalStock = ({int units, int margin, int top});

bool arrivesEmpty(ArrivalStock? arrival) => arrival != null && arrival.units == 0 && arrival.margin == 0;

({int low, int high}) arrivalRange(ArrivalStock arrival) =>
    (low: max(0, arrival.units - arrival.margin), high: min(arrival.top, arrival.units + arrival.margin));

/// Null when the forecast is unknown
ArrivalStock? stockOnArrival({
  required int quantity,
  required double? perSecond,
  required DateTime now,
  required DateTime arrival,
  required StockHistory history,
  required RestockForecast restock,
}) {
  final flight = max(0, arrival.difference(now).inSeconds);
  final soldInFlight = (perSecond ?? 0) * flight;
  // May last if sales slow by half
  final mayLast = soldInFlight < 2 * quantity;
  final emptyMaybe = (
    units: 0,
    margin: max(0, (quantity - (1 - arrivalMarginFactor) * soldInFlight).round()),
    top: quantity,
  );

  if (quantity > 0) {
    final points = history.points;
    final from = points.lastIndexWhere((point) => point.at <= now.millisecondsSinceEpoch ~/ 1000 - flight);
    // Unchanged for a whole flight
    if (from >= 0 && points.skip(from).every((point) => point.quantity == quantity)) {
      return (units: quantity, margin: 0, top: quantity);
    }
    if (perSecond == null || perSecond <= 0) return null;
    if (soldInFlight < quantity) {
      return (
        units: (quantity - soldInFlight).round(),
        margin: (arrivalMarginFactor * soldInFlight).round(),
        top: quantity,
      );
    }
    if (restock.state == RestockState.unknown) return mayLast ? emptyMaybe : null;
  } else if (restock.state != RestockState.expected) {
    final lastEmpty = DateTime.fromMillisecondsSinceEpoch(history.lastEmpty * 1000);
    final gone =
        restock.state == RestockState.notSeen &&
        history.points.isNotEmpty &&
        history.points.every((point) => point.quantity == 0) &&
        now.difference(lastEmpty) >= notSeenEmptyFor;
    return gone ? (units: 0, margin: 0, top: 0) : null;
  }

  final window = restockWindow(quantity: quantity, perSecond: perSecond, now: now, restock: restock)!;
  final restockAt = window.at;
  final windowStart = window.from;
  final windowEnd = window.to;
  if (arrival.isBefore(windowStart)) return mayLast ? emptyMaybe : (units: 0, margin: 0, top: 0);

  final shelf = history.shelf;
  final sortedSellout = [...history.selloutElapsed]..sort();
  final sellout = sortedSellout.isNotEmpty
      ? medianOfSorted(sortedSellout).toDouble()
      : (perSecond != null && perSecond > 0 ? shelf / perSecond : 0.0);
  if (shelf == 0 || sellout <= 0) return null;

  ArrivalStock range(int low, int high) {
    final middle = (low + max(low, high)) ~/ 2;
    return (units: middle, margin: max(low, high) - middle, top: shelf);
  }

  final slowest = sortedSellout.lastOrNull ?? 0;
  if (slowest > 0) {
    final nextRestock = windowStart.add(Duration(seconds: sortedSellout.first)).add(restock.delay);
    // Several cycles before landing
    if (!arrival.isBefore(nextRestock.subtract(restock.margin))) return range(0, shelf);
  }
  final sinceRestock = max(0, arrival.difference(restockAt).inSeconds);
  final soldOutAgain = windowEnd.add(Duration(seconds: slowest));
  // Latest restock with the slowest sellout
  final most = slowest > 0 ? (shelf * soldOutAgain.difference(arrival).inSeconds / slowest).ceil() : shelf;
  if (sinceRestock >= sellout) {
    if (slowest == 0) return null;
    return arrival.isAfter(soldOutAgain) ? (units: 0, margin: 0, top: 0) : range(0, min(shelf, most));
  }

  final sold = shelf * sinceRestock / sellout;
  final soldInWindow = shelf * windowEnd.difference(restockAt).inSeconds / sellout;
  final units = (shelf - sold).round();
  var margin = (sold / 2 + soldInWindow).round();
  // Restock may still be pending
  if (arrival.isBefore(windowEnd)) margin = max(margin, units);
  return range(max(0, units - margin), min(min(shelf, units + margin), most));
}
