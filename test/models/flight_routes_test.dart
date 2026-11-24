import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/flight_routes.dart';
import 'package:torn_pda/models/travel/stock_events.dart';

import 'stock_documents.dart';

Uint8List _file(String list, List<Map<String, Object>> rows) =>
    gzipped(jsonEncode({'format': 1, 'generated_at': stockFileDate, list: rows}));

void main() {
  test('routes keep the count from five planes', () {
    const cases = [
      (destination: 'jap', count: 12, route: (place: 'Japan', count: 12)),
      (destination: 'uni', count: 5, route: (place: 'United Kingdom', count: 5)),
      (destination: 'mex', count: 4, route: (place: 'Mexico', count: null)),
      (destination: 'uae', count: 'few', route: (place: 'UAE', count: null)),
      (destination: 'torn', count: 30, route: (place: 'Torn', count: 30)),
      (destination: 'mars', count: 9, route: null),
      (destination: 'can', count: 0, route: null),
      (destination: 'can', count: 'many', route: null),
    ];
    for (final c in cases) {
      final routes = flightRoutesFromFile(
        _file('routes', [
          {'destination': c.destination, 'count': c.count},
        ]),
      ).routes;
      expect(routes, [?c.route], reason: '$c');
    }
  });

  test('only restocks and empty shelves pulse, the latest per country', () {
    final now = DateTime.fromMillisecondsSinceEpoch(stockFileDate * 1000);
    final events = stockEventsFromFile(
      _file('events', [
        {'type': 'restock', 'country': 'jap', 'id': 206, 'ts': stockFileDate - 500, 'quantity': 900},
        {'type': 'empty', 'country': 'jap', 'id': 206, 'ts': stockFileDate - 60},
        {'type': 'restock', 'country': 'mex', 'id': 258, 'ts': stockFileDate - 120, 'drip': true},
        {'type': 'empty', 'country': 'can', 'id': 197, 'ts': stockFileDate - 601},
        {'type': 'new_item', 'country': 'chi', 'id': 1, 'ts': stockFileDate - 30},
        {'type': 'new_price', 'country': 'swi', 'id': 2, 'ts': stockFileDate - 30, 'cost': 10},
      ]),
    );

    expect(stockPulses(events, now), {'Japan': StockPulse.empty, 'Mexico': StockPulse.restock});
  });
}
