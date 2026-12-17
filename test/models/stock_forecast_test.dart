import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/basket_line_text.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';

import 'stock_documents.dart';

// Real stocks-main intervals, 2026-11-26
const ukXanaxSellouts = [4795, 1841, 2988, 1798, 2397, 3019, 4797, 10206, 9016, 5938, 4223, 3595, 5998, 7798, 14410];
const redFoxRestocks = [1176, 1201, 1229, 1237, 1158, 1204, 1246, 1202, 1182, 1213, 1224, 633, 905, 869, 904];
const jpXanax = [7184, 7809, 6646, 7271, 7833, 6021, 7192, 7799];

StockHistory ukXanax({required int lastEmpty, required int lastRestock, List<StockPoint> points = const []}) =>
    StockHistory(
      points: points,
      lastEmpty: lastEmpty,
      lastRestock: lastRestock,
      restockElapsed: ukXanaxRestocks,
      selloutElapsed: ukXanaxSellouts,
    );

ArrivalStock? fly(
  StockHistory history, {
  required int quantity,
  required double? perSecond,
  required DateTime arrival,
  DateTime? now,
}) {
  now ??= time(12, 0);
  return stockOnArrival(
    quantity: quantity,
    perSecond: perSecond,
    now: now,
    arrival: arrival,
    history: history,
    restock: forecastRestock(history, now),
  );
}

