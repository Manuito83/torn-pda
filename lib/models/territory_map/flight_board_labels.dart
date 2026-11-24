import 'package:torn_pda/models/territory_map/flight_boards.dart';

typedef BoardLicenceName = ({String id, String name});

const boardLicences = <BoardLicenceName>[
  (id: 'basic', name: 'PPL'),
  (id: 'night', name: 'Night'),
  (id: 'fog', name: 'Fog'),
  (id: 'rotor', name: 'Rotor'),
  (id: 'duke', name: 'Duke'),
  (id: 'manuito', name: 'Manuito'),
];

String licenceName(String id) => boardLicences.where((l) => l.id == id).firstOrNull?.name ?? id;

String ordinalText(int n) {
  final tens = n % 100;
  if (tens >= 11 && tens <= 13) return '${n}th';
  return switch (n % 10) {
    1 => '${n}st',
    2 => '${n}nd',
    3 => '${n}rd',
    _ => '${n}th',
  };
}

String lapTimeText(int tenths) {
  final seconds = tenths ~/ 10 % 60;
  return '${tenths ~/ 600}:${seconds.toString().padLeft(2, '0')}.${tenths % 10}';
}

String hoursText(int minutes) => minutes < 60 ? '$minutes min' : '${minutes ~/ 60} h ${minutes % 60} min';

String boardDateText(int millis) {
  if (millis <= 0) return '-';
  final d = DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

String raceTitle(String id, Iterable<({String id, String title})> known) {
  final title = known.where((l) => l.id == id).firstOrNull?.title;
  if (title != null) return title;
  final words = id.replaceFirst(RegExp(r'^rings_'), '').replaceAll('_', ' ');
  return words.isEmpty ? id : '${words[0].toUpperCase()}${words.substring(1)}';
}

String? licenceOrderLine(BoardPilot? me, String licence) {
  final n = me?.licences[licence]?.n;
  return n == null || n <= 0 ? null : 'You were the ${ordinalText(n)} ${licenceName(licence)}';
}

List<String> licenceOrderLines(BoardPilot? me) => [
  for (final licence in boardLicences)
    if (licenceOrderLine(me, licence.id) case final line?) line,
];

int factionSecrets(List<BoardPilot> pilots, int faction) =>
    pilots.where((p) => p.faction == faction).fold(0, (sum, p) => sum + p.secrets);

String licenceList(BoardPilot p) => [
  for (final l in boardLicences)
    if (p.licences.containsKey(l.id)) l.name,
].join(', ');

String mostLicenceLabel(String licence) => 'Most ${licenceName(licence)}s';

List<BoardPilot> licenceHolders(List<BoardPilot> pilots, String licence) =>
    pilots.where((p) => p.licences.containsKey(licence)).toList()..sort((a, b) {
      final byOrder = _orderOf(a, licence).compareTo(_orderOf(b, licence));
      return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
    });

int _orderOf(BoardPilot pilot, String licence) {
  final held = pilot.licences[licence]!;
  return held.n ?? (1 << 30) + held.at;
}

const _reportRefusals = {
  'own_entry': 'Your own lap',
  'not_on_board': 'Fly this race first',
  'no_entry': 'Lap not found',
  'no_ghost': 'Not in the top 10',
};

String reportErrorText(String code, String? reason) {
  if (code == 'resource-exhausted') return 'Daily limit reached';
  return _reportRefusals[reason] ?? 'Could not report';
}

bool reportCanRetry(String code, String? reason) =>
    code != 'resource-exhausted' && !_reportRefusals.containsKey(reason);
