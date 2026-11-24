import 'dart:typed_data';

import 'package:torn_pda/models/territory_map/faction_flights.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/stock_file.dart';

const flightsFilePath = 'stocks/flights.json.gz';
const flightsFileMaxAge = Duration(minutes: 5);
const _fewPlanes = 5;

// Null count is few
typedef FlightRoute = ({String place, int? count});

String? flightPlace(Object? code) {
  if (code == 'torn') return tornPlace;
  final country = CountryHelper.fromCode(code is String ? code : null);
  return country == null ? null : flightPlaceName(CountryHelper.getFullName(country));
}

({List<FlightRoute> routes, int generatedAt}) flightRoutesFromFile(Uint8List bytes) {
  final file = readPublishedFile<List>(bytes, 'routes');
  return (
    routes: [
      for (final route in file.body)
        if (route case {'destination': final Object destination, 'count': final Object count})
          if (flightPlace(destination) case final place?)
            if (count == 'few' || (count is int && count > 0))
              (place: place, count: count is int && count >= _fewPlanes ? count : null),
    ],
    generatedAt: file.generatedAt,
  );
}
