import 'dart:math';

import 'package:intl/intl.dart';

const restockPollMargin = Duration(minutes: 3);
const minRestockCycles = 6;
const minDepletionPoints = 3;
const depletionWindow = Duration(minutes: 10);
// No departure time above this margin
const wideRestockMargin = Duration(hours: 2);
const notSeenEmptyFor = Duration(hours: 36);
// Times units sold in flight
const arrivalMarginFactor = 1.25;

typedef StockPoint = ({int at, int quantity});

enum RestockState { unknown, inStock, expected, notSeen }

typedef RestockForecast = ({RestockState state, DateTime? at, Duration delay, Duration margin, int confidence});

// Top caps the range
typedef ArrivalStock = ({int units, int margin, int top});

// Stock is the latest reading
typedef ItemForecast = ({
  int stock,
  StockHistory history,
  RestockForecast restock,
  double? perSecond,
  ArrivalStock? arrival,
});

/// A `stocks-main` document, times in epoch seconds
class StockHistory {
  StockHistory({
    required List<StockPoint> points,
    this.lastEmpty = 0,
    this.lastRestock = 0,
    List<int> restockElapsed = const [],
    List<int> selloutElapsed = const [],
  }) : points = List.unmodifiable(points),
       restockElapsed = List.unmodifiable(restockElapsed),
       selloutElapsed = List.unmodifiable(selloutElapsed);

  final List<StockPoint> points;
  final int lastEmpty;
  final int lastRestock;
  final List<int> restockElapsed;
  final List<int> selloutElapsed;

  int get shelf => points.fold(0, (top, point) => max(top, point.quantity));

  factory StockHistory.fromJson(Map<String, dynamic>? json) {
    int toInt(dynamic value) => value is num ? value.toInt() : 0;
    List<int> toInts(dynamic value) => value is List ? value.whereType<num>().map((e) => e.toInt()).toList() : <int>[];

    final points = <StockPoint>[];
    final map = json?['periodicMap'];
    if (map is Map) {
      map.forEach((key, value) {
        final at = int.tryParse(key.toString());
        if (at != null && value is num) points.add((at: at, quantity: value.toInt()));
      });
      points.sort((a, b) => a.at.compareTo(b.at));
    }

    return StockHistory(
      points: points,
      lastEmpty: toInt(json?['lastEmpty']),
      lastRestock: toInt(json?['lastRestock']),
      restockElapsed: toInts(json?['restockElapsed']),
      selloutElapsed: toInts(json?['selloutElapsed']),
    );
  }
}

int _median(List<int> sorted) {
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) ~/ 2;
}

({double? rate, int first}) _runRate(List<StockPoint> points, int lastIndex) {
  final end = points[lastIndex];
  var first = lastIndex;
  while (first > 0) {
    final older = points[first - 1].quantity;
    // A rise means a restock in between
    if (older == 0 || older < points[first].quantity) break;
    first--;
  }
  if (lastIndex - first + 1 < minDepletionPoints) return (rate: null, first: first);
  var start = first;
  while (end.at - points[start].at > depletionWindow.inSeconds) {
    start++;
  }
  start = min(start, lastIndex - minDepletionPoints + 1);
  final rate = (points[start].quantity - end.quantity) / (end.at - points[start].at);
  if (rate > 0) return (rate: rate, first: first);
  // Slow sellers: use the whole run
  return (rate: (points[first].quantity - end.quantity) / (end.at - points[first].at), first: first);
}

double? depletionPerSecond(StockHistory history, int quantity) {
  final points = history.points;
  if (points.isEmpty || (points.last.quantity == 0 && quantity == 0)) return null;
  double? rate;
  if (points.last.quantity > 0) {
    final current = _runRate(points, points.length - 1);
    rate = current.rate;
    if (rate != null && rate > 0) return rate;
    if (current.first > 0 && points[current.first - 1].quantity > 0) {
      final previous = _runRate(points, current.first - 1).rate;
      if (previous != null && previous > 0) return previous;
    }
  }
  // No sales seen: shelf over median sellout
  final sortedSellout = [...history.selloutElapsed]..sort();
  final sellout = sortedSellout.isEmpty ? 0 : _median(sortedSellout);
  return sellout > 0 ? history.shelf / sellout : rate;
}

