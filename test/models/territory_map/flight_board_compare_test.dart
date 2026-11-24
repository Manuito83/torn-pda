import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/flight_board_compare.dart';
import 'package:torn_pda/models/territory_map/flight_board_factions.dart';

BoardFaction faction(int id, int dukes, {bool listed = true}) => BoardFaction(
  id: id,
  name: 'F$id',
  tag: '',
  pilots: 4,
  active: 3,
  licences: {'duke': dukes},
  points: 800,
  points30: 40,
  average: 200,
  average30: 13,
  best: null,
  races: const {},
  listed: listed,
);

void main() {
  test('the licence leader skips unlisted factions', () {
    final hidden = faction(1, 9, listed: false);
    final top = faction(2, 4);
    final low = faction(3, 1);
    expect(licenceLeader([hidden, low, top], 'duke')?.id, 2);
    expect(licenceLeader([hidden, low, top], 'fog'), isNull);
    expect(licenceLeader(const [], 'duke'), isNull);
  });
}
