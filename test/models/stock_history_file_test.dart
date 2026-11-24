import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/models/travel/stock_history_file.dart';

import 'stock_documents.dart';

const _generatedAt = 1795791000;
final _now = DateTime.fromMillisecondsSinceEpoch(_generatedAt * 1000);

StockHistoryFile _file(Map<String, Object> items, {int generatedAt = _generatedAt}) =>
    stockHistoryFromGzip(gzipped(historyFile(items, generatedAt: generatedAt)));

void main() {
  test('same forecast as the Firestore document', () {
    final arrival = _now.add(const Duration(minutes: 40));
    for (final name in ['arg-tear-gas', 'arg-monkey-plushie', 'arg-chalcedony-point', 'uae-ambergris-lump']) {
      final fromFile = fileHistory(_file({name: historyItem(document(name))}), name, now: _now)!;
      ItemForecast forecast(StockHistory history) =>
          itemForecast(history, quantity: 0, quantityAt: _generatedAt - 60, now: _now, arrival: arrival);
      final file = forecast(fromFile);
      final firestore = forecast(read(name));

      expect(fromFile.points, read(name).points, reason: name);
      expect(file.restock, firestore.restock, reason: name);
      expect(file.perSecond, firestore.perSecond, reason: name);
      expect(file.arrival, firestore.arrival, reason: name);
    }
  });

  test('file older than 30 min goes to Firestore', () {
    final items = {'arg-tear-gas': historyItem(document('arg-tear-gas'))};
    final edge = _generatedAt - stockHistoryMaxAge.inSeconds;

    expect(fileHistory(_file(items, generatedAt: edge), 'arg-tear-gas', now: _now), isNotNull);
    expect(fileHistory(_file(items, generatedAt: edge - 1), 'arg-tear-gas', now: _now), isNull);
  });

  test('missing country or item goes to Firestore', () {
    final file = _file({'arg-tear-gas': historyItem(document('arg-tear-gas'))});

    expect(fileHistory(null, 'arg-tear-gas', now: _now), isNull);
    expect(fileHistory(file, 'arg-Xanax', now: _now), isNull);
  });

  test('broken items are left out, the rest kept', () {
    final good = historyItem(document('arg-tear-gas'));
    final file = _file({
      'arg-tear-gas': good,
      'arg-Ketamine': {...good, 'last_empty': null},
      'arg-Monkey Plushie': {...good, 'points': 'none'},
    });

    expect(file.items.keys, ['arg-tear-gas']);
  });

  test('broken file throws', () {
    expect(() => stockHistoryFromGzip(Uint8List.fromList([1, 2, 3])), throwsFormatException);
    expect(() => stockHistoryFromGzip(gzipped('{"format": 1, "generated_at": 1}')), throwsFormatException);
    expect(() => stockHistoryFromGzip(gzipped('[]')), throwsFormatException);
  });
}
