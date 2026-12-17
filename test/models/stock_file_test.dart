import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/stock_file.dart';

import 'stock_documents.dart';

const _cannabis = {
  'id': 196,
  'country': 'swi',
  'name': 'Cannabis',
  'cost': 2973,
  'quantity': 412,
  'updated': 1795854358,
  'restock': 1795854358,
  'sellout': 0,
  'source': 'yata',
};

void main() {
  test('file becomes the stock model', () {
    final file = stockFileFromGzip(gzipped(stockFile({'jap-Xanax': xanax, 'swi-Cannabis': _cannabis})));
    final model = stockModel(file.stocks.values);

    expect(basketStocks(model, null, 'swi'), [
      (itemId: 196, codeName: 'swi-Cannabis', cost: 2973, marketValue: null, quantity: 412, quantityAt: 1795854358),
    ]);
    expect(basketStocks(model, null, 'jap').single.codeName, 'jap-Xanax');
    expect(model.countries!['jap']!.update, 1795854363);
  });

  test('broken items are left out, the rest kept', () {
    final file = stockFileFromGzip(
      gzipped(
        stockFile({
          'jap-Xanax': xanax,
          'xxx-Xanax': {...xanax, 'country': 'xxx'},
          'jap-': {...xanax, 'name': ''},
          'swi-Cannabis': {..._cannabis, 'cost': null},
        }),
      ),
    );

    expect(file.stocks.keys, ['jap-Xanax']);
    expect(file.generatedAt, stockFileDate);
  });

  group('newest of the two files', () {
    final sake = {...xanax, 'id': 294, 'name': 'Sake'};
    final firebase = gzipped(stockFile({'jap-Xanax': xanax, 'jap-Sake': sake, 'swi-Cannabis': _cannabis}));
    final now = DateTime.fromMillisecondsSinceEpoch(stockFileDate * 1000);

    test('each country comes whole from the newer file', () {
      final worker = gzipped(
        stockFile({
          'jap-Xanax': {...xanax, 'quantity': 7, 'updated': 1795854500},
          'mex-Dahlia': {..._cannabis, 'id': 260, 'country': 'mex', 'name': 'Dahlia', 'updated': 1795850000},
        }, generatedAt: stockFileDate + 60),
      );

      final file = newestStockFile(firebase: firebase, worker: worker, now: now)!;

      expect(file.stocks.keys, unorderedEquals(['swi-Cannabis', 'jap-Xanax', 'mex-Dahlia']));
      expect(file.stocks['jap-Xanax']!.quantity, 7);
      expect(file.generatedAt, stockFileDate + 60);
    });

    test('a tie keeps Firebase', () {
      final worker = gzipped(
        stockFile({
          'jap-Xanax': {...xanax, 'quantity': 7},
        }),
      );

      final file = newestStockFile(firebase: firebase, worker: worker, now: now)!;

      expect(file.stocks['jap-Xanax']!.quantity, xanax['quantity']);
      expect(file.stocks.keys, contains('jap-Sake'));
    });

    test('an old file counts as missing', () {
      final old = gzipped(stockFile({'jap-Xanax': xanax, 'swi-Cannabis': _cannabis}, generatedAt: stockFileDate - 601));
      final worker = gzipped(
        stockFile({
          'jap-Xanax': {...xanax, 'quantity': 7, 'updated': 1795854000},
        }),
      );

      final file = newestStockFile(firebase: old, worker: worker, now: now)!;

      expect(file.stocks.keys, ['jap-Xanax']);
      expect(file.stocks['jap-Xanax']!.quantity, 7);
      expect(newestStockFile(firebase: old, worker: null, now: now), isNull);
    });

    test('a broken or missing file leaves the other whole', () {
      final broken = Uint8List.fromList([1, 2, 3]);
      final undated = gzipped(stockFile({'jap-Xanax': xanax}, generatedAt: null));

      expect(newestStockFile(firebase: firebase, worker: broken, now: now)!.stocks.keys, [
        'jap-Xanax',
        'jap-Sake',
        'swi-Cannabis',
      ]);
      expect(newestStockFile(firebase: undated, worker: firebase, now: now)!.stocks.keys, hasLength(3));
      expect(newestStockFile(firebase: null, worker: firebase, now: now)!.stocks.keys, hasLength(3));
      expect(newestStockFile(firebase: broken, worker: null, now: now), isNull);
    });
  });

  group('held file after a download', () {
    ({Uint8List file, int generatedAt}) parse(Uint8List bytes) =>
        (file: bytes, generatedAt: stockFileFromGzip(bytes).generatedAt);
    final first = gzipped(stockFile({'jap-Xanax': xanax}));
    final later = gzipped(stockFile({'jap-Xanax': xanax}, generatedAt: stockFileDate + 60));
    final held = (file: first, etag: 'a', generatedAt: stockFileDate);

    test('a 304 keeps the held file', () {
      expect(heldAfter(held, (bytes: null, etag: 'a'), parse), held);
    });

    test('a newer or equal file replaces it, with its etag', () {
      expect(heldAfter(held, (bytes: later, etag: 'b'), parse)!.etag, 'b');
      expect(heldAfter(held, (bytes: first, etag: 'c'), parse)!.etag, 'c');
      expect(heldAfter(null, (bytes: first, etag: 'a'), parse)!.generatedAt, stockFileDate);
    });

    test('an older file keeps the held one', () {
      final newer = (file: later, etag: 'b', generatedAt: stockFileDate + 60);
      expect(heldAfter(newer, (bytes: first, etag: 'c'), parse), newer);
    });
  });

  test('another format is refused', () {
    expect(() => stockFileFromGzip(gzipped(stockFile({'jap-Xanax': xanax}, format: 2))), throwsFormatException);
    expect(() => stockFileFromGzip(gzipped('[]')), throwsFormatException);
  });
}
