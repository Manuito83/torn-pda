import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/providers/foreign_stock_forecast_controller.dart';

import '../models/stock_documents.dart';

final ukXanaxDocument = {
  'periodicMap': {'${at(9, 30)}': 1000, '${at(9, 35)}': 900, '${at(9, 40)}': 800},
  'restockElapsed': ukXanaxRestocks,
  'lastEmpty': at(10, 0),
  'lastRestock': at(8, 0),
};

void main() {
  test('reads each item once per visit', () async {
    final reads = <String>[];
    final controller = ForeignStockForecastController(
      read: (codeName) async {
        reads.add(codeName);
        return ukXanaxDocument;
      },
    );

    await Future.wait([controller.load('UKG-Xanax'), controller.load('UKG-Xanax')]);
    await controller.load('UKG-Xanax');
    await controller.load('JAP-Sushi');

    expect(reads, ['UKG-Xanax', 'JAP-Sushi']);
  });

  test('reads again only after a failure', () async {
    var reads = 0;
    final controller = ForeignStockForecastController(
      read: (codeName) async {
        if (++reads == 1) throw Exception('offline');
        return null;
      },
    );

    await controller.load('UKG-Xanax');
    expect(controller.status('UKG-Xanax'), StockHistoryStatus.failed);
    await controller.load('UKG-Xanax');
    await controller.load('UKG-Xanax');

    expect(controller.status('UKG-Xanax'), StockHistoryStatus.missing);
    expect(reads, 2);
  });

  group('alternatives in the same country', () {
    StockAlternative option(String name, {int quantity = 1000, int profit = 500000}) =>
        (codeName: 'UKG-$name', name: name, quantity: quantity, quantityAt: at(11, 0), profit: profit);

    final options = [
      option('Xanax'),
      option('Cannabis', profit: 900000),
      option('Vicodin', profit: 2000000, quantity: 0),
      option('Ecstasy', profit: 0),
    ];

    test('reads the country once and only for an empty arrival', () async {
      final reads = <String>[];
      final controller = ForeignStockForecastController(
        read: (codeName) async {
          reads.add(codeName);
          return ukXanaxDocument;
        },
      );

      await controller.loadWithAlternatives(
        'UKG-Xanax',
        quantity: 1000,
        quantityAt: at(11, 0),
        arrival: time(11, 10),
        options: options,
        now: time(11, 0),
      );
      expect(reads, ['UKG-Xanax']);

      for (final codeName in ['UKG-Xanax', 'UKG-Ecstasy']) {
        await controller.loadWithAlternatives(
          codeName,
          quantity: 0,
          quantityAt: at(11, 0),
          arrival: time(11, 10),
          options: options,
          now: time(11, 0),
        );
      }
      expect(reads, ['UKG-Xanax', 'UKG-Cannabis', 'UKG-Vicodin', 'UKG-Ecstasy']);
    });

    test('no retry keeps failed reads', () async {
      final reads = <String>[];
      final controller = ForeignStockForecastController(
        read: (codeName) async {
          reads.add(codeName);
          if (codeName != 'UKG-Xanax') throw Exception('offline');
          return ukXanaxDocument;
        },
      );
      Future<void> open({bool retry = true}) => controller.loadWithAlternatives(
        'UKG-Xanax',
        quantity: 0,
        quantityAt: at(11, 0),
        arrival: time(11, 10),
        options: options,
        now: time(11, 0),
        retry: retry,
      );

      await open();
      await open(retry: false);
      await open(retry: false);
      expect(reads, hasLength(4));

      await open();
      expect(reads, hasLength(7));
    });

    test('shows pending and failed country reads', () async {
      final pending = Completer<Map<String, dynamic>?>();
      final controller = ForeignStockForecastController(
        read: (codeName) => switch (codeName) {
          'UKG-Xanax' => Future.value(ukXanaxDocument),
          'UKG-Cannabis' => pending.future,
          _ => Future.error(Exception('offline')),
        },
      );
      AlternativeSearch search() => controller.alternative(
        'UKG-Xanax',
        quantity: 0,
        quantityAt: at(11, 0),
        arrival: time(11, 10),
        options: options,
        now: time(11, 0),
      )!;

      final loading = controller.loadWithAlternatives(
        'UKG-Xanax',
        quantity: 0,
        quantityAt: at(11, 0),
        arrival: time(11, 10),
        options: options,
        now: time(11, 0),
      );
      await pumpEventQueue();
      expect((search().loading, search().failed, search().best), (true, true, null));

      pending.complete(ukXanaxDocument);
      await loading;
      expect((search().loading, search().failed, search().best?.name), (false, true, 'Cannabis'));
    });

    test('picks the most profitable item that does not arrive empty', () async {
      final controller = ForeignStockForecastController(read: (codeName) async => ukXanaxDocument);
      final arrival = time(11, 10);

      AlternativeSearch? search(int quantity) => controller.alternative(
        'UKG-Xanax',
        quantity: quantity,
        quantityAt: at(11, 0),
        arrival: arrival,
        options: options,
        now: time(11, 0),
      );
      expect(search(0), isNull);

      await controller.loadWithAlternatives(
        'UKG-Xanax',
        quantity: 0,
        quantityAt: at(11, 0),
        arrival: arrival,
        options: options,
        now: time(11, 0),
      );

      expect(search(0)!.forecast?.arrival, (units: 800, margin: 250, top: 1000));
      expect(search(1000), isNull);
    });
  });

  test('gives the forecast of a read document', () async {
    final controller = ForeignStockForecastController(read: (codeName) async => ukXanaxDocument);
    ItemForecast? forecast() =>
        controller.forecast('UKG-Xanax', quantity: 0, quantityAt: at(11, 0), arrival: time(12, 30), now: time(11, 0));
    expect(forecast(), isNull);

    await controller.load('UKG-Xanax');
    final result = forecast()!;

    expect(controller.status('UKG-Xanax'), StockHistoryStatus.ready);
    expect(result.restock.state, RestockState.expected);
    expect(result.restock.at, time(11, 59, 55));
    expect(result.perSecond, closeTo(200 / 600, 1e-9));
  });
}
