import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/appwidget/appwidget_restocks.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/utils/remote_files.dart';

ForeignStock stock(String country, String name, int quantity, int updated) =>
    ForeignStock(id: 1, name: name, quantity: quantity, cost: 10, countryCode: country)..timestamp = updated;

void main() {
  final stocks = {
    'arg-Cannabis': stock('arg', 'Cannabis', 2028, 1200),
    'arg-Ceibo Flower': stock('arg', 'Ceibo Flower', 255, 1200),
    'uni-Heavy Machine Gun': stock('uni', 'Heavy Machine Gun', 5, 1100),
  };

  test('only watched items in the file, by country and name', () {
    final rows = appWidgetRestockRows(stocks, [
      'uni-Heavy Machine Gun',
      'arg-Cannabis',
      'jap-Gone',
      'arg-Ceibo Flower',
    ]);

    expect(rows.map((row) => '${row['country']} ${row['name']} ${row['stale_at']}'), [
      'Argentina Cannabis 1800',
      'Argentina Ceibo Flower 1800',
      'UK Heavy Machine Gun 1700',
    ]);
  });

  test('backup sources key their stocks like our file', () {
    final yata = foreignStockInModelFromJson(
      '{"stocks": {"jap": {"update": 900, "stocks": [{"id": 206, "name": "Xanax", "quantity": 0, "cost": 1}]}}}',
    );
    final rows = appWidgetRestockRows(stocksByCodeName(yata), ['jap-Xanax']);

    expect(rows.single['country'], 'Japan');
    expect(rows.single['code_name'], 'jap-Xanax');
  });

  test('backup only when our file does not answer', () {
    expect(restockBackupDue(TimeoutException('slow')), isTrue);
    expect(restockBackupDue(const SocketException('blocked')), isTrue);
    expect(restockBackupDue(const HttpStatusException(503)), isTrue);
    expect(restockBackupDue(const HttpStatusException(403)), isFalse);
    expect(restockBackupDue(const FormatException('unknown items file')), isFalse);
  });

  group('restock times', () {
    final now = DateTime.fromMillisecondsSinceEpoch(10000 * 1000);
    final history = restockHistoryFromGzip(
      Uint8List.fromList(
        gzip.encode(
          utf8.encode(
            jsonEncode({
              'format': 1,
              'generated_at': 9000,
              'items': {
                'jap-Xanax': {'next_restock': 10600, 'restock_spread': 300, 'reliability': 80},
                'jap-Cherry Blossom': {'next_restock': null, 'restock_spread': null, 'reliability': null},
                'jap-Fan': {'next_restock': 10900, 'restock_spread': 600, 'reliability': 40},
                'jap-Sake': {'next_restock': 20000, 'restock_spread': 7201, 'reliability': 30},
              },
            }),
          ),
        ),
      ),
    );
    final rows = [
      {'code_name': 'jap-Xanax', 'quantity': 0},
      {'code_name': 'jap-Cherry Blossom', 'quantity': 0},
      {'code_name': 'jap-Fan', 'quantity': 12, 'restock_at': 10300, 'restock_spread': 600, 'reliability': 40},
      {'code_name': 'jap-Sake', 'quantity': 0},
      {'code_name': 'mex-Dahlia', 'quantity': 0},
    ];

    test('files only for countries with an empty item', () {
      expect(restockHistoryCountries(rows), {'jap', 'mex'});
    });

    test('empty items with a forecast get it, the rest lose it', () {
      final timed = withRestockTimes(rows, {'jap': history}, now: now);

      expect(timed.map((row) => '${row['code_name']} ${row['restock_at']} ${row['restock_from']}'), [
        'jap-Xanax 10600 null',
        'jap-Cherry Blossom null null',
        'jap-Fan null null',
        'jap-Sake 20000 12799',
        'mex-Dahlia null null',
      ]);
      expect(timed.first['restock_spread'], 300);
      expect(timed.first['reliability'], 80);
    });

    test('an old history file shows no time', () {
      final timed = withRestockTimes(rows, {'jap': history}, now: now.add(const Duration(minutes: 30)));
      expect(timed.first['restock_at'], isNull);
    });
  });

  group('notice against the file', () {
    final japan = {
      'jap-Xanax': stock('jap', 'Xanax', 0, 1000),
      'jap-Fan': stock('jap', 'Fan', 4, 1050),
      'mex-Dahlia': stock('mex', 'Dahlia', 9, 2000),
    };

    test('a country read before the restock is ahead of the file', () {
      expect(restockNoticeAhead(japan, (codeName: 'jap-Xanax', ts: 1100)), isTrue);
    });

    test('a country read at or after the restock is not', () {
      expect(restockNoticeAhead(japan, (codeName: 'jap-Xanax', ts: 1050)), isFalse);
      expect(restockNoticeAhead(japan, (codeName: 'mex-Dahlia', ts: 1100)), isFalse);
    });

    test('a country missing from the file is ahead of it', () {
      expect(restockNoticeAhead(japan, (codeName: 'can-Quartz Point', ts: 1)), isTrue);
    });

    test('the ts comes as text and bad data gives no notice', () {
      expect(restockNoticeFromData({'code_name': 'jap-Xanax', 'ts': '1100'}), (codeName: 'jap-Xanax', ts: 1100));
      expect(restockNoticeFromData({'code_name': 'jap-Xanax'}), isNull);
      expect(restockNoticeFromData({'ts': '1100'}), isNull);
    });
  });

  group('server push topics', () {
    test('names are valid for FCM and match the server', () {
      expect(restockWidgetTopic('jap-Xanax'), 'restock.widget.jap-Xanax');
      expect(restockWidgetTopic('mex-Jaguar Plushie'), 'restock.widget.mex-Jaguar_Plushie');
    });

    test('only the difference is joined or left', () {
      final changes = restockTopicChanges(['a', 'b', 'c'], ['b', 'c', 'd', 'd']);
      expect(changes.join, ['d']);
      expect(changes.leave, ['a']);
      expect(restockTopicChanges(['a'], const []).leave, ['a']);
      expect(restockTopicChanges(const [], ['a']).join, ['a']);
    });
  });
}
