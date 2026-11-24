import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_ghost.dart';

bool _shown({
  int era = physicsVersion,
  bool hasGhost = true,
  int entryId = 200,
  int myId = 100,
  AircraftKind? aircraft = AircraftKind.sparrow,
}) => ghostRaceShown(era: era, hasGhost: hasGhost, entryId: entryId, myId: myId, aircraft: aircraft);

void main() {
  test('only a rival lap on this physics can be raced', () {
    expect(_shown(), isTrue);
    expect(_shown(entryId: 100), isFalse);
    expect(_shown(era: physicsVersion + 1), isFalse);
    expect(_shown(hasGhost: false), isFalse);
    expect(_shown(aircraft: AircraftKind.dragonfly), isTrue);
    expect(_shown(aircraft: AircraftKind.jet), isTrue);
    expect(_shown(aircraft: null), isFalse);
  });

  test('a ghost file must fit the recording limit', () {
    expect(ghostBytesFit(Uint8List(10)), isTrue);
    expect(ghostBytesFit(Uint8List(maxRecordingBytes)), isTrue);
    expect(ghostBytesFit(Uint8List(maxRecordingBytes + 1)), isFalse);
    expect(ghostBytesFit(Uint8List(0)), isFalse);
    expect(ghostBytesFit(null), isFalse);
  });
}
