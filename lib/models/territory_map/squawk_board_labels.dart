import 'package:torn_pda/models/territory_map/squawk_boards.dart';

typedef BoardClassName = ({String id, String name});

const boardClasses = <BoardClassName>[
  (id: 'basic', name: 'PPL'),
  (id: 'night', name: 'Night'),
  (id: 'fog', name: 'Fog'),
  (id: 'rotor', name: 'Rotor'),
  (id: 'duke', name: 'Duke'),
  (id: 'manuito', name: 'Manuito'),
];

String classTitle(String id) => boardClasses.where((l) => l.id == id).firstOrNull?.name ?? id;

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

String? classOrderLine(BoardRacer? me, String classId) {
  final n = me?.classes[classId]?.n;
  return n == null || n <= 0 ? null : 'You were the ${ordinalText(n)} ${classTitle(classId)}';
}

List<String> classOrderLines(BoardRacer? me) => [
  for (final classId in boardClasses)
    if (classOrderLine(me, classId.id) case final line?) line,
];

int factionSecrets(List<BoardRacer> racers, int faction) =>
    racers.where((p) => p.faction == faction).fold(0, (sum, p) => sum + p.secrets);

String classList(BoardRacer p) => [
  for (final l in boardClasses)
    if (p.classes.containsKey(l.id)) l.name,
].join(', ');

String mostClassLabel(String classId) => 'Most ${classTitle(classId)}s';

List<BoardRacer> classHolders(List<BoardRacer> racers, String classId) =>
    racers.where((p) => p.classes.containsKey(classId)).toList()..sort((a, b) {
      final byOrder = _orderOf(a, classId).compareTo(_orderOf(b, classId));
      return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
    });

int _orderOf(BoardRacer racer, String classId) {
  final held = racer.classes[classId]!;
  return held.n ?? (1 << 30) + held.at;
}

const _reportRefusals = {
  'own_entry': 'Your own lap',
  'not_on_board': 'Fly this race first',
  'no_entry': 'Lap not found',
  'no_replay': 'Not in the top 10',
};

String reportErrorText(String code, String? reason) {
  if (code == 'resource-exhausted') return 'Daily limit reached';
  return _reportRefusals[reason] ?? 'Could not report';
}

bool reportCanRetry(String code, String? reason) =>
    code != 'resource-exhausted' && !_reportRefusals.containsKey(reason);
