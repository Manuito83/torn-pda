import 'package:flutter_test/flutter_test.dart';
import 'package:torn_flight/torn_flight.dart' show manuitoLevel;
import 'package:torn_pda/models/territory_map/flight_access.dart';

void main() {
  test('only a loaded switch turns the game on', () {
    expect(flightOffFrom(windows: false, remote: null), isTrue);
    expect(flightOffFrom(windows: true, remote: false), isTrue);
    expect(flightOffFrom(windows: false, remote: true), isTrue);
    expect(flightOffFrom(windows: false, remote: false), isFalse);
  });

  test('a level stays in range, junk shuts', () {
    expect(flightLevelOf(2), 2);
    expect(flightLevelOf(2.0), 2);
    expect(flightLevelOf(9), manuitoLevel);
    expect(flightLevelOf(-1), 0);
    expect(flightLevelOf('2'), 0);
    expect(flightLevelOf(null), 0);
  });
}
