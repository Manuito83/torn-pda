import 'dart:typed_data';

import 'package:torn_pda/models/travel/flight_routes.dart';
import 'package:torn_pda/models/travel/stock_file.dart';

const stockEventsFilePath = 'stocks/events.json.gz';
const stockPulseTime = Duration(minutes: 10);

enum StockPulse { restock, empty }

typedef StockEvent = ({String place, StockPulse pulse, int ts});

// Restocks and empty shelves only
List<StockEvent> stockEventsFromFile(Uint8List bytes) => [
  for (final event in readPublishedFile<List>(bytes, 'events').body)
    if (event case {'type': final String type, 'country': final Object country, 'ts': final int ts})
      if ((flightPlace(country), StockPulse.values.asNameMap()[type]) case (final place?, final pulse?))
        (place: place, pulse: pulse, ts: ts),
];

// Latest recent event per country
Map<String, StockPulse> stockPulses(List<StockEvent> events, DateTime now) {
  final since = now.subtract(stockPulseTime).millisecondsSinceEpoch ~/ 1000;
  final latest = <String, StockEvent>{};
  for (final event in events) {
    if (event.ts < since) continue;
    if (event.ts >= (latest[event.place]?.ts ?? 0)) latest[event.place] = event;
  }
  return {for (final MapEntry(:key, :value) in latest.entries) key: value.pulse};
}
