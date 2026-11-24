import 'package:flutter_test/flutter_test.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_briefing.dart';

import 'needs_game.dart';

const _runway = Runway(name: '11L/29R', ax: 0, ay: 0, bx: 1000, by: 400, width: 20, elevation: 0);

void main() {
  group('with the game', skip: needsGame, () {
    final ends = runwayEnds([_runway]);

    test('the wind picks the end that faces it', () {
      expect(runwayInUse(ends, parseMetar('29015KT'), Offset.zero), '29R');
      expect(runwayInUse(ends, parseMetar('11015KT'), const Offset(1000, 400)), '11L');
    });
  });

  test('light wind picks the end nearest the airplane', () {
    final ends = [RunwayEnd(_runway, '11L', true, 0, 0, 1, 0), RunwayEnd(_runway, '29R', false, 1000, 400, -1, 0)];
    const light = Weather(windFrom: 290, windKnots: 2);
    expect(runwayInUse(ends, light, const Offset(900, 380)), '29R');
    expect(runwayInUse(ends, light, const Offset(10, 0)), '11L');
    expect(runwayInUse(const [], light, Offset.zero), isNull);
  });
}
