import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/player_search/player_search_filters.dart';
import 'package:torn_pda/models/player_search/player_search_results.dart';
import 'package:torn_pda/models/player_search/search_rate_guard.dart';

void main() {
  test('name search keeps the offset for the next page and skips broken rows', () {
    final results = PlayerSearchResults.fromJson({
      '_metadata': {
        'links': {'prev': null, 'next': 'https://api.torn.com/v2/user/search?&name=owl&offset=25&sort=asc'},
        'total': 340,
      },
      'search': [
        {
          'id': 1000001,
          'name': 'Owl',
          'level': 12,
          'online': 'Offline',
          'faction_id': 0,
          'icons': [
            {'id': 6, 'title': 'Male', 'description': null},
          ],
        },
        {
          'id': 1000002,
          'name': 'Owlet',
          'level': 40,
          'online': 'Idle',
          'faction_id': 501,
          'icons': [
            {'id': 9, 'title': 'Faction', 'description': 'Leader of Night Owls'},
          ],
        },
        {'id': 'oops', 'name': 'No id'},
        {'id': 1000003, 'name': 7, 'level': '9'},
      ],
    });
    expect(results.total, 340);
    expect(results.next, {'name': 'owl', 'offset': '25', 'sort': 'asc'});
    expect(results.players.map((p) => (p.id, p.name, p.level, p.hasFaction, p.faction)), [
      (1000001, 'Owl', 12, false, null),
      (1000002, 'Owlet', 40, true, 'Leader of Night Owls'),
      (1000003, '', 0, false, null),
    ]);
  });

  test('filtered search decodes the cursor link and ends without next', () {
    final results = PlayerSearchResults.fromJson({
      '_metadata': {
        'links': {
          'prev': null,
          'next':
              'https://api.torn.com/v2/user/search?&filters=level:%3E%3D:10,notInFaction&sortby=level&sort=desc'
              '&cursor=eyJsZXZlbCI6MTAwfQ',
        },
      },
      'search': [],
    });
    expect(results.next, {
      'filters': 'level:>=:10,notInFaction',
      'sortby': 'level',
      'sort': 'desc',
      'cursor': 'eyJsZXZlbCI6MTAwfQ',
    });

    final last = PlayerSearchResults.fromJson({
      '_metadata': {
        'links': {'prev': 'x', 'next': null},
      },
      'search': [],
    });
    expect(last.next, isNull);
  });

  test('filters join groups and ranges the way the API reads them', () {
    const filters = PlayerSearchFilters(
      minLevel: 10,
      maxLevel: 30,
      status: PlayerSearchStatus.noFaction,
      inactiveSince: InactiveSince.month,
      maxOffences: 500,
      minDaysOld: 7,
      maxDaysOld: 7,
      descending: true,
    );
    expect(filters.toQuery(), {
      'filters': 'notInFaction,lastActionMonthAgo,level:>=:10,level:<=:30,offences:<=:500,daysOld:=:7',
      'sortby': 'level',
      'sort': 'DESC',
    });
    expect(const PlayerSearchFilters(sortBy: PlayerSearchSort.lastAction).toQuery(), {
      'sortby': 'last_action',
      'sort': 'ASC',
    });
  });

  test('fair fight sort', () {
    PlayerSearchResult player(int id) =>
        PlayerSearchResult(id: id, name: '$id', level: 1, online: 'Offline', factionId: 0);
    final ff = {2: 1.5, 3: 3.0, 5: 1.5};
    final sorted = sortByFairFight([player(1), player(2), player(3), player(4), player(5)], (id) => ff[id]);
    expect(sorted.map((p) => p.id), [3, 2, 5, 1, 4]);
  });

  test('rate guard blocks the 21st search and frees up as the minute rolls', () {
    final guard = SearchRateGuard();
    final start = DateTime(2026, 12, 20, 12);
    for (var i = 0; i < 20; i++) {
      expect(guard.secondsToWait(start.add(Duration(seconds: i))), isNull);
      guard.record(start.add(Duration(seconds: i)));
    }
    expect(guard.secondsToWait(start.add(const Duration(seconds: 30))), 30);
    expect(guard.secondsToWait(start.add(const Duration(seconds: 59, milliseconds: 500))), 1);
    expect(guard.secondsToWait(start.add(const Duration(seconds: 60))), isNull);
  });

  test('rate guard waits a full minute after Torn says the limit is reached', () {
    final guard = SearchRateGuard();
    final now = DateTime(2026, 12, 20, 12);
    guard.record(now);
    guard.markExhausted(now);
    expect(guard.secondsToWait(now.add(const Duration(seconds: 1))), 59);
    expect(guard.secondsToWait(now.add(const Duration(minutes: 1))), isNull);
  });
}
