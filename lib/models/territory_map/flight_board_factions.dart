import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/territory_map/flight_board_filters.dart';
import 'package:torn_pda/models/territory_map/flight_boards.dart';

class FactionPilot {
  const FactionPilot({required this.id, required this.name, required this.value});

  final int id;
  final String name;

  // Points, or tenths for a lap
  final int value;
}

class BoardFaction {
  const BoardFaction({
    required this.id,
    required this.name,
    required this.tag,
    required this.pilots,
    required this.active,
    required this.licences,
    required this.points,
    required this.points30,
    required this.average,
    required this.average30,
    required this.best,
    required this.races,
    required this.listed,
  });

  final int id, pilots, active, points, points30, average, average30;
  final String name, tag;
  final Map<String, int> licences;
  final FactionPilot? best;

  final Map<String, FactionPilot> races;
  final bool listed;
}

typedef FactionsFile = ({int generatedAt, List<BoardFaction> factions});

FactionPilot? _pilot(Object? raw, String value) => raw is Map
    ? FactionPilot(id: boardInt(raw['id']), name: boardText(raw['name']), value: boardInt(raw[value]))
    : null;

FactionsFile factionsFromGzip(Uint8List bytes) {
  final root = boardRoot(bytes, 'factions');
  final factions = boardRows(root, 'factions').map((f) {
    final licences = f['licences'];
    final races = f['races'];
    return BoardFaction(
      id: boardInt(f['id']),
      name: boardText(f['name']),
      tag: boardText(f['tag']),
      pilots: boardInt(f['pilots']),
      active: boardInt(f['active']),
      licences: {
        if (licences is Map)
          for (final MapEntry(:key, :value) in licences.entries) '$key': boardInt(value),
      },
      points: boardInt(f['points']),
      points30: boardInt(f['points30']),
      average: boardInt(f['average']),
      average30: boardInt(f['average30']),
      best: _pilot(f['best'], 'points'),
      races: {
        if (races is Map)
          for (final MapEntry(:key, :value) in races.entries)
            if (_pilot(value, 'net') case final lap?) '$key': lap,
      },
      listed: f['listed'] == true,
    );
  });
  return (generatedAt: boardInt(root['generated_at']), factions: factions.toList());
}

BoardFaction? factionById(List<BoardFaction> factions, int id) => factions.where((f) => f.id == id).firstOrNull;

List<BoardFaction> listedFactions(List<BoardFaction> factions, int myFaction, {String query = ''}) =>
    factions.where((f) => (f.listed || f.id == myFaction) && matchesBoardQuery(query, f.name, f.tag)).toList();

List<BoardFaction> sortedFactions(List<BoardFaction> factions, FactionSort sort, {String licence = ''}) {
  int value(BoardFaction f) => switch (sort) {
    FactionSort.points => f.points,
    FactionSort.points30 => f.points30,
    FactionSort.active => f.active,
    FactionSort.licence => f.licences[licence] ?? 0,
  };
  return [...factions]..sort((a, b) {
    final byValue = value(b).compareTo(value(a));
    if (byValue != 0) return byValue;
    final byPoints = b.points.compareTo(a.points);
    return byPoints != 0 ? byPoints : a.id.compareTo(b.id);
  });
}

BoardFaction? rivalOf(List<BoardFaction> factions, int myFaction) {
  final ranked = sortedFactions(listedFactions(factions, myFaction), FactionSort.points);
  final mine = ranked.indexWhere((f) => f.id == myFaction);
  if (mine < 0) return null;
  if (mine > 0) return ranked[mine - 1];
  return ranked.length > 1 ? ranked[1] : null;
}
