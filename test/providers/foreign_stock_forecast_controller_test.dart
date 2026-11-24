import 'dart:async';
import 'dart:typed_data';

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

  test('one file per country, Firestore for the rest', () async {
    final files = <String>[];
    final documents = <String>[];
    final nowSeconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final controller = ForeignStockForecastController(
      useFile: () => true,
      readFile: (path, etag) async {
        files.add(path);
        if (path == 'stocks/history/jap.json.gz') return (bytes: gzipped('broken'), etag: '');
        if (path != 'stocks/history/arg.json.gz') throw Exception('404');
        final items = {'arg-tear-gas': historyItem(document('arg-tear-gas'))};
        return (bytes: gzipped(historyFile(items, generatedAt: nowSeconds)), etag: 'a');
      },
      read: (codeName) async {
        documents.add(codeName);
        return ukXanaxDocument;
      },
    );

    await Future.wait([
      for (final codeName in ['arg-tear-gas', 'arg-Ketamine', 'jap-Xanax', 'jap-Sushi', 'mex-Dahlia'])
        controller.load(codeName),
    ]);
    await controller.load('arg-tear-gas');

    expect(files, ['stocks/history/arg.json.gz', 'stocks/history/jap.json.gz', 'stocks/history/mex.json.gz']);
    expect(documents, ['arg-Ketamine', 'jap-Xanax', 'jap-Sushi', 'mex-Dahlia']);
    expect(controller.status('arg-tear-gas'), StockHistoryStatus.ready);
  });

  group('file every 10 min', () {
    final start = DateTime.utc(2026, 11, 27, 12);
    final startSeconds = start.millisecondsSinceEpoch ~/ 1000;
    final tearGas = historyItem(document('arg-tear-gas'));
    late DateTime clock;
    late List<String> etags;
    late List<String> documents;
    late bool firestoreDown;
    late Future<({Uint8List? bytes, String etag})> Function() next;

    setUp(() {
      clock = start;
      etags = [];
      documents = [];
      firestoreDown = false;
    });

    ForeignStockForecastController controller() => ForeignStockForecastController(
      useFile: () => true,
      now: () => clock,
      readFile: (path, etag) {
        etags.add(etag);
        return next();
      },
      read: (codeName) async {
        documents.add(codeName);
        if (firestoreDown) throw Exception('offline');
        return ukXanaxDocument;
      },
    );

    Future<({Uint8List? bytes, String etag})> Function() serve(
      Map<String, Object> items, {
      required int generatedAt,
      String etag = 'a',
    }) =>
        () async => (bytes: gzipped(historyFile(items, generatedAt: generatedAt)), etag: etag);

    int? lastEmpty(ForeignStockForecastController forecasts) => forecasts
        .forecast('arg-tear-gas', quantity: 0, quantityAt: startSeconds, arrival: clock, now: clock)
        ?.history
        .lastEmpty;

    test('asks again at 10 min, a 304 keeps the copy', () async {
      final forecasts = controller();
      next = serve({'arg-tear-gas': tearGas}, generatedAt: startSeconds);
      await forecasts.load('arg-tear-gas');

      clock = start.add(const Duration(minutes: 9, seconds: 59));
      await forecasts.load('arg-tear-gas');
      expect(etags, ['']);

      clock = start.add(const Duration(minutes: 10));
      next = () async => (bytes: null, etag: 'a');
      await forecasts.load('arg-tear-gas');

      expect(etags, ['', 'a']);
      expect(forecasts.status('arg-tear-gas'), StockHistoryStatus.ready);
      expect(lastEmpty(forecasts), tearGas['last_empty']);
      expect(documents, isEmpty);
    });

    test('an older R2 file does not replace the newer one', () async {
      final forecasts = controller();
      next = serve({'arg-tear-gas': tearGas}, generatedAt: startSeconds);
      await forecasts.load('arg-tear-gas');

      clock = start.add(const Duration(minutes: 10));
      next = serve(
        {
          'arg-tear-gas': {...tearGas, 'last_empty': 1},
        },
        generatedAt: startSeconds - 60,
        etag: 'old',
      );
      await forecasts.load('arg-tear-gas');
      expect(lastEmpty(forecasts), tearGas['last_empty']);

      clock = start.add(const Duration(minutes: 20));
      next = () async => (bytes: null, etag: 'a');
      await forecasts.load('arg-tear-gas');
      expect(etags, ['', 'a', 'a']);
    });

    test('a failure keeps the history and waits 10 min', () async {
      final forecasts = controller();
      next = serve({'arg-tear-gas': tearGas}, generatedAt: startSeconds);
      await forecasts.load('arg-tear-gas');

      clock = start.add(const Duration(minutes: 40));
      next = () async => throw Exception('offline');
      firestoreDown = true;
      await forecasts.load('arg-tear-gas');
      expect(forecasts.status('arg-tear-gas'), StockHistoryStatus.ready);
      expect(lastEmpty(forecasts), tearGas['last_empty']);

      clock = start.add(const Duration(minutes: 49, seconds: 59));
      await forecasts.load('arg-tear-gas');
      expect((etags.length, documents.length), (2, 1));

      clock = start.add(const Duration(minutes: 50));
      await forecasts.load('arg-tear-gas');
      expect((etags.length, documents.length), (3, 2));
    });

    test('an item read from Firestore tries the file again', () async {
      final forecasts = controller();
      next = serve({}, generatedAt: startSeconds);
      await forecasts.load('arg-tear-gas');
      expect(lastEmpty(forecasts), ukXanaxDocument['lastEmpty']);

      clock = start.add(const Duration(minutes: 10));
      next = () async => (bytes: null, etag: 'a');
      await forecasts.load('arg-tear-gas');
      expect(lastEmpty(forecasts), ukXanaxDocument['lastEmpty']);

      clock = start.add(const Duration(minutes: 20));
      next = serve({'arg-tear-gas': tearGas}, generatedAt: startSeconds + 1200, etag: 'b');
      await forecasts.load('arg-tear-gas');

      expect(lastEmpty(forecasts), tearGas['last_empty']);
      expect(documents, ['arg-tear-gas']);
      expect(etags, ['', 'a', 'a']);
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
