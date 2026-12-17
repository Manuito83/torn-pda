import 'dart:math';

import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/trip_profit.dart';

// Keeps the phone responsive on odd shops
const _searchLimit = 2000000;

typedef FillOption = ({int itemId, int cost, int profit, int most});

typedef BasketFill = ({Map<int, int> quantities, int units, int cost, int profit});

typedef _Mix = ({List<int> picks, int units, int cost, int profit});

// Most is the forecast on arrival
FillOption fillOption(BasketItem item, {required int feePercent}) {
  final most = item.forecast?.arrival?.units ?? 0;
  return (
    itemId: item.itemId,
    cost: item.cost,
    profit: unitProfit(marketValue: item.marketValue, cost: item.cost, feePercent: feePercent),
    most: most,
  );
}

/// Most profit within capacity and money
BasketFill fillBasket(Iterable<FillOption> options, {required int capacity, required int? money}) {
  final useful = options.where((option) => option.profit > 0 && option.most > 0).toList()
    ..sort((a, b) => b.profit.compareTo(a.profit));
  final count = useful.length;
  final byValue = List.generate(count, (i) => i)
    ..sort((a, b) => (useful[b].profit * useful[a].cost).compareTo(useful[a].profit * useful[b].cost));

  double bound(int from, int room, int? cash) {
    var byRoom = 0.0;
    var unitsLeft = room;
    for (var i = from; i < count && unitsLeft > 0; i++) {
      final take = min(unitsLeft, useful[i].most);
      byRoom += take * useful[i].profit;
      unitsLeft -= take;
    }
    if (cash == null) return byRoom;
    var byCash = 0.0;
    var cashLeft = cash.toDouble();
    for (final i in byValue) {
      final option = useful[i];
      if (i < from) continue;
      final take = option.cost <= 0 ? option.most.toDouble() : min(option.most.toDouble(), cashLeft / option.cost);
      byCash += take * option.profit;
      cashLeft -= take * max(0, option.cost);
      if (cashLeft <= 0) break;
    }
    return min(byRoom, byCash);
  }

  _Mix greedy(Iterable<int> order) {
    final picks = List.filled(count, 0);
    var units = 0;
    var cost = 0;
    var profit = 0;
    for (final i in order) {
      final option = useful[i];
      var take = max(0, min(option.most, capacity - units));
      if (money != null && option.cost > 0) take = min(take, (money - cost) ~/ option.cost);
      picks[i] = take;
      units += take;
      cost += take * option.cost;
      profit += take * option.profit;
    }
    return (picks: picks, units: units, cost: cost, profit: profit);
  }

  // Good start lets the bound prune
  var best = greedy(List.generate(count, (i) => i));
  final byMoney = greedy(byValue);
  if (_better(byMoney, best)) best = byMoney;

  final picks = List.filled(count, 0);
  var visits = 0;
  void search(int index, int units, int cost, int profit) {
    if (++visits > _searchLimit) return;
    if (_better((picks: picks, units: units, cost: cost, profit: profit), best)) {
      best = (picks: List.of(picks), units: units, cost: cost, profit: profit);
    }
    if (index == count || units >= capacity) return;
    if (profit + bound(index, capacity - units, money == null ? null : money - cost).floor() < best.profit) return;
    final option = useful[index];
    var most = min(option.most, capacity - units);
    if (money != null && option.cost > 0) most = min(most, (money - cost) ~/ option.cost);
    // Last item: taking less only loses
    final fewest = index == count - 1 ? most : 0;
    for (var take = most; take >= fewest; take--) {
      picks[index] = take;
      search(index + 1, units + take, cost + take * option.cost, profit + take * option.profit);
    }
    picks[index] = 0;
  }

  search(0, 0, 0, 0);
  return (
    quantities: {
      for (var i = 0; i < count; i++)
        if (best.picks[i] > 0) useful[i].itemId: best.picks[i],
    },
    units: best.units,
    cost: best.cost,
    profit: best.profit,
  );
}

bool _better(_Mix a, _Mix b) {
  if (a.profit != b.profit) return a.profit > b.profit;
  if (a.cost != b.cost) return a.cost < b.cost;
  return a.units < b.units;
}
