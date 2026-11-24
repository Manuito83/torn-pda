import 'package:flutter_test/flutter_test.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_usage.dart';

import 'needs_game.dart';

void main() {
  test('free flight comes before the hangar', skip: needsGame, () {
    final flown = PilotBook.fromJson('{"flights": 1}');
    FlightStage at(int level, HangarState hangar, PilotBook book) =>
        flightStageOf(off: false, level: level, hangar: hangar, book: book);
    expect(at(freeLevel, HangarState.open, flown), FlightStage.flown);
    expect(at(schoolLevel, HangarState.closed, const PilotBook()), FlightStage.closed);
    expect(at(schoolLevel, HangarState.closed, flown), FlightStage.flown);
    expect(at(schoolLevel, HangarState.seen, const PilotBook()), FlightStage.seen);
  });

  test('a local task counts start and pass, never a quit', () {
    final known = flightFeatures(const [], local: ['contracts/a']);
    expect(known.where((name) => name.endsWith('_a')), ['flight_start_contracts_a', 'flight_pass_contracts_a']);
  });

  test('an unknown saved stage reads as shut', () {
    expect(flightStageFrom('gone'), FlightStage.shut);
    expect(flightStageFrom('ppl'), FlightStage.ppl);
  });
}
