import 'package:flutter_test/flutter_test.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/squawk_usage.dart';

import 'needs_game.dart';

void main() {
  test('a free run comes before the lobby', skip: needsGame, () {
    final played = CrewBook.fromJson('{"flights": 1}');
    SquawkStage at(int level, LobbyState lobby, CrewBook book) =>
        squawkStageOf(off: false, level: level, lobby: lobby, book: book);
    expect(at(freeLevel, LobbyState.open, played), SquawkStage.played);
    expect(at(coursesLevel, LobbyState.closed, const CrewBook()), SquawkStage.closed);
    expect(at(coursesLevel, LobbyState.closed, played), SquawkStage.played);
    expect(at(coursesLevel, LobbyState.seen, const CrewBook()), SquawkStage.seen);
  });

  test('a local task counts start and pass, never a quit', () {
    final known = squawkFeatures(const [], local: ['contracts/a']);
    expect(known.where((name) => name.endsWith('_a')), ['squawk_start_contracts_a', 'squawk_pass_contracts_a']);
  });

  test('an unknown saved stage reads as shut', () {
    expect(squawkStageFrom('gone'), SquawkStage.shut);
    expect(squawkStageFrom('basic'), SquawkStage.basic);
  });
}
