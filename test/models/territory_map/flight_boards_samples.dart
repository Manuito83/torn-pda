import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

Uint8List gz(Object json) => Uint8List.fromList(gzip.encode(utf8.encode(jsonEncode(json))));

Map<String, Object> pilot(int id, String name, int faction, String tag, int rank, int rank30, {int points = 0}) => {
  'id': id,
  'name': name,
  'faction': faction,
  'tag': tag,
  'points': points,
  'at': 1,
  'points30': 10,
  'rank': rank,
  'rank30': rank30,
  'licences': {
    'basic': {'at': 5, 'mark': 90, 'n': rank},
    if (id == 100) 'rotor': {'at': 8, 'n': 1},
  },
  'secrets': 0,
  'active': id != 400,
};

Uint8List pilotsSample() => gz({
  'generated_at': 1000,
  'pilots': [
    pilot(200, 'Ana', 7, 'MOON', 1, 2, points: 900),
    pilot(100, 'Manuito', 7, 'MOON', 3, 1, points: 500),
    pilot(300, 'Beto', 9, 'ZED', 2, 3, points: 600),
    pilot(400, 'Carla', 0, '', 4, 4, points: 100),
    {'name': 'no id'},
    'junk',
  ],
});

Uint8List hoursSample() => gz({
  'generated_at': 1000,
  'milestones': [10, 50],
  'pilots': [
    {'id': 300, 'name': 'Beto', 'faction': 9, 'tag': 'ZED', 'minutes': 900, 'at': 4, 'rank': 1, 'flagged': true},
    {'id': 100, 'name': 'Manuito', 'faction': 7, 'tag': 'MOON', 'minutes': 60, 'at': 6, 'rank': 2},
  ],
});

Map<String, Object> lap(int id, String name, int faction, String tag, int net) => {
  'id': id,
  'name': name,
  'faction': faction,
  'tag': tag,
  'net': net,
  'at': 9,
  'medal': 3,
};

Uint8List raceSample({required bool capped, bool withMe = false}) => gz({
  'generated_at': 1000,
  'race': 'rings_skyline',
  'era': 2,
  'total': capped ? 1500 : (withMe ? 4 : 3),
  'entries': [
    lap(200, 'Ana', 7, 'MOON', 1050),
    lap(300, 'Beto', 9, 'ZED', 1100),
    if (withMe) lap(100, 'Manuito', 7, 'MOON', 1150),
    lap(500, 'Dora', 0, '', 1200),
  ],
});

Map<String, Object> faction(int id, String tag, int points, {bool listed = true, int dukes = 0}) => {
  'id': id,
  'name': 'Faction $tag',
  'tag': tag,
  'pilots': 3,
  'active': 2,
  'licences': {'basic': 3, 'duke': dukes},
  'points': points,
  'points30': 10,
  'average': points ~/ 3,
  'average30': 5,
  'best': {'id': 1, 'name': 'Top $tag', 'points': 50},
  'races': {
    'rings_skyline': {'id': 2, 'name': 'Fast $tag', 'net': 1000},
  },
  'listed': listed,
};

Uint8List factionsSample() => gz({
  'generated_at': 1000,
  'factions': [
    faction(3, 'AAA', 2000, dukes: 1),
    faction(7, 'MOON', 1400, dukes: 3),
    faction(9, 'ZED', 300, listed: false),
    faction(11, 'KIT', 100),
  ],
});

Uint8List statsSample() => gz({
  'generated_at': 1000,
  'pilots': 4,
  'active': 3,
  'licences': {'basic': 4},
  'hours': 16,
  'races': {
    'rings_skyline': {
      'era': 3,
      'eras': [1, 2, 3],
      'total': 4,
    },
  },
});
