import 'package:flutter_test/flutter_test.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/squawk_briefing.dart';

import 'needs_game.dart';

const _strip = Strip(name: '11L/29R', ax: 0, ay: 0, bx: 1000, by: 400, width: 20, elevation: 0);

void main() {
  group('with the game', skip: needsGame, () {
    final ends = stripEnds([_strip]);

    test('the wind picks the end that faces it', () {
      expect(stripInUse(ends, parseReport('29015KT'), Offset.zero), '29R');
      expect(stripInUse(ends, parseReport('11015KT'), const Offset(1000, 400)), '11L');
    });
  });

  test('light wind picks the end nearest the airplane', () {
    final ends = [StripEnd(_strip, '11L', true, 0, 0, 1, 0), StripEnd(_strip, '29R', false, 1000, 400, -1, 0)];
    const light = Weather(windFrom: 290, windKnots: 2);
    expect(stripInUse(ends, light, const Offset(900, 380)), '29R');
    expect(stripInUse(ends, light, const Offset(10, 0)), '11L');
    expect(stripInUse(const [], light, Offset.zero), isNull);
  });
}
