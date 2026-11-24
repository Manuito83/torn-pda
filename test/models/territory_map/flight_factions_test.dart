import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/faction_colors.dart';
import 'package:torn_pda/models/territory_map/flight_factions.dart';

import 'sample_data.dart';

void main() {
  final ownership = {'AAA': owned(10), 'BBB': owned(20), 'CCC': owned(30)};
  final colors = {10: mineColor, 20: 4};

  test('colours come from the owner faction', () {
    final view = flightFactions(ownership: ownership, colors: colors, wars: const [], myFactionId: 10);
    expect(view.colors.keys, {'AAA', 'BBB'});
    expect(view.colors['BBB'], fillColor(4, lightTheme: false).toARGB32());
    expect(view.colors['AAA'], fillColor(mineColor, lightTheme: false).toARGB32());
  });

  test('own territories are the ones of the player faction', () {
    final view = flightFactions(ownership: ownership, colors: colors, wars: const [], myFactionId: 10);
    expect(view.mine, {'AAA'});
    expect(flightFactions(ownership: ownership, colors: colors, wars: const [], myFactionId: 0).mine, isEmpty);
  });

  test('emblem url from name or full url, none when empty', () {
    expect(emblemUrl('1-2.png'), 'https://factiontags.torn.com/1-2.png');
    expect(emblemUrl('https://x.com/a.png'), 'https://x.com/a.png');
    expect(emblemUrl(''), isNull);
    expect(emblemUrl(null), isNull);
  });

  test('emblem shrinks to 128 on the long side', () {
    expect(emblemSize(256, 64), (width: 128, height: 32));
    expect(emblemSize(64, 256), (width: 32, height: 128));
    expect(emblemSize(1000, 2), (width: 128, height: 1));
    expect(emblemSize(20, 10), (width: 20, height: 10));
  });

  test('every war territory burns', () {
    final view = flightFactions(
      ownership: ownership,
      colors: colors,
      wars: [
        liveWar(code: 'BBB'),
        liveWar(code: 'CCC', id: 2),
      ],
      myFactionId: 10,
    );
    expect(view.atWar, {'BBB', 'CCC'});
  });
}
