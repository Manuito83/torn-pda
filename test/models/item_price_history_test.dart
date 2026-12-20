import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/items/item_price_history.dart';

void main() {
  final day = DateTime.utc(2026, 12, 19);
  int ts(int daysAgo) => day.subtract(Duration(days: daysAgo)).millisecondsSinceEpoch ~/ 1000;

  List<ItemPricePoint> daily(Map<int, int> pricesByDaysAgo) => parseItemPriceHistory({
    'itemhistory': [
      for (final MapEntry(key: ago, value: price) in pricesByDaysAgo.entries)
        {'timestamp': ts(ago), 'price': price, 'circulation': 1000},
    ],
  });

  test('parsing sorts oldest first and drops days without price', () {
    final points = parseItemPriceHistory({
      'itemhistory': [
        {'timestamp': ts(0), 'price': null, 'circulation': 12481},
        {'timestamp': ts(1), 'price': 29999991, 'circulation': 12481},
        {'timestamp': ts(3), 'price': 30500000, 'circulation': 12470},
      ],
    });
    expect(points.map((p) => p.price), [30500000, 29999991]);
    expect(points.last.date, day.subtract(const Duration(days: 1)));
    expect(
      parseItemPriceHistory({
        'error': {'code': 6},
      }),
      isEmpty,
    );
  });

  test('ranges count back from the newest point', () {
    final points = daily({for (var ago = 0; ago < 400; ago++) ago: 100 + ago});
    expect(pointsInRange(points, ItemHistoryRange.month).length, 31);
    expect(pointsInRange(points, ItemHistoryRange.year).first.price, 100 + 365);
    expect(pointsInRange(points, ItemHistoryRange.max).length, 400);
    expect(pointsInRange(const [], ItemHistoryRange.month), isEmpty);
  });

  test('change compares the newest price with the one n days before', () {
    final points = daily({0: 110, 6: 105, 7: 100, 30: 125});
    expect(priceChangePercent(points, 7), closeTo(10, 0.001));
    expect(priceChangePercent(points, 30), closeTo(-12, 0.001));
  });

  test('change bridges small gaps but not missing history', () {
    final gap = daily({0: 90, 9: 100});
    expect(priceChangePercent(gap, 7), closeTo(-10, 0.001));
    expect(priceChangePercent(daily({0: 90, 20: 100}), 7), isNull);
    expect(priceChangePercent(daily({0: 90, 3: 100}), 7), isNull);
    expect(priceChangePercent(daily({0: 90}), 7), isNull);
  });
}