void main() {
  final stocked = ukXanax(
    lastEmpty: at(8, 9, 58),
    lastRestock: at(10, 9, 33),
    points: [(at: at(10, 20), quantity: 1000)],
  );

  test('reads documents with missing or odd fields', () {
    final history = StockHistory.fromJson({
      'periodicMap': {'${at(12, 0)}': 100, 'bad': 3, '${at(11, 50)}': '7', '${at(11, 40)}': 120},
      'restockElapsed': [7200, null, '5'],
      'lastEmpty': null,
    });

    expect(history.points, [(at: at(11, 40), quantity: 120), (at: at(12, 0), quantity: 100)]);
    expect(history.restockElapsed, [7200]);
    expect(history.lastEmpty, 0);
    expect(StockHistory.fromJson(null).points, isEmpty);

    final broken = <Map<String, dynamic>?>[
      {},
      {'periodicMap': 'oops', 'restockElapsed': 'oops', 'lastEmpty': 'yesterday'},
      {
        'periodicMap': [1, 2, 3],
        'selloutElapsed': {'a': 1},
        'lastRestock': true,
      },
      {
        'periodicMap': {'abc': 'def', '': null, '${at(12, 0)}': null},
        'restockElapsed': ['a', 'b'],
        'lastEmpty': 1.7e9,
      },
    ];
    for (final document in broken) {
      expect(
        () {
          final history = StockHistory.fromJson(document);
          forecastRestock(history, time(12, 0));
          fly(history, quantity: 100, perSecond: depletionPerSecond(history, 100), arrival: time(13, 0));
        },
        returnsNormally,
        reason: '$document',
      );
    }
  });

  test('restock time for UK Xanax', () {
    final history = ukXanax(lastEmpty: at(8, 9, 58), lastRestock: at(7, 30));

    final restock = forecastRestock(history, time(9, 0));
    expect(restock.state, RestockState.expected);
    expect(restock.delay, const Duration(seconds: 7195));
    expect(restock.margin, restockPollMargin);
    expect(restock.confidence, 66);
    expect(restock.at!.difference(time(10, 9, 33)).inSeconds.abs(), lessThanOrEqualTo(restock.margin.inSeconds));
    expect(forecastRestock(history, time(8, 0)).at, time(8, 9, 58).add(const Duration(seconds: 7195)));
  });

  test('late restock stays expected until two delays', () {
    final history = ukXanax(lastEmpty: at(8, 9, 58), lastRestock: at(7, 30));

    for (final now in [time(10, 12), time(11, 30), time(12, 9)]) {
      expect(forecastRestock(history, now).state, RestockState.expected, reason: '$now');
    }
    final late = forecastRestock(history, time(12, 10));
    expect(late.state, RestockState.notSeen);
    expect(late.at, isNull);

    final japan = StockHistory(
      points: const [],
      lastEmpty: at(6, 9, 54),
      lastRestock: at(5, 59, 47),
      restockElapsed: jpXanax,
    );
    expect(forecastRestock(japan, time(14, 0)).state, RestockState.notSeen);
    expect(fly(japan, quantity: 0, perSecond: null, now: time(14, 0), arrival: time(15, 4)), isNull);
  });

  test('margin follows the spread for Red Fox', () {
    final history = StockHistory(
      points: const [],
      lastEmpty: at(12, 44, 51),
      lastRestock: at(12, 20),
      restockElapsed: redFoxRestocks,
    );

    final restock = forecastRestock(history, time(12, 50));
    expect(restock.delay, const Duration(seconds: 1201));
    expect(restock.margin, const Duration(seconds: 319));
    expect(restock.confidence, 86);
    expect(restock.at!.difference(time(12, 59, 55)).inSeconds.abs(), lessThanOrEqualTo(restock.margin.inSeconds));
  });

  test('unknown without six clean cycles or a last empty', () {
    final histories = [
      StockHistory(
        points: const [],
        lastEmpty: at(12, 0),
        lastRestock: at(11, 0),
        restockElapsed: ukXanaxRestocks.take(5).toList(),
      ),
      StockHistory(points: const [], restockElapsed: ukXanaxRestocks),
    ];

    for (final history in histories) {
      final restock = forecastRestock(history, time(12, 30));
      expect(restock.state, RestockState.unknown);
      expect(restock.at, isNull);
      expect(fly(history, quantity: 0, perSecond: null, now: time(12, 30), arrival: time(14, 30)), isNull);
    }
  });

  test('sales rate over the last ten minutes of the run', () {
    final points = [
      (at: at(11, 50), quantity: 300),
      (at: at(12, 0), quantity: 1000),
      (at: at(12, 20), quantity: 760),
      (at: at(12, 29), quantity: 657),
      (at: at(12, 32), quantity: 629),
      (at: at(12, 34), quantity: 604),
      (at: at(12, 37), quantity: 578),
    ];
    final sparse = [(at: at(12, 0), quantity: 1000), (at: at(12, 10), quantity: 900), (at: at(12, 20), quantity: 700)];

    // 79 sold in 8 minutes
    expect(depletionPerSecond(StockHistory(points: points), 578)! * 60, closeTo(9.875, 0.001));
    // 300 sold in 20 minutes
    expect(depletionPerSecond(StockHistory(points: sparse), 700)! * 60, closeTo(15, 0.001));
    expect(depletionPerSecond(StockHistory(points: sparse.sublist(1)), 700), isNull);
  });

  test('slow seller with no sale in the last minutes', () {
    final points = <StockPoint>[(at: at(11, 50), quantity: 0)];
    for (var minute = 0; minute <= 340; minute += 10) {
      points.add((at: at(12, 0) + minute * 60, quantity: 31 - minute ~/ 20));
    }
    points.addAll([(at: at(17, 50), quantity: 13), (at: at(18, 0), quantity: 13), (at: at(18, 10), quantity: 13)]);

    expect(depletionPerSecond(StockHistory(points: points), 13)! * 3600, closeTo(18 / (370 / 60), 0.001));
  });

  test('no sales seen is never an exact amount', () {
    final points = [
      for (final (minute, quantity) in [(20, 0), (30, 30), (40, 49), (50, 49), (60, 49)])
        (at: at(11, 0) + minute * 60, quantity: quantity),
    ];
    final withSellouts = ukXanax(lastEmpty: at(9, 0), lastRestock: at(11, 30), points: points);
    final rate = depletionPerSecond(withSellouts, 49)!;

    expect(rate * 3600, closeTo(49 / 4795 * 3600, 0.001));
    expect(fly(withSellouts, quantity: 49, perSecond: rate, arrival: time(13, 30))!.margin, greaterThan(0));

    for (final sellouts in [
      const <int>[],
      const [0, 0, 0],
    ]) {
      final history = StockHistory(points: points, selloutElapsed: sellouts);
      expect(depletionPerSecond(history, 49), 0);
      expect(fly(history, quantity: 49, perSecond: 0, arrival: time(13, 30)), isNull);
    }
  });

  test('current quantity wins over a late server', () {
    final empty = ukXanax(lastEmpty: at(10, 0), lastRestock: at(8, 0));
    final restock = forecastRestock(empty, time(11, 0));

    expect(withCurrentQuantity(restock, (at: at(10, 50), quantity: 0)), restock);
    expect(withCurrentQuantity(restock, (at: at(10, 50), quantity: 40)).state, RestockState.inStock);
    expect(withCurrentQuantity(restock, (at: at(10, 50), quantity: 40)).at, isNull);
  });

  test('arrival amount stays under the top', () {
    expect(arrivalAmountText((units: 2095, margin: 2095, top: 2095)), '0 to 2,095');
    expect(arrivalAmountText((units: 779, margin: 1316, top: 2095)), '0 to 2,095');
    expect(arrivalAmountText((units: 500, margin: 100, top: 2095)), '400 to 600');
    expect(arrivalAmountText((units: 500, margin: 100, top: 550)), '400 to 550');
    expect(arrivalAmountText((units: 2095, margin: 0, top: 2095)), '2,095');
    expect(arrivalAmountText((units: 0, margin: 0, top: 0)), 'Empty');
    expect(arrivalAmountText(null), isNull);
  });

  test('margin in hours only above two hours', () {
    expect(marginText(const Duration(minutes: 120)), '120m');
    expect(marginText(const Duration(minutes: 119, seconds: 31)), '120m');
    expect(marginText(const Duration(minutes: 120, seconds: 30)), '2h');
    expect(marginText(const Duration(minutes: 121)), '2h');
    expect(marginText(const Duration(minutes: 1830)), '31h');
  });

  test('basket line text', () {
    final restock = forecastRestock(stocked, time(12, 0));
    final reliability = 'Reliability ${restock.confidence}%';
    ItemForecast item(ArrivalStock? arrival, {RestockForecast? override}) =>
        (stock: 300, history: stocked, restock: override ?? restock, perSecond: 1, arrival: arrival);
    BasketLineText line(ItemForecast? forecast) => basketLineText(forecast, 1200, now: time(12, 0));

    expect(restock.confidence, greaterThan(0));
    expect(line(null), (text: 'No forecast - +\$1.2K', empty: false));
    expect(line(item((units: 0, margin: 0, top: 0))), (text: 'Empty on arrival - +\$1.2K - $reliability', empty: true));
    expect(line(item((units: 500, margin: 100, top: 1000))).text, '400 to 600 on arrival - +\$1.2K - $reliability');
    expect(line(item((units: 500, margin: 0, top: 500))).text, '500 on arrival - +\$1.2K');

    final unknown = forecastRestock(StockHistory(points: []), time(12, 0));
    expect(line(item((units: 0, margin: 0, top: 0), override: unknown)).text, 'Empty on arrival - +\$1.2K');
  });

  test('stock before the shelf empties', () {
    // 454 sold in 46 minutes
    expect(fly(stocked, quantity: 578, perSecond: 79 / 480, now: time(12, 39), arrival: time(13, 25)), (
      units: 124,
      margin: 568,
      top: 578,
    ));
    expect(fly(stocked, quantity: 900, perSecond: 10 / 60, arrival: time(12, 30)), (units: 600, margin: 375, top: 900));
  });

  test('sales slowing by half may keep stock', () {
    // Empties 12:05, at half rate 12:10
    expect(fly(stocked, quantity: 300, perSecond: 1, arrival: time(12, 8)), (units: 0, margin: 420, top: 300));
    // Near twice the stock, no longer Empty
    expect(arrivalAmountText(fly(stocked, quantity: 5, perSecond: 1 / 60, arrival: time(12, 9, 30))), '0 to 5');

    String? amountAt(DateTime landing) =>
        arrivalAmountText(fly(stocked, quantity: 300, perSecond: 1, arrival: landing));
    expect(amountAt(time(12, 4, 59)), '0 to 300');
    expect(amountAt(time(12, 5)), '0 to 300');
  });

  test('measured arrivals, 2026-11-27 and 28', () {
    String? amount(int quantity, int sold, Duration flight) => arrivalAmountText(
      fly(stocked, quantity: quantity, perSecond: sold / flight.inSeconds, arrival: time(12, 0).add(flight)),
    );

    expect(amount(5390, 930, const Duration(minutes: 30)), '3,297 to 5,390');
    expect(amount(4987, 2304, const Duration(minutes: 60)), '0 to 4,987');
    expect(amount(970, 108, const Duration(minutes: 120)), '727 to 970');
  });

  test('empty between sellout and restock', () {
    expect(fly(stocked, quantity: 300, perSecond: 1, arrival: time(13, 55)), (units: 0, margin: 0, top: 0));
  });

  test('inside the restock window is not a sure empty', () {
    // Window 14:00:15 to 14:12:55
    expect(fly(stocked, quantity: 300, perSecond: 1, arrival: time(14, 3)), (units: 500, margin: 500, top: 1000));
  });

  test('restock during a fast sellout', () {
    final history = StockHistory(
      points: [(at: at(12, 20), quantity: 2432), (at: at(12, 39), quantity: 277)],
      lastEmpty: at(12, 0),
      lastRestock: at(12, 20),
      restockElapsed: redFoxRestocks,
      selloutElapsed: const [1320],
    );

    // Window 12:55:42 to 13:10:20
    ArrivalStock? landingAt(DateTime arrival) =>
        fly(history, quantity: 277, perSecond: 277 / 180, now: time(12, 39), arrival: arrival);
    expect(landingAt(time(13, 9)), (units: 1216, margin: 1216, top: 2432));
    expect(landingAt(time(12, 55)), (units: 0, margin: 0, top: 0));

    // Window 13:04:49 to 13:37:40
    ArrivalStock? slowerAt(DateTime arrival) =>
        fly(history, quantity: 1000, perSecond: 1, now: time(12, 39), arrival: arrival);
    expect(slowerAt(time(13, 4, 48)), (units: 0, margin: 1387, top: 1000));
    expect(slowerAt(time(13, 4, 49)), (units: 1216, margin: 1216, top: 2432));
    expect(slowerAt(time(13, 37, 39)), (units: 1216, margin: 1216, top: 2432));
  });

  test('empty shelf restocks before landing', () {
    final history = ukXanax(
      lastEmpty: at(13, 15),
      lastRestock: at(10, 9, 33),
      points: [(at: at(10, 20), quantity: 1000)],
    );

    // 2645 s of a 4795 s sellout
    expect(fly(history, quantity: 0, perSecond: null, now: time(15, 14), arrival: time(15, 59)), (
      units: 448,
      margin: 313,
      top: 1000,
    ));
    // Late restock counts from 15:45
    expect(fly(history, quantity: 0, perSecond: null, now: time(15, 45), arrival: time(16, 30)), (
      units: 437,
      margin: 319,
      top: 1000,
    ));
  });

  test('empty after a second sellout', () {
    final hourly = StockHistory(
      points: [(at: at(11, 0), quantity: 1000)],
      lastEmpty: at(10, 0),
      lastRestock: at(11, 0),
      restockElapsed: List.filled(8, 3600),
      selloutElapsed: List.filled(8, 600),
    );

    expect(fly(hourly, quantity: 300, perSecond: 1, arrival: time(13, 40))?.units, 0);
  });

  test('no stock curve', () {
    final history = ukXanax(lastEmpty: at(8, 9, 58), lastRestock: at(10, 9, 33));

    expect(fly(history, quantity: 300, perSecond: 1, arrival: time(14, 30)), isNull);
  });

  test('best alternative', () {
    ({String item, ArrivalStock? arrival, int profit}) option(String item, int? units, int profit) =>
        (item: item, arrival: units == null ? null : (units: units, margin: 0, top: units), profit: profit);
    final options = [
      option('Camel Plushie', 0, 1730000),
      option('Tribulus Omanense', 1000, 1720000),
      option('Panda Plushie', null, 1900000),
      option('Jaguar Plushie', 190, 500000),
    ];
    final tied = [option('Lion Plushie', 40, 1000000), option('Monkey Plushie', 900, 1000000)];

    expect(bestAlternative(options, minProfit: 500000), 'Tribulus Omanense');
    expect(bestAlternative(options.reversed, minProfit: 0), 'Tribulus Omanense');
    expect(bestAlternative(options.skip(3), minProfit: 500000), 'Jaguar Plushie');
    final allEmpty = [
      options.first,
      (item: 'Tribulus Omanense', arrival: (units: 0, margin: 0, top: 0), profit: 1720000),
    ];
    expect(bestAlternative(allEmpty, minProfit: 0), isNull);
    expect(bestAlternative(options, minProfit: 2000000), isNull);
    expect(bestAlternative(tied, minProfit: 0), 'Monkey Plushie');
    expect(bestAlternative(tied.reversed, minProfit: 0), 'Monkey Plushie');
  });

  test('Ambergris before the second sellout', () {
    final history = read('uae-ambergris-lump');
    ArrivalStock? landingAt(DateTime arrival) =>
        fly(history, quantity: 0, perSecond: null, now: utc('14:00:26'), arrival: arrival);

    final shelf = history.shelf;
    expect(landingAt(utc('16:11:58')), (units: 696, margin: 697, top: shelf));
    expect(landingAt(utc('16:11:59')), (units: 696, margin: 696, top: shelf));
    expect(landingAt(utc('16:59:00')), (units: 308, margin: 309, top: shelf));
    expect(landingAt(utc('17:36:24')), (units: 0, margin: 1, top: shelf));
  });

  test('Basalt keeps the rate from before a small refill', () {
    final history = read('haw-basalt-point');

    expect(depletionPerSecond(history, 485)! * 3600, closeTo(73.1, 0.05));
    expect(
      fly(
        history,
        quantity: 485,
        perSecond: depletionPerSecond(history, 485),
        now: utc('14:00:40'),
        arrival: utc('15:28:00'),
      ),
      (units: 379, margin: 133, top: 485),
    );
  });

  test('Pele restock not in the list', () {
    final history = read('haw-pele-charm');
    final quantity = latestReading(history, quantity: 0, quantityAt: epoch('13:55:00')).quantity;

    expect(quantity, 250);
    expect(depletionPerSecond(history, quantity)! * 3600, closeTo(77.7, 0.05));
    expect(
      fly(
        history,
        quantity: quantity,
        perSecond: depletionPerSecond(history, quantity),
        now: utc('14:06:33'),
        arrival: utc('15:35:00'),
      ),
      (units: 135, margin: 143, top: 250),
    );

    final beforeRestock = StockHistory(
      points: history.points.sublist(0, history.points.length - 1),
      lastEmpty: history.lastEmpty,
      lastRestock: history.lastRestock,
      restockElapsed: history.restockElapsed,
      selloutElapsed: history.selloutElapsed,
    );
    final rate = depletionPerSecond(beforeRestock, 250);
    expect(depletionPerSecond(beforeRestock, 0), isNull);
    expect(rate! * 3600, closeTo(77.7, 0.05));
    expect(fly(beforeRestock, quantity: 250, perSecond: rate, now: utc('14:06:33'), arrival: utc('15:34:33')), (
      units: 136,
      margin: 142,
      top: 250,
    ));
  });

  test('Pele empty in the list first', () {
    final history = read('haw-pele-charm');
    final latest = latestReading(history, quantity: 0, quantityAt: epoch('14:05:00'));
    final restock = withCurrentQuantity(forecastRestock(history, utc('14:06:33')), latest);

    expect(latest, (at: epoch('14:05:00'), quantity: 0));
    expect(restock.state, RestockState.expected);
    expect(restock.at!.toUtc(), utc('14:05:00').add(restock.delay));
    expect(
      stockOnArrival(
        quantity: 0,
        perSecond: depletionPerSecond(history, 0),
        now: utc('14:06:33'),
        arrival: utc('15:35:00'),
        history: history,
        restock: restock,
      ),
      (units: 0, margin: 0, top: 0),
    );
  });

  test('Ketamine no longer restocked arrives empty', () {
    final history = read('arg-ketamine');
    final lastEmpty = DateTime.fromMillisecondsSinceEpoch(history.lastEmpty * 1000);
    ArrivalStock? landing(DateTime now) =>
        fly(history, quantity: 0, perSecond: null, now: now, arrival: now.add(const Duration(minutes: 110)));

    expect(landing(utc('14:52:00')), (units: 0, margin: 0, top: 0));
    expect(landing(lastEmpty.add(notSeenEmptyFor)), (units: 0, margin: 0, top: 0));
    expect(landing(lastEmpty.add(notSeenEmptyFor - const Duration(seconds: 1))), isNull);
  });

  test('Tear Gas cycles several times before landing', () {
    final history = read('arg-tear-gas');
    ArrivalStock? landingAt(DateTime arrival) =>
        fly(history, quantity: 0, perSecond: null, now: utc('14:52:00'), arrival: arrival);

    expect(landingAt(utc('15:03:28')), (units: 18, margin: 18, top: 100));
    for (final landing in [utc('15:03:29'), utc('15:08:10'), utc('16:42:00')]) {
      expect(landingAt(landing), (units: 50, margin: 50, top: 100), reason: '$landing');
    }
  });

  test('Monkey Plushie may restock again before landing', () {
    final history = read('arg-monkey-plushie');
    final latest = latestReading(history, quantity: 0, quantityAt: epoch('14:52:00'));
    final restock = withCurrentQuantity(forecastRestock(history, utc('14:52:30')), latest);
    ArrivalStock? landingAt(DateTime arrival) => stockOnArrival(
      quantity: 0,
      perSecond: null,
      now: utc('14:52:30'),
      arrival: arrival,
      history: history,
      restock: restock,
    );

    expect(landingAt(utc('15:42:51')), (units: 1250, margin: 1250, top: 2500));
    expect(landingAt(utc('16:05:00')), (units: 1250, margin: 1250, top: 2500));
  });

  test('Monkey Plushie restock newer than the list', () {
    final history = read('arg-monkey-plushie');

    expect(latestReading(history, quantity: 0, quantityAt: epoch('14:50:00')), (at: epoch('14:51:01'), quantity: 2500));
    expect(latestReading(history, quantity: 0, quantityAt: epoch('14:52:00')), (at: epoch('14:52:00'), quantity: 0));
  });

  test('Chalcedony too wide for a departure time', () {
    final history = read('arg-chalcedony-point');
    final restock = forecastRestock(history, utc('14:02:05'));

    final window = wideRestockWindow(restock, utc('14:02:05'))!;
    expect(window.from.toUtc(), utc('20:06:22'));
    expect(window.to.toUtc(), DateTime.parse('2026-11-28T14:49:50Z'));
    final end = DateTime.parse('2026-11-28T14:49:50Z');
    expect(
      wideRestockWindow(restock, end.subtract(const Duration(seconds: 1)))?.from,
      end.subtract(const Duration(seconds: 1)),
    );
    expect(wideRestockWindow(restock, end), isNull);
    expect(
      wideRestockWindow(withCurrentQuantity(restock, (at: epoch('14:02:00'), quantity: 5)), utc('14:02:05')),
      isNull,
    );
    expect(restock.confidence, 80);
    expect(
      arrivesEmpty(fly(history, quantity: 0, perSecond: null, now: utc('14:02:05'), arrival: utc('15:52:00'))),
      isTrue,
    );

    ({DateTime? leaveAt, DateTime? emptyAt}) leaveFor(DateTime arrival) => whenToLeave(
      itemForecast(history, quantity: 0, quantityAt: epoch('14:02:00'), now: utc('14:02:05'), arrival: arrival),
      now: utc('14:02:05'),
      arrival: arrival,
    );
    expect(leaveFor(utc('15:52:00')), (leaveAt: null, emptyAt: null));
    expect(leaveFor(DateTime.parse('2026-11-28T02:00:00Z')), (leaveAt: null, emptyAt: null));
  });

  test('Large Suitcase unchanged for a flight', () {
    final history = read('haw-large-suitcase');
    ArrivalStock? landingAt(DateTime arrival) =>
        fly(history, quantity: 49, perSecond: depletionPerSecond(history, 49), now: utc('14:06:33'), arrival: arrival);

    expect(landingAt(utc('15:35:00')), (units: 38, margin: 14, top: 49));
    expect(landingAt(utc('14:33:01')), (units: 49, margin: 0, top: 49));
    expect(landingAt(utc('14:33:02'))!.margin, greaterThan(0));
  });

  test('empty Pele leaves for the restock', () {
    final now = utc('14:06:33');
    ItemForecast pele(DateTime arrival) =>
        itemForecast(read('haw-pele-charm'), quantity: 0, quantityAt: epoch('14:05:00'), now: now, arrival: arrival);
    DateTime? leaveFor(DateTime arrival) => whenToLeave(pele(arrival), now: now, arrival: arrival).leaveAt?.toUtc();

    expect(leaveFor(utc('15:35:00')), utc('14:26:18'));
    expect(leaveFor(utc('15:54:44')), utc('14:06:34'));
    expect(leaveFor(utc('15:54:45')), now);
    expect(leaveFor(utc('12:00:00')), utc('15:54:45'));
  });

  test('Basalt in stock leaves now', () {
    final basalt = itemForecast(
      read('haw-basalt-point'),
      quantity: 485,
      quantityAt: epoch('14:05:00'),
      now: utc('14:06:33'),
      arrival: utc('15:35:00'),
    );

    expect(whenToLeave(basalt, now: utc('14:06:33'), arrival: utc('15:35:00')), (
      leaveAt: utc('14:06:33'),
      emptyAt: utc('20:44:38'),
    ));
  });

  test('no departure time when landing after the second sellout', () {
    final hourly = StockHistory(
      points: [(at: at(11, 0), quantity: 1000), (at: at(11, 10), quantity: 0)],
      lastEmpty: at(11, 10),
      lastRestock: at(11, 0),
      restockElapsed: List.filled(8, 3600),
      selloutElapsed: List.filled(8, 600),
    );
    ({DateTime? leaveAt, DateTime? emptyAt}) leaveFor(DateTime arrival) => whenToLeave(
      itemForecast(hourly, quantity: 0, quantityAt: at(11, 10), now: time(11, 20), arrival: arrival),
      now: time(11, 20),
      arrival: arrival,
    );

    // Window 12:07 to 12:13, empty again 12:23
    expect(leaveFor(time(11, 50)).leaveAt, time(11, 37));
    expect(leaveFor(time(12, 20)).leaveAt, time(11, 20));
    expect(leaveFor(time(12, 30)).leaveAt, isNull);
  });
}
