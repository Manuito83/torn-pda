import 'package:torn_pda/models/travel/arrival_forecast.dart';
import 'package:torn_pda/models/travel/restock_forecast.dart';
import 'package:torn_pda/models/travel/stock_history.dart';

export 'package:torn_pda/models/travel/arrival_forecast.dart';
export 'package:torn_pda/models/travel/restock_forecast.dart';
export 'package:torn_pda/models/travel/stock_forecast_text.dart';
export 'package:torn_pda/models/travel/stock_history.dart';

// Stock is the latest reading
typedef ItemForecast = ({
  int stock,
  StockHistory history,
  RestockForecast restock,
  double? perSecond,
  ArrivalStock? arrival,
});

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
