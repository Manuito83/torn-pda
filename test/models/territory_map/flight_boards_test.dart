import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/flight_board_factions.dart';
import 'package:torn_pda/models/territory_map/flight_board_filters.dart';
import 'package:torn_pda/models/territory_map/flight_boards.dart';

import 'flight_boards_samples.dart';

void main() {
  const me = 100;

  group('pilots', () {
    final pilots = pilotsFromGzip(pilotsSample()).pilots;

    test('rows without an id are left out', () {
      expect(pilots.map((p) => p.id), [200, 100, 300, 400]);
      final mine = pilots.firstWhere((p) => p.id == me);
      expect(mine.licences['basic']?.mark, 90);
      expect(mine.licences['rotor']?.mark, isNull);
      expect(mine.licences['rotor']?.n, 1);
    });

    test('a file of another shape is refused', () {
      expect(() => pilotsFromGzip(statsSample()), throwsFormatException);
      expect(() => pilotsFromGzip(gz({'pilots': 'x'})), throwsFormatException);
    });

    test('my place is read over the whole list, by period', () {
      final all = standingOf(pilots, me, (p) => p.placeIn(PointsPeriod.allTime));
      final month = standingOf(pilots, me, (p) => p.placeIn(PointsPeriod.last30));
      expect((all.kind, all.place), (StandingKind.ranked, 3));
      expect((month.kind, month.place), (StandingKind.ranked, 1));
    });

    test('faction filter needs a faction', () {
      final mine = filterBoard(pilots, const BoardFilter(scope: BoardScope.myFaction, myFaction: 7));
      expect(mine.map((p) => p.id), [200, 100]);
      expect(filterBoard(pilots, const BoardFilter(scope: BoardScope.myFaction)), isEmpty);
    });

    test('friends filter uses ids and keeps me', () {
      final friends = filterBoard(pilots, const BoardFilter(scope: BoardScope.friends, myId: me, friendIds: {300}));
      expect(friends.map((p) => p.id), [100, 300]);
    });

    test('search by name or tag, within the scope', () {
      expect(filterBoard(pilots, const BoardFilter(query: 'aNa')).map((p) => p.id), [200]);
      expect(filterBoard(pilots, const BoardFilter(query: 'zed')).map((p) => p.id), [300]);
      final both = filterBoard(pilots, const BoardFilter(scope: BoardScope.myFaction, myFaction: 7, query: 'moon'));
      expect(both.map((p) => p.id), [200, 100]);
    });
  });

  group('hours', () {
    test('flagged pilots stay listed with their mark', () {
      final file = hoursFromGzip(hoursSample());
      expect(file.milestones, [10, 50]);
      expect(file.pilots.map((p) => (p.id, p.flagged)), [(300, true), (100, false)]);
    });
  });

  group('races', () {
    test('capped, outside the top only with a lap', () {
      final board = raceBoardFromGzip(raceSample(capped: true));
      expect(board.capped, isTrue);
      StandingKind kind(bool? hasLap) =>
          standingOf(board.entries, me, (e) => e.place, capped: board.capped, hasEntry: hasLap).kind;
      expect(kind(true), StandingKind.outsideTop);
      expect(kind(false), StandingKind.none);
      expect(kind(null), StandingKind.unknown);
    });

    test('a place counts the rows that were dropped', () {
      final board = raceBoardFromGzip(
        gz({
          'total': 3,
          'entries': [
            lap(200, 'Ana', 7, 'MOON', 1050),
            {'name': 'no id'},
            lap(100, 'Manuito', 7, 'MOON', 1150),
          ],
        }),
      );
      expect(board.entries.map((e) => (e.id, e.place)), [(200, 1), (100, 3)]);
      expect(board.capped, isFalse);
    });

    test('a whole file without me means no lap', () {
      final board = raceBoardFromGzip(raceSample(capped: false));
      expect(board.capped, isFalse);
      expect(standingOf(board.entries, me, (e) => e.place, capped: board.capped).kind, StandingKind.none);
    });

    test('filtered rows keep their global place', () {
      final entries = raceBoardFromGzip(raceSample(capped: false, withMe: true)).entries;
      final zed = filterBoard(entries, const BoardFilter(scope: BoardScope.myFaction, myFaction: 9));
      expect(zed.map((e) => e.place), [2]);
    });

    test('earlier eras, newest first', () {
      final stats = statsFromGzip(statsSample());
      expect(stats.races['rings_skyline']?.earlier, [2, 1]);
    });
  });

  group('factions', () {
    final all = factionsFromGzip(factionsSample()).factions;

    test('unlisted factions are hidden unless they are mine', () {
      expect(listedFactions(all, 7).map((f) => f.id), [3, 7, 11]);
      expect(listedFactions(all, 9).map((f) => f.id), [3, 7, 9, 11]);
    });

    test('search finds a faction by name or tag', () {
      expect(listedFactions(all, 0, query: 'kit').map((f) => f.id), [11]);
      expect(listedFactions(all, 0, query: 'faction moon').map((f) => f.id), [7]);
    });

    test('the default rival is the one just above', () {
      expect(rivalOf(all, 7)?.id, 3);
      expect(rivalOf(all, 11)?.id, 7);
    });

    test('my unlisted faction still gets a rival', () {
      expect(rivalOf(all, 9)?.id, 7);
    });

    test('the leader takes the one below', () {
      expect(rivalOf(all, 3)?.id, 7);
      expect(rivalOf(all, 0), isNull);
      expect(rivalOf(all.where((f) => f.id == 3).toList(), 3), isNull);
    });

    test('sorting by a licence breaks ties by points', () {
      final ordered = sortedFactions(all, FactionSort.licence, licence: 'duke');
      expect(ordered.map((f) => f.id), [7, 3, 9, 11]);
    });
  });
}
