import 'dart:math';

import 'package:torn_pda/models/travel/stock_history.dart';

const restockPollMargin = Duration(minutes: 3);
const minRestockCycles = 6;
const minDepletionPoints = 3;
const depletionWindow = Duration(minutes: 10);
// No departure time above this margin
const wideRestockMargin = Duration(hours: 2);

enum RestockState { unknown, inStock, expected, notSeen }

typedef RestockForecast = ({RestockState state, DateTime? at, Duration delay, Duration margin, int confidence});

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
  final sellout = sortedSellout.isEmpty ? 0 : medianOfSorted(sortedSellout);
  return sellout > 0 ? history.shelf / sellout : rate;
}

RestockForecast forecastRestock(StockHistory history, DateTime now) {
  final cycles = history.restockElapsed.length;
  if (cycles < minRestockCycles || history.lastEmpty == 0) {
    return (state: RestockState.unknown, at: null, delay: Duration.zero, margin: Duration.zero, confidence: 0);
  }

  final sorted = [...history.restockElapsed]..sort();
  final delay = medianOfSorted(sorted);
  final spread = medianOfSorted(sorted.sublist((cycles + 1) ~/ 2)) - medianOfSorted(sorted.sublist(0, cycles ~/ 2));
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

// Null unless restock is too uncertain
({DateTime from, DateTime to})? wideRestockWindow(RestockForecast restock, DateTime now) {
  if (restock.state != RestockState.expected || restock.margin <= wideRestockMargin) return null;
  final from = restock.at!.subtract(restock.margin);
  final to = restock.at!.add(restock.margin);
  return to.isAfter(now) ? (from: from.isBefore(now) ? now : from, to: to) : null;
}
