import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/flight_board_labels.dart';
import 'package:torn_pda/models/territory_map/flight_boards.dart';

BoardPilot pilot(int id, Map<String, BoardLicence> licences, {int faction = 1, int secrets = 0}) => BoardPilot(
  id: id,
  name: 'P$id',
  faction: faction,
  tag: '',
  points: 0,
  points30: 0,
  rank: id,
  rank30: id,
  licences: licences,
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

  test('holders in licence order, unnumbered last', () {
    final late = pilot(3, {'duke': const BoardLicence(at: 9)});
    final second = pilot(2, {'duke': const BoardLicence(at: 8, n: 2)});
    final first = pilot(1, {'duke': const BoardLicence(at: 7, n: 1)});
    final other = pilot(4, {'fog': const BoardLicence(at: 1, n: 1)});
    final holders = licenceHolders([late, other, second, first], 'duke');
    expect(holders.map((p) => p.id), [1, 2, 3]);
  });

  test('faction secrets add up over its pilots only', () {
    final pilots = [pilot(1, {}, secrets: 2), pilot(2, {}, secrets: 3), pilot(3, {}, faction: 9, secrets: 7)];
    expect(factionSecrets(pilots, 1), 5);
  });

  test('only a failure without a reason can be retried', () {
    expect(reportCanRetry('unknown', null), isTrue);
    expect(reportCanRetry('unavailable', 'something'), isTrue);
    expect(reportCanRetry('failed-precondition', 'own_entry'), isFalse);
    expect(reportCanRetry('resource-exhausted', null), isFalse);
  });
}
