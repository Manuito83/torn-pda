import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/stock_file.dart';
import 'package:torn_pda/models/travel/stock_sources.dart';
import 'package:torn_pda/utils/remote_files.dart';

import 'stock_documents.dart';

final _generated = DateTime.fromMillisecondsSinceEpoch(stockFileDate * 1000);

void main() {
  test('order follows the switch and the player', () {
    const pda = StockSource.tornPda;
    const yata = StockSource.yata;
    const prometheus = StockSource.prometheus;
    const cases = [
      (fileOption: true, filePicked: true, preferred: 'yata', order: [pda, yata, prometheus]),
      (fileOption: true, filePicked: true, preferred: 'prometheus', order: [pda, prometheus, yata]),
      (fileOption: true, filePicked: false, preferred: 'yata', order: [yata, pda, prometheus]),
      (fileOption: true, filePicked: false, preferred: 'prometheus', order: [prometheus, pda, yata]),
      (fileOption: false, filePicked: true, preferred: 'yata', order: [yata, prometheus]),
    ];
    for (final c in cases) {
      expect(
        stockSources(fileOption: c.fileOption, filePicked: c.filePicked, preferred: c.preferred),
        c.order,
        reason: '$c',
      );
    }
  });

  test('file is used up to 10 minutes old', () {
    final cases = [
      (now: _generated, used: true),
      (now: _generated.add(stockFileMaxAge), used: true),
      (now: _generated.add(stockFileMaxAge + const Duration(seconds: 1)), used: false),
      (now: _generated.subtract(const Duration(minutes: 2)), used: true),
    ];
    for (final c in cases) {
      final model = stockSourceModel(StockSource.tornPda, gzipped(stockFile({'jap-Xanax': xanax})), now: c.now);
      expect(model != null, c.used, reason: '${c.now}');
    }
  });

  test('file keeps each item time and its own date', () {
    final model = stockSourceModel(
      StockSource.tornPda,
      gzipped(
        stockFile({
          'jap-Xanax': xanax,
          'jap-Sake': {...xanax, 'id': 294, 'name': 'Sake', 'updated': 1795854100},
        }),
      ),
      now: _generated,
    )!;

    expect(model.timestamp, stockFileDate);
    expect(model.countries!['jap']!.stocks!.map((s) => s.timestamp), [1795854363, 1795854100]);
  });

  test('empty or undated file is not used', () {
    expect(stockSourceModel(StockSource.tornPda, gzipped(stockFile({})), now: _generated), isNull);
    expect(
      () => stockSourceModel(
        StockSource.tornPda,
        gzipped(stockFile({'jap-Xanax': xanax}, generatedAt: null)),
        now: _generated,
      ),
      throwsFormatException,
    );
  });

  test('YATA stocks take their country time', () {
    final body = jsonEncode({
      'stocks': {
        'jap': {
          'update': 1795854000,
          'stocks': [
            {'id': 206, 'name': 'Xanax', 'quantity': 120, 'cost': 707852},
          ],
        },
      },
      'timestamp': 1795854050,
    });
    final model = stockSourceModel(StockSource.yata, Uint8List.fromList(utf8.encode(body)), now: _generated)!;

    expect(model.timestamp, 1795854050);
    expect(model.countries!['jap']!.stocks!.single.timestamp, 1795854000);
  });

  test('each country shows the source of its newest record', () {
    final file = stockFileFromGzip(
      gzipped(
        stockFile({
          'jap-Xanax': xanax,
          'jap-Sake': {...xanax, 'id': 294, 'name': 'Sake', 'updated': 1795854400, 'source': 'worker'},
          'swi-Cannabis': {...xanax, 'id': 196, 'country': 'swi', 'name': 'Cannabis', 'source': 'yata'},
          'can-Lily': {...xanax, 'id': 260, 'country': 'can', 'name': 'Lily', 'source': 'other'},
          'mex-Plushie': {...xanax, 'id': 261, 'country': 'mex', 'name': 'Plushie', 'source': null},
        }),
      ),
    );
    for (final stock in file.stocks.values) {
      stock.country = CountryHelper.fromCode(stock.countryCode);
    }

    expect(countryOrigins(file.stocks.values).map((o) => (o.country, o.source, o.updated)), [
      (CountryName.JAPAN, StockSource.tornPda, 1795854400),
      (CountryName.SWITZERLAND, StockSource.yata, 1795854363),
      (CountryName.CANADA, null, 1795854363),
      (CountryName.MEXICO, null, 1795854363),
    ]);
  });

  test('sources sorted by countries given, ties in enum order', () {
    const y = StockSource.yata;
    const p = StockSource.prometheus;
    const w = StockSource.tornPda;

    expect(sourcesByCountries([p, p, y, w, p, y, null]), [p, y, w]);
    expect(sourcesByCountries([p, y, w]), [w, y, p]);
    expect(sourcesByCountries([y, p, p, y]), [y, p]);
    expect(sourcesByCountries([y]), [y]);
    expect(sourcesByCountries([null, null]), isEmpty);
  });

  test('database stocks need a date', () {
    final model = stockDatabaseModel({
      'a': {'country': 'Japan', 'name': 'Xanax', 'quantity': 120, 'id': 206, 'cost': 707852, 'lastUpdated': 1795854000},
      'b': {'country': 'Japan', 'name': 'Sake', 'id': 294, 'cost': 1000, 'lastUpdated': 1795854100},
      'c': {'country': 'Japan', 'name': 'Old', 'quantity': 5, 'id': 1, 'cost': 1},
      'd': {'country': 'Japan', 'name': '', 'quantity': 5, 'id': 2, 'cost': 1, 'lastUpdated': 1795854100},
    });

    expect(model.timestamp, 1795854100);
    expect(model.countries!.keys, ['jap']);
    expect(model.countries!['jap']!.update, 1795854100);
    expect(model.countries!['jap']!.stocks!.map((s) => (s.name, s.quantity, s.timestamp)), [
      ('Xanax', 120, 1795854000),
      ('Sake', 0, 1795854100),
    ]);
  });

  test('a source is unreachable only on socket or TLS errors', () {
    final cases = <(Object?, bool)>[
      (const SocketException('reset'), true),
      (const HandshakeException('tls'), true),
      (TimeoutException('slow'), false),
      (http.ClientException('closed'), false),
      (const HttpStatusException(503), false),
      (const FormatException('broken file'), false),
      (null, false),
    ];
    for (final (error, unreachable) in cases) {
      expect(stockSourceUnreachable(error), unreachable);
    }
  });

  group('real connections', () {
    late ServerSocket silent;
    final held = <Socket>[];
    final client = stockHttpClient(const Duration(milliseconds: 500));

    setUp(() async {
      silent = await ServerSocket.bind('127.0.0.1', 0);
      silent.listen(held.add);
    });

    tearDown(() async {
      for (final socket in held) {
        socket.destroy();
      }
      held.clear();
      await silent.close();
    });

    tearDownAll(client.close);

    Future<Object?> failure(String url) async {
      try {
        await client.get(Uri.parse(url)).timeout(const Duration(seconds: 2));
        return null;
      } catch (e) {
        return e;
      }
    }

    test('a server that accepts and never answers is not unreachable', () async {
      final error = await failure('http://127.0.0.1:${silent.port}/');
      expect(error, isA<TimeoutException>());
      expect(stockSourceUnreachable(error), false);
    });

    test('a TLS handshake that never finishes is unreachable', () async {
      final error = await failure('https://127.0.0.1:${silent.port}/');
      expect(error, isA<SocketException>());
      expect(stockSourceUnreachable(error), true);
    });

    test('a refused connection is unreachable', () async {
      final closed = await ServerSocket.bind('127.0.0.1', 0);
      final port = closed.port;
      await closed.close();
      final error = await failure('http://127.0.0.1:$port/');
      expect(stockSourceUnreachable(error), true);
    });

    test('a server that drops the request after connecting is not unreachable', () async {
      final dropper = await ServerSocket.bind('127.0.0.1', 0);
      dropper.listen((socket) async {
        await socket.first;
        socket.destroy();
      });
      final error = await failure('http://127.0.0.1:${dropper.port}/');
      await dropper.close();
      expect(error, isA<http.ClientException>());
      expect(stockSourceUnreachable(error), false);
    });
  });

  test('freshness changes at 30 minutes and 2 hours', () {
    final cases = [
      (const Duration(minutes: 29, seconds: 59), StockFreshness.fresh),
      (const Duration(minutes: 30), StockFreshness.aging),
      (const Duration(hours: 1, minutes: 59), StockFreshness.aging),
      (const Duration(hours: 2), StockFreshness.old),
      (const Duration(days: 3), StockFreshness.old),
    ];
    for (final (age, freshness) in cases) {
      expect(stockFreshness(age), freshness);
    }
  });

  group('mix', () {
    const pdaOnly = [StockSource.tornPda];

    Uint8List file(Map<String, (String source, int updated)> items) => gzipped(
      stockFile({
        for (final MapEntry(key: country, value: (source, updated)) in items.entries)
          '$country-Xanax': {...xanax, 'country': country, 'source': source, 'updated': updated},
      }),
    );

    Map<String, String?> writers(ForeignStockInModel model) => {
      for (final MapEntry(:key, :value) in model.countries!.entries) key: value.stocks!.single.source,
    };

    test('players only drops copies before countries compete', () {
      final model = stockSourceModel(
        StockSource.tornPda,
        file({'jap': ('yata', 300), 'uni': ('prometheus', 300)}),
        workerFile: file({'jap': ('worker', 100), 'uni': ('yata', 100)}),
        now: _generated,
        excluded: stockOutsideSources,
      )!;
      expect(writers(model), {'jap': 'worker'});
    });

    test('an emptied file does not date the result', () {
      final model = stockSourceModel(
        StockSource.tornPda,
        file({'jap': ('yata', 300)}),
        workerFile: gzipped(
          stockFile({
            'uni-Xanax': {...xanax, 'country': 'uni', 'source': 'worker'},
          }, generatedAt: stockFileDate - 120),
        ),
        now: _generated,
        excluded: {StockSource.yata},
      )!;
      expect(model.timestamp, stockFileDate - 120);
    });

    test('only players only reads an old worker file, dated by its records', () {
      final old = gzipped(
        stockFile({
          'jap-Xanax': {...xanax, 'country': 'jap', 'source': 'worker', 'updated': stockFileDate - 7200},
          'uni-Xanax': {...xanax, 'country': 'uni', 'source': 'yata', 'updated': stockFileDate - 3600},
        }, generatedAt: stockFileDate - 3600),
      );
      ForeignStockInModel? read(Set<StockSource> excluded) => stockSourceModel(
        StockSource.tornPda,
        file({'mex': ('prometheus', 300)}),
        workerFile: old,
        now: _generated,
        excluded: excluded,
      );

      expect(writers(read(stockOutsideSources)!), {'jap': 'worker'});
      expect(read(stockOutsideSources)!.timestamp, stockFileDate - 7200);
      expect(writers(read({StockSource.yata})!), {'mex': 'prometheus'});
    });

    test('the switch needs the worker file', () {
      const remote = {StockSource.yata};
      expect(stockExcluded(switchedOff: true, workerFile: false, remote: remote), remote);
      expect(stockExcluded(switchedOff: true, workerFile: true, remote: remote), stockOutsideSources);
    });

    test('players only with nothing of theirs is empty, not broken', () {
      final model = stockSourceModel(
        StockSource.tornPda,
        file({'jap': ('yata', 300)}),
        now: _generated,
        excluded: stockOutsideSources,
      );
      expect(model!.countries, isEmpty);
    });

    test('an excluded source leaves the file', () {
      final model = stockSourceModel(
        StockSource.tornPda,
        file({'jap': ('yata', 300), 'uni': ('prometheus', 300)}),
        workerFile: file({'mex': ('worker', 100)}),
        now: _generated,
        excluded: {StockSource.yata},
      )!;
      expect(writers(model), {'uni': 'prometheus', 'mex': 'worker'});
    });

    test('a file left without sources moves to the next one', () {
      final model = stockSourceModel(
        StockSource.tornPda,
        file({'jap': ('yata', 300)}),
        now: _generated,
        excluded: {StockSource.yata},
      );
      expect(model, null);
    });

    test('excluded sources are no reserve of Torn PDA', () {
      final picked = stockSources(fileOption: true, filePicked: true, preferred: 'yata');
      expect(stockFetchSources(picked, {StockSource.yata}), [StockSource.tornPda, StockSource.prometheus]);
      expect(stockFetchSources(picked, stockOutsideSources), pdaOnly);
    });

    test('a hand pick keeps every source', () {
      final picked = stockSources(fileOption: true, filePicked: false, preferred: 'yata');
      expect(stockFetchSources(picked, stockOutsideSources), picked);
    });

    test('Remote Config never removes player data', () {
      expect(stockMixExcluded(' YATA, prometheus ,worker,foo,'), stockOutsideSources);
      expect(stockMixExcluded(''), isEmpty);
    });

    test('the database backup drops excluded writers', () {
      final record = {'id': 206, 'cost': 1, 'lastUpdated': 1, 'name': 'Xanax'};
      final model = stockDatabaseModel(
        {
          'jap-Xanax': {...record, 'country': 'Japan', 'source': 'YATA'},
          'mex-Xanax': {...record, 'country': 'Mexico', 'source': 'Prometheus'},
        },
        excluded: {StockSource.yata},
      );
      expect(model.countries!.keys, ['mex']);
    });
  });

  test('tester list matches the player id', () {
    const cases = [
      (ids: '', player: 123, tester: false),
      (ids: '123', player: 123, tester: true),
      (ids: '1, 123 ,5', player: 123, tester: true),
      (ids: ' 123 ', player: 123, tester: true),
      (ids: '1,2,3', player: 123, tester: false),
      (ids: '1234,12', player: 123, tester: false),
      (ids: 'abc,,12x,123', player: 123, tester: true),
      (ids: 'abc,;,-', player: 123, tester: false),
      (ids: '0', player: 0, tester: false),
      (ids: '123', player: 0, tester: false),
    ];
    for (final c in cases) {
      expect(isForeignStockTester(c.ids, c.player), c.tester);
    }
  });

  test('age reads in the biggest unit', () {
    final cases = [
      (const Duration(seconds: 59), 'now'),
      (const Duration(minutes: 1), '1 min'),
      (const Duration(minutes: 59, seconds: 59), '59 min'),
      (const Duration(hours: 1), '1 hour'),
      (const Duration(hours: 23, minutes: 59), '23 hours'),
      (const Duration(days: 1), '1 day'),
      (const Duration(days: 4), '4 days'),
    ];
    for (final (age, text) in cases) {
      expect(stockAgeText(age), text);
    }
  });
}
