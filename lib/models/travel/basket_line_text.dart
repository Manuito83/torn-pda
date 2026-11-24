import 'package:torn_pda/models/travel/basket_ready.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/utils/travel/profit_formatter.dart';

typedef BasketLineText = ({String text, bool empty});

int unitsShort(int quantity, ItemForecast? forecast) {
  final units = forecast?.arrival?.units;
  return units == null || units >= quantity ? 0 : quantity - units;
}

// Zero only when every line is forecast
int? basketUnitsShort(Iterable<ReadyLine> lines) {
  final short = lines.fold<int>(0, (sum, line) => sum + unitsShort(line.quantity, line.forecast));
  if (short > 0) return short;
  return lines.isNotEmpty && lines.every((line) => line.forecast?.arrival != null) ? 0 : null;
}

// Null when money is unknown
int? moneyShort(int cost, int? money) => money == null ? null : (cost > money ? cost - money : 0);

// Reliability only when restock matters
BasketLineText basketLineText(ItemForecast? forecast, int profit, {required DateTime now}) {
  final arrival = forecast?.arrival;
  final empty = arrivesEmpty(arrival);
  final wide = forecast != null && wideRestockWindow(forecast.restock, now) != null;
  final amount = arrivalAmountText(arrival);
  final reliable = forecast != null && forecast.restock.state != RestockState.unknown && arrival != null;
  return (
    text: [
      if (amount == null) 'No forecast' else if (empty) 'Empty on arrival' else '$amount on arrival',
      signedMoney(profit),
      if (empty && wide) 'restock varies ±${marginText(forecast.restock.margin)}',
      if (reliable && (empty || arrival.margin > 0)) 'Reliability ${forecast.restock.confidence}%',
    ].join(' - '),
    empty: empty,
  );
}
