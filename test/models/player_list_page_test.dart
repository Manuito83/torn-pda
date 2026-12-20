import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/player_list_page.dart';

Map<String, dynamic> row(int id, {Object? factionId, bool withLastAction = true}) => {
  'id': id,
  'name': 'P$id',
  'level': 12,
  'faction_id': factionId,
  'description': null,
  'status': {'description': 'Okay', 'details': null, 'state': 'Okay', 'color': 'green', 'until': null},
  if (withLastAction) 'last_action': {'status': 'Idle', 'timestamp': 1700000000, 'relative': '5 minutes ago'},
};

Map<String, dynamic> page(List<Object?> rows, {String? next}) => {
  'playerlists': rows,
  '_metadata': {
    'links': {'prev': null, 'next': next},
    'total': rows.length,
  },
};

void main() {
  test('null fields from Torn still give a player', () {
    final parsed = PlayerListPage.fromJson(page([row(1), row(2, factionId: 77)], next: 'https://api.torn.com/next'))!;

    expect(parsed.players.map((p) => p.id), [1, 2]);
    expect(parsed.players[0].factionId, isNull);
    expect(parsed.players[1].factionId, 77);
    expect(parsed.hasNext, isTrue);
  });

  test('empty list on the last page is a page, not a failure', () {
    final parsed = PlayerListPage.fromJson(page([]))!;

    expect(parsed.players, isEmpty);
    expect(parsed.hasNext, isFalse);
  });

  test('broken rows are skipped and the rest kept', () {
    final parsed = PlayerListPage.fromJson(page([row(1, withLastAction: false), 'x', row(3)]))!;

    expect(parsed.players.map((p) => p.id), [3]);
    expect(parsed.rows, 3);
  });

  test('a page where every row breaks is a failure', () {
    expect(PlayerListPage.fromJson(page([row(1, withLastAction: false), 'x'])), isNull);
  });

  test('a float faction id still reads', () {
    expect(PlayerListPage.fromJson(page([row(1, factionId: 77.0)]))!.players.single.factionId, 77);
  });

  test('a body without playerlists is not a page', () {
    expect(PlayerListPage.fromJson({'_metadata': {}}), isNull);
    expect(PlayerListPage.fromJson(null), isNull);
  });
}
