import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/territory_map/squawk_board_filters.dart';

const squawkRacersPath = 'squawk/racers.json.gz';
const squawkHoursPath = 'squawk/hours.json.gz';
const squawkFactionsPath = 'squawk/factions.json.gz';
const squawkStatsPath = 'squawk/stats.json.gz';

String squawkRacePath(String race, int era) => 'squawk/boards/$race/p$era.json.gz';

enum PointsPeriod { allTime, last30 }

enum FactionSort { points, points30, active, classId }

int boardInt(Object? v) => v is num ? v.toInt() : 0;

String boardText(Object? v) => v is String ? v : '';

Map<String, dynamic> boardRoot(Uint8List bytes, String key) {
  final data = jsonDecode(utf8.decode(gzip.decode(bytes)));
  if (data is! Map<String, dynamic> || data[key] is! List) throw FormatException('not a $key file');
  return data;
}

Iterable<Map<String, dynamic>> boardRows(Map<String, dynamic> root, String key) =>
    (root[key] as List).whereType<Map<String, dynamic>>().where((row) => boardInt(row['id']) > 0);

class BoardClass {
  const BoardClass({required this.at, this.mark, this.n});

  final int at;
  final int? mark;

  // Order in which it was earned
  final int? n;
}

class BoardRacer implements BoardPerson {
  const BoardRacer({
    required this.id,
    required this.name,
    required this.faction,
    required this.tag,
    required this.points,
    required this.points30,
    required this.rank,
    required this.rank30,
    required this.classes,
    required this.secrets,
    required this.active,
  });

  @override
  final int id;
  @override
  final String name;
  @override
  final int faction;
  @override
  final String tag;
  final int points, points30, rank, rank30, secrets;
  final bool active;
  final Map<String, BoardClass> classes;

  int placeIn(PointsPeriod period) => period == PointsPeriod.allTime ? rank : rank30;

  int pointsIn(PointsPeriod period) => period == PointsPeriod.allTime ? points : points30;
}

typedef RacersFile = ({int generatedAt, List<BoardRacer> racers});

RacersFile racersFromGzip(Uint8List bytes) {
  final root = boardRoot(bytes, 'racers');
  final racers = boardRows(root, 'racers').map((p) {
    final classes = p['classes'];
    return BoardRacer(
      id: boardInt(p['id']),
      name: boardText(p['name']),
      faction: boardInt(p['faction']),
      tag: boardText(p['tag']),
      points: boardInt(p['points']),
      points30: boardInt(p['points30']),
      rank: boardInt(p['rank']),
      rank30: boardInt(p['rank30']),
      secrets: boardInt(p['secrets']),
      active: p['active'] == true,
      classes: {
        if (classes is Map)
          for (final MapEntry(:key, :value) in classes.entries)
            if (value is Map)
              '$key': BoardClass(
                at: boardInt(value['at']),
                mark: value['mark'] is num ? boardInt(value['mark']) : null,
                n: value['n'] is num ? boardInt(value['n']) : null,
              ),
      },
    );
  });
  return (generatedAt: boardInt(root['generated_at']), racers: racers.toList());
}

class HoursRacer implements BoardPerson {
  const HoursRacer({
    required this.id,
    required this.name,
    required this.faction,
    required this.tag,
    required this.minutes,
    required this.rank,
    required this.flagged,
  });

  @override
  final int id;
  @override
  final String name;
  @override
  final int faction;
  @override
  final String tag;
  final int minutes, rank;

  final bool flagged;
}

typedef HoursFile = ({int generatedAt, List<int> milestones, List<HoursRacer> racers});

