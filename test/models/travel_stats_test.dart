import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/travel_stats.dart';

import 'stock_documents.dart';

Map<String, Object?> _country({int flights = 0, double? rate, Object? stay, List<Object> bought = const []}) => {
  'flights': flights,
  'flights_per_hour': rate,
  'stay': stay,
  'bought': bought,
  'fastest_sellout': null,
  'best_profit': <Object>[],
};

TravelStats? _read({Map<String, Object?> total = const {}, Map<String, Object?> countries = const {}}) =>
    travelStatsFromFile(
      gzipped(
        jsonEncode({
          'format': 1,
          'generated_at': stockFileDate,
          'stats': {'since': stockFileDate - 86400, 'market_at': null, 'total': total, 'countries': countries},
        }),
      ),
    );

void main() {
  test('places with something to show, busiest first', () {
    final stats = _read(
      total: {
        'flights': 300,
        'flights_per_hour': 12.5,
        'by_hour': [for (var hour = 0; hour < 24; hour++) hour == 19 ? 40 : 10],
        'fastest_sellout': {'id': 206, 'name': 'Xanax', 'country': 'jap', 'seconds': 63, 'quantity': 858},
      },
      countries: {
        'jap': _country(flights: 80, rate: 3.3, stay: {'samples': 40, 'average': 900, 'median': 262}),
        'mex': _country(
          flights: 200,
          rate: 8.3,
          bought: [
            {'id': 258, 'name': 'Jaguar Plushie', 'per_day': 53344, 'days': 3},
            {'id': 260, 'per_day': 10, 'days': 3},
          ],
        ),
        'can': _country(flights: 5),
        'mars': _country(flights: 900, rate: 40),
      },
    )!;

    expect(stats.flightsPerHour, 12.5);
    expect(stats.busiestHour, 19);
    expect(stats.fastestSellout, (name: 'Xanax', place: 'Japan', seconds: 63, quantity: 858));
    expect([for (final p in stats.places) p.place], ['Mexico', 'Japan']);
    expect(stats.places.first.bought, [(name: 'Jaguar Plushie', perDay: 53344)]);
    expect((stats.places.last.medianStay, stats.places.last.averageStay), (262, 900));
  });

  test('nothing to show reads as no stats', () {
    expect(_read(countries: {'can': _country(flights: 5)}), isNull);
  });

  test('stays read in seconds, minutes or hours', () {
    expect([statsSpan(45), statsSpan(185), statsSpan(3900)], ['45s', '3m 05s', '1h 05m']);
  });
}
