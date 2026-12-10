import 'package:flutter_test/flutter_test.dart';
import 'package:squawk/squawk.dart' show manuitoLevel;
import 'package:torn_pda/models/territory_map/squawk_access.dart';

void main() {
  test('only a loaded switch turns the game on', () {
    expect(squawkOffFrom(windows: false, remote: null), isTrue);
    expect(squawkOffFrom(windows: true, remote: false), isTrue);
    expect(squawkOffFrom(windows: false, remote: true), isTrue);
    expect(squawkOffFrom(windows: false, remote: false), isFalse);
  });

  test('a level stays in range, junk shuts', () {
    expect(squawkLevelOf(2), 2);
    expect(squawkLevelOf(2.0), 2);
    expect(squawkLevelOf(9), manuitoLevel);
    expect(squawkLevelOf(-1), 0);
    expect(squawkLevelOf('2'), 0);
    expect(squawkLevelOf(null), 0);
  });

  test('everything opens only with a level and a true all', () {
    expect(squawkGateOf({'level': 4, 'all': true}), (level: 4, all: true));
    expect(squawkGateOf({'level': 4}), (level: 4, all: false));
    expect(squawkGateOf({'level': 4, 'all': 'true'}).all, isFalse);
    expect(squawkGateOf({'level': 0, 'all': true}), (level: 0, all: false));
    expect(squawkGateOf(null), (level: 0, all: false));
  });
}
