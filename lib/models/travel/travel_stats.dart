import 'dart:typed_data';

import 'package:torn_pda/models/travel/flight_routes.dart';
import 'package:torn_pda/models/travel/stock_file.dart';

const travelStatsFilePath = 'stocks/stats.json.gz';
const travelStatsMaxAge = Duration(hours: 3);

typedef PlaceStats = ({
  String place,
  int flights,
  double? flightsPerHour,
  int? medianStay,
  int? averageStay,
  List<({String name, int perDay})> bought,
  ({String name, int seconds, int quantity})? fastestSellout,
  List<({String name, int profit})> bestProfit,
});

typedef TravelStats = ({
  int generatedAt,
  double? flightsPerHour,
  int? busiestHour,
  ({String name, String place, int seconds, int quantity})? fastestSellout,
  List<PlaceStats> places,
});

// Null when there is nothing to show
TravelStats? travelStatsFromFile(Uint8List bytes) {
  final file = readPublishedFile<Map>(bytes, 'stats');
  final total = file.body['total'] is Map ? file.body['total'] as Map : const {};
  final countries = file.body['countries'] is Map ? file.body['countries'] as Map : const {};

  int? busiestHour;
  if (total['by_hour'] case final List hours when hours.length == 24) {
    num most = 0;
    for (var hour = 0; hour < 24; hour++) {
      if (hours[hour] case final num count when count > most) (most, busiestHour) = (count, hour);
    }
  }

  final places = [
    for (final MapEntry(:key, :value) in countries.entries)
      if ((flightPlace(key), value) case (final place?, final Map country))
        if (_placeStats(place, country) case final stats?) stats,
  ]..sort((a, b) => b.flights.compareTo(a.flights));

  final fastest = switch (total['fastest_sellout']) {
    {
      'name': final String name,
      'country': final Object code,
      'seconds': final int seconds,
      'quantity': final int quantity,
    }
        when flightPlace(code) != null =>
      (name: name, place: flightPlace(code)!, seconds: seconds, quantity: quantity),
    _ => null,
  };
  final rate = total['flights_per_hour'] is num ? (total['flights_per_hour'] as num).toDouble() : null;
  if (places.isEmpty && rate == null && fastest == null) return null;
  return (
    generatedAt: file.generatedAt,
    flightsPerHour: rate,
    busiestHour: busiestHour,
    fastestSellout: fastest,
    places: places,
  );
}

PlaceStats? _placeStats(String place, Map country) {
  List rows(String key) => country[key] is List ? country[key] as List : const [];
  final stay = country['stay'];
  final stats = (
    place: place,
    flights: country['flights'] is int ? country['flights'] as int : 0,
    flightsPerHour: country['flights_per_hour'] is num ? (country['flights_per_hour'] as num).toDouble() : null,
    medianStay: stay is Map && stay['median'] is int ? stay['median'] as int : null,
    averageStay: stay is Map && stay['average'] is int ? stay['average'] as int : null,
    bought: [
      for (final row in rows('bought'))
        if (row case {'name': final String name, 'per_day': final int perDay}) (name: name, perDay: perDay),
    ],
    fastestSellout: switch (country['fastest_sellout']) {
      {'name': final String name, 'seconds': final int seconds, 'quantity': final int quantity} => (
        name: name,
        seconds: seconds,
        quantity: quantity,
      ),
      _ => null,
    },
    bestProfit: [
      for (final row in rows('best_profit'))
        if (row case {'name': final String name, 'profit': final int profit}) (name: name, profit: profit),
    ],
  );
  final empty =
      stats.flightsPerHour == null &&
      stats.medianStay == null &&
      stats.bought.isEmpty &&
      stats.fastestSellout == null &&
      stats.bestProfit.isEmpty;
  return empty ? null : stats;
}

String statsSpan(int seconds) {
  if (seconds < 60) return '${seconds}s';
  if (seconds < 3600) return '${seconds ~/ 60}m ${(seconds % 60).toString().padLeft(2, '0')}s';
  return '${seconds ~/ 3600}h ${(seconds % 3600 ~/ 60).toString().padLeft(2, '0')}m';
}