RestockForecast forecastRestock(StockHistory history, DateTime now) {
  final cycles = history.restockElapsed.length;
  if (cycles < minRestockCycles || history.lastEmpty == 0) {
    return (state: RestockState.unknown, at: null, delay: Duration.zero, margin: Duration.zero, confidence: 0);
  }

  final sorted = [...history.restockElapsed]..sort();
  final delay = _median(sorted);
  final spread = _median(sorted.sublist((cycles + 1) ~/ 2)) - _median(sorted.sublist(0, cycles ~/ 2));
  final margin = max(restockPollMargin.inSeconds, spread);
  final inside = sorted.where((elapsed) => (elapsed - delay).abs() <= margin).length;

  var state = RestockState.inStock;
  DateTime? at;
  if (history.lastEmpty > history.lastRestock) {
    final lastEmpty = DateTime.fromMillisecondsSinceEpoch(history.lastEmpty * 1000);
    if (now.difference(lastEmpty).inSeconds > 2 * delay) {
      state = RestockState.notSeen;
    } else {
      state = RestockState.expected;
      at = lastEmpty.add(Duration(seconds: delay));
    }
  }

  return (
    state: state,
    at: at,
    delay: Duration(seconds: delay),
    margin: Duration(seconds: margin),
    confidence: inside * 100 ~/ cycles,
  );
}

// Server may lag behind the list
RestockForecast withCurrentQuantity(RestockForecast restock, StockPoint latest) {
  if (restock.state == RestockState.unknown) return restock;
  final restocked = latest.quantity > 0 && restock.state != RestockState.inStock;
  final emptied = latest.quantity == 0 && latest.at > 0 && restock.state == RestockState.inStock;
  if (!restocked && !emptied) return restock;
  return (
    state: restocked ? RestockState.inStock : RestockState.expected,
    at: restocked ? null : DateTime.fromMillisecondsSinceEpoch(latest.at * 1000).add(restock.delay),
    delay: restock.delay,
    margin: restock.margin,
    confidence: restock.confidence,
  );
}

// Newest reading, restock included
StockPoint latestReading(StockHistory history, {required int quantity, required int quantityAt}) {
  final last = history.points.lastOrNull;
  final newest = last != null && last.at > quantityAt ? last : (at: quantityAt, quantity: quantity);
  final restockedSince = history.lastRestock > newest.at && history.lastRestock > history.lastEmpty;
  return newest.quantity == 0 && restockedSince ? (at: history.lastRestock, quantity: history.shelf) : newest;
}

String marginText(Duration margin) => margin > const Duration(minutes: 120)
    ? "${(margin.inSeconds / 3600).round()}h"
    : "${(margin.inSeconds / 60).round()}m";

String durationText(Duration duration) =>
    "${duration.inHours.toString().padLeft(2, "0")}h ${duration.inMinutes.remainder(60).toString().padLeft(2, "0")}m";

int averageSeconds(List<int> elapsed) => elapsed.isEmpty ? 0 : elapsed.reduce((a, b) => a + b) ~/ elapsed.length;

bool arrivesEmpty(ArrivalStock? arrival) => arrival != null && arrival.units == 0 && arrival.margin == 0;

({int low, int high}) arrivalRange(ArrivalStock arrival) =>
    (low: max(0, arrival.units - arrival.margin), high: min(arrival.top, arrival.units + arrival.margin));

String? arrivalAmountText(ArrivalStock? arrival) {
  if (arrival == null) return null;
  if (arrivesEmpty(arrival)) return "Empty";
  final number = NumberFormat("#,##0", "en_US");
  final (:low, :high) = arrivalRange(arrival);
  if (low != high) return "${number.format(low)} to ${number.format(high)}";
  return number.format(high);
}

typedef RestockWindow = ({DateTime at, DateTime from, DateTime to});