HoursFile hoursFromGzip(Uint8List bytes) {
  final root = boardRoot(bytes, 'racers');
  final racers = boardRows(root, 'racers').map(
    (p) => HoursRacer(
      id: boardInt(p['id']),
      name: boardText(p['name']),
      faction: boardInt(p['faction']),
      tag: boardText(p['tag']),
      minutes: boardInt(p['minutes']),
      rank: boardInt(p['rank']),
      flagged: p['flagged'] == true,
    ),
  );
  final milestones = root['milestones'];
  return (
    generatedAt: boardInt(root['generated_at']),
    milestones: milestones is List ? milestones.map(boardInt).toList() : const [],
    racers: racers.toList(),
  );
}

class RaceEntry implements BoardPerson {
  const RaceEntry({
    required this.id,
    required this.name,
    required this.faction,
    required this.tag,
    required this.net,
    required this.at,
    required this.place,
    this.medal,
    this.assisted = false,
    this.replay = false,
    this.reported = false,
  });

  @override
  final int id;
  @override
  final String name;
  @override
  final int faction;
  @override
  final String tag;

  // Tenths of a second
  final int net, at;
  final int place;
  final int? medal;
  final bool assisted, replay, reported;
}

class RaceBoard {
  const RaceBoard({
    required this.generatedAt,
    required this.race,
    required this.era,
    required this.total,
    required this.entries,
    required this.capped,
  });

  final int generatedAt, era, total;
  final String race;
  final List<RaceEntry> entries;
  final bool capped;
}

RaceBoard raceBoardFromGzip(Uint8List bytes) {
  final root = boardRoot(bytes, 'entries');
  final raw = root['entries'] as List;
  return RaceBoard(
    generatedAt: boardInt(root['generated_at']),
    race: boardText(root['race']),
    era: boardInt(root['era']),
    total: boardInt(root['total']),
    capped: boardInt(root['total']) > raw.length,
    entries: [
      // Place counts rows that get dropped
      for (var i = 0; i < raw.length; i++)
        if (raw[i] case final Map<String, dynamic> e when boardInt(e['id']) > 0)
          RaceEntry(
            id: boardInt(e['id']),
            name: boardText(e['name']),
            faction: boardInt(e['faction']),
            tag: boardText(e['tag']),
            net: boardInt(e['net']),
            at: boardInt(e['at']),
            place: i + 1,
            medal: e['medal'] is num ? boardInt(e['medal']) : null,
            assisted: e['assisted'] == true,
            replay: e['replay'] == true,
            reported: e['reported'] == true,
          ),
    ],
  );
}

class RaceStats {
  const RaceStats({required this.era, required this.eras, required this.total});

  final int era, total;
  final List<int> eras;

  List<int> get earlier => eras.where((e) => e != era).toList()..sort((a, b) => b.compareTo(a));
}

class StatsFile {
  const StatsFile({
    required this.generatedAt,
    required this.racers,
    required this.active,
    required this.hours,
    required this.classes,
    required this.races,
  });

  final int generatedAt, racers, active, hours;
  final Map<String, int> classes;
  final Map<String, RaceStats> races;
}

StatsFile statsFromGzip(Uint8List bytes) {
  final data = jsonDecode(utf8.decode(gzip.decode(bytes)));
  if (data is! Map<String, dynamic> || data['races'] is! Map) throw const FormatException('not a stats file');
  final classes = data['classes'];
  return StatsFile(
    generatedAt: boardInt(data['generated_at']),
    racers: boardInt(data['racers']),
    active: boardInt(data['active']),
    hours: boardInt(data['hours']),
    classes: {
      if (classes is Map)
        for (final MapEntry(:key, :value) in classes.entries) '$key': boardInt(value),
    },
    races: {
      for (final MapEntry(:key, :value) in (data['races'] as Map).entries)
        if (value is Map)
          '$key': RaceStats(
            era: boardInt(value['era']),
            total: boardInt(value['total']),
            eras: value['eras'] is List ? (value['eras'] as List).map(boardInt).toList() : const [],
          ),
    },
  );
}

String racersCountLabel(int total) => total == 1 ? '1 pilot' : '$total pilots';
