import 'package:torn_pda/models/territory_map/flight_board_factions.dart';
import 'package:torn_pda/models/territory_map/flight_board_labels.dart';
import 'package:torn_pda/models/territory_map/flight_boards.dart';

typedef CompareRow = (String label, String left, String right);

BoardFaction? licenceLeader(List<BoardFaction> all, String licence) {
  final ranked = sortedFactions(all.where((f) => f.listed).toList(), FactionSort.licence, licence: licence);
  return ranked.isEmpty || (ranked.first.licences[licence] ?? 0) == 0 ? null : ranked.first;
}

String factionShortName(BoardFaction f) => f.tag.isEmpty ? f.name : f.tag;

String factionRankDetail(BoardFaction f, FactionSort sort) => switch (sort) {
  FactionSort.points => 'Avg ${f.average}',
  FactionSort.points30 => 'Avg ${f.average30}',
  _ => pilotsCountLabel(f.pilots),
};

String factionRankValue(BoardFaction f, FactionSort sort) => switch (sort) {
  FactionSort.points => '${f.points} pts',
  FactionSort.points30 => '${f.points30} pts',
  _ => '${f.active} active',
};

String _lap(BoardFaction? f, String race) {
  final p = f?.races[race];
  return p == null ? '-' : '${lapTimeText(p.value)} ${p.name}';
}

List<CompareRow> compareRows(
  BoardFaction? a,
  BoardFaction? b, {
  required Map<String, String> raceTitles,
  List<BoardPilot>? pilots,
}) {
  String cell(BoardFaction? f, int? Function(BoardFaction f) value) => f == null ? '-' : '${value(f) ?? '-'}';
  CompareRow row(String label, int? Function(BoardFaction f) value) => (label, cell(a, value), cell(b, value));
  String secrets(BoardFaction? f) => f == null || pilots == null ? '-' : '${factionSecrets(pilots, f.id)}';
  String best(BoardFaction? f) => f?.best == null ? '-' : '${f!.best!.name} (${f.best!.value})';

  final raceIds = {...?a?.races.keys, ...?b?.races.keys};
  return [
    row('Pilots', (f) => f.pilots),
    row('Active', (f) => f.active),
    for (final l in boardLicences) row(l.name, (f) => f.licences[l.id]),
    row('Points', (f) => f.points),
    row('Last 30 days', (f) => f.points30),
    row('Average', (f) => f.average),
    row('Average 30 days', (f) => f.average30),
    ('Best pilot', best(a), best(b)),
    for (final race in raceIds) (raceTitles[race] ?? raceTitle(race, const []), _lap(a, race), _lap(b, race)),
    ('Secrets found', secrets(a), secrets(b)),
  ];
}