// Null when no restock is expected
RestockWindow? restockWindow({
  required int quantity,
  required double? perSecond,
  required DateTime now,
  required RestockForecast restock,
}) {
  DateTime at;
  var earlier = Duration.zero;
  var later = Duration.zero;
  if (quantity > 0) {
    if (perSecond == null || perSecond <= 0 || restock.state == RestockState.unknown) return null;
    final emptyIn = quantity / perSecond;
    at = now.add(Duration(seconds: emptyIn.round())).add(restock.delay);
    earlier = Duration(seconds: (emptyIn / 3).round());
    later = Duration(seconds: emptyIn.round());
  } else if (restock.state == RestockState.expected) {
    at = restock.at!.isAfter(now) ? restock.at! : now;
  } else {
    return null;
  }
  return (at: at, from: at.subtract(restock.margin + earlier), to: at.add(restock.margin + later));
}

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
      ? _median(sortedSellout).toDouble()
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

ItemForecast itemForecast(
  StockHistory history, {
  required int quantity,
  required int quantityAt,
  required DateTime now,
  required DateTime arrival,
}) {
  final latest = latestReading(history, quantity: quantity, quantityAt: quantityAt);
  final restock = withCurrentQuantity(forecastRestock(history, now), latest);
  final perSecond = depletionPerSecond(history, latest.quantity);
  return (
    stock: latest.quantity,
    history: history,
    restock: restock,
    perSecond: perSecond,
    arrival: stockOnArrival(
      quantity: latest.quantity,
      perSecond: perSecond,
      now: now,
      arrival: arrival,
      history: history,
      restock: restock,
    ),
  );
}

// Null unless restock is too uncertain
({DateTime from, DateTime to})? wideRestockWindow(RestockForecast restock, DateTime now) {
  if (restock.state != RestockState.expected || restock.margin <= wideRestockMargin) return null;
  final from = restock.at!.subtract(restock.margin);
  final to = restock.at!.add(restock.margin);
  return to.isAfter(now) ? (from: from.isBefore(now) ? now : from, to: to) : null;
}

// Window only when arriving empty
({bool unknown, RestockWindow? window}) restockWait(
  ItemForecast forecast, {
  required DateTime now,
  required DateTime arrival,
}) {
  if (!arrivesEmpty(forecast.arrival)) return (unknown: false, window: null);
  final window = restockWindow(
    quantity: forecast.stock,
    perSecond: forecast.perSecond,
    now: now,
    restock: forecast.restock,
  );
  // Too uncertain: no departure time
  if (window == null || !window.to.isAfter(arrival) || wideRestockWindow(forecast.restock, now) != null) {
    return (unknown: true, window: null);
  }
  return (unknown: false, window: window);
}

// Null leaveAt: no departure time
({DateTime? leaveAt, DateTime? emptyAt}) whenToLeave(
  ItemForecast forecast, {
  required DateTime now,
  required DateTime arrival,
}) {
  final perSecond = forecast.perSecond ?? 0;
  if (forecast.stock > 0) {
    final emptyAt = perSecond > 0 ? now.add(Duration(seconds: (forecast.stock / perSecond).round())) : null;
    return (leaveAt: now, emptyAt: emptyAt);
  }
  if (forecast.arrival == null || wideRestockWindow(forecast.restock, now) != null) {
    return (leaveAt: null, emptyAt: null);
  }
  final (:unknown, :window) = restockWait(forecast, now: now, arrival: arrival);
  if (unknown) return (leaveAt: null, emptyAt: null);
  // Already landed: wait from now
  final start = arrival.isAfter(now) ? arrival : now;
  if (window == null || !window.from.isAfter(start)) return (leaveAt: now, emptyAt: null);
  return (leaveAt: now.add(window.from.difference(start)), emptyAt: null);
}

T? bestAlternative<T>(Iterable<({T item, ArrivalStock? arrival, int profit})> options, {required int minProfit}) {
  ({T item, ArrivalStock? arrival, int profit})? best;
  for (final option in options) {
    final arrival = option.arrival;
    if (arrival == null || arrival.units <= 0 || option.profit < minProfit) continue;
    if (best == null ||
        option.profit > best.profit ||
        (option.profit == best.profit && arrival.units > best.arrival!.units)) {
      best = option;
    }
  }
  return best?.item;
}
