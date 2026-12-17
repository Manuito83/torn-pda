import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/squawk_board_labels.dart';
import 'package:torn_pda/models/territory_map/squawk_boards.dart';

BoardRacer racer(int id, Map<String, BoardClass> classes, {int faction = 1, int secrets = 0}) => BoardRacer(
  id: id,
  name: 'P$id',
  faction: faction,
  tag: '',
  points: 0,
  points30: 0,
  rank: id,
  rank30: id,
  classes: classes,
  secrets: secrets,
  active: true,
);

void main() {
  test('ordinals keep the teens as th', () {
    expect([1, 2, 3, 4, 11, 12, 13, 21, 22, 112].map(ordinalText), [
      '1st',
      '2nd',
      '3rd',
      '4th',
      '11th',
      '12th',
      '13th',
      '21st',
      '22nd',
      '112th',
    ]);
  });

  test('lap times read as minutes, seconds and tenths', () {
    expect(lapTimeText(1053), '1:45.3');
    expect(lapTimeText(95), '0:09.5');
  });

  test('holders in class order, unnumbered last', () {
    final late = racer(3, {'duke': const BoardClass(at: 9)});
    final second = racer(2, {'duke': const BoardClass(at: 8, n: 2)});
    final first = racer(1, {'duke': const BoardClass(at: 7, n: 1)});
    final other = racer(4, {'fog': const BoardClass(at: 1, n: 1)});
    final holders = classHolders([late, other, second, first], 'duke');
    expect(holders.map((p) => p.id), [1, 2, 3]);
  });

  test('faction secrets add up over its racers only', () {
    final racers = [racer(1, {}, secrets: 2), racer(2, {}, secrets: 3), racer(3, {}, faction: 9, secrets: 7)];
    expect(factionSecrets(racers, 1), 5);
  });

  test('only a failure without a reason can be retried', () {
    expect(reportCanRetry('unknown', null), isTrue);
    expect(reportCanRetry('unavailable', 'something'), isTrue);
    expect(reportCanRetry('failed-precondition', 'own_entry'), isFalse);
    expect(reportCanRetry('resource-exhausted', null), isFalse);
  });
}
