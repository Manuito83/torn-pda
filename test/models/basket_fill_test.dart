import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/basket_fill.dart';

import 'stock_documents.dart';

const canadaXanax = (itemId: 206, cost: 777933, profit: 57200, most: 459);
const bearGall = (itemId: 1, cost: 28309, profit: 6600, most: 1390);
const insulin = (itemId: 2, cost: 2581, profit: 6400, most: 2400);
const ecstasy = (itemId: 197, cost: 34539, profit: 5700, most: 537);
const quartzPoint = (itemId: 3, cost: 167454, profit: 5300, most: 0);
const wolverinePlushie = (itemId: 4, cost: 20, profit: 4500, most: 1960);
const canadaMoney = 4723708;

int bruteForce(List<FillOption> options, int capacity, int money) {
  var best = 0;
  void pick(int index, int units, int cost, int profit) {
    if (index == options.length) {
      best = max(best, profit);
      return;
    }
    final option = options[index];
    for (var count = 0; count <= min(option.most, capacity - units); count++) {
      if (cost + count * option.cost > money) break;
      pick(index + 1, units + count, cost + count * option.cost, profit + count * option.profit);
    }
  }

  pick(0, 0, 0, 0);
  return best;
}

void main() {
  test('Canada tries mixes instead of profit per unit', () {
    final fill = fillBasket([canadaXanax, bearGall, insulin], capacity: 28, money: canadaMoney);
    expect(fill.quantities, {206: 6, 2: 21});
    expect(fill.profit, 477600);
    expect(fill.cost, 4721799);

    final options = [canadaXanax, bearGall, insulin, ecstasy, quartzPoint, wolverinePlushie];
    final full = fillBasket(options, capacity: 28, money: canadaMoney);
    expect(full.quantities, {206: 6, 2: 21, 4: 1});
    expect(full.profit, 482100);
  });

  test('matches every mix on small random shops', () {
    final random = Random(27);
    for (var round = 0; round < 200; round++) {
      final options = [
        for (var id = 0; id < 4; id++)
          (itemId: id, cost: 1 + random.nextInt(5000), profit: random.nextInt(3000) - 500, most: random.nextInt(8)),
      ];
      final capacity = random.nextInt(12);
      final money = random.nextInt(20000);
      final fill = fillBasket(options, capacity: capacity, money: money);
      expect(fill.profit, bruteForce(options, capacity, money), reason: '$options $capacity $money');
      expect(fill.units, lessThanOrEqualTo(capacity));
      expect(fill.cost, lessThanOrEqualTo(money));
    }
  });

  test('unknown money fills by capacity only', () {
    final fill = fillBasket([canadaXanax, insulin], capacity: 28, money: null);
    expect(fill.quantities, {206: 28});
    expect(fill.cost, 28 * 777933);
  });

  test('Fill skips empty and unknown items', () {
    BasketItem hawaii(int itemId, String name, int quantity) => forecastItem(
      itemId,
      name,
      quantity: quantity,
      listedAt: utc('14:05:00'),
      now: utc('14:06:33'),
      arrival: utc('15:35:00'),
    );
    final basalt = fillOption(hawaii(10, 'haw-basalt-point', 485), feePercent: 10);
    final pele = fillOption(hawaii(11, 'haw-pele-charm', 0), feePercent: 10);
    final unknown = fillOption((itemId: 12, cost: 1000, marketValue: 9000, forecast: null), feePercent: 10);

    expect(basalt.most, 377);
    expect(basalt.profit, 800);
    expect(pele.most, 0);
    expect(unknown.most, 0);
    expect(fillBasket([basalt, pele, unknown], capacity: 400, money: null).quantities, {10: 377});
  });
}
