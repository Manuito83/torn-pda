import 'package:material_ui/material_ui.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_board_filters.dart';
import 'package:torn_pda/models/territory_map/flight_board_labels.dart';
import 'package:torn_pda/models/territory_map/flight_boards.dart';
import 'package:torn_pda/models/territory_map/flight_ghost.dart';
import 'package:torn_pda/providers/flight_boards_controller.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/widgets/territory_map/closes_with_flight.dart';
import 'package:torn_pda/widgets/territory_map/flight_board_parts.dart';
import 'package:torn_pda/widgets/territory_map/flight_race_entry_dialog.dart';

const _medals = {3: 'Gold', 2: 'Silver', 1: 'Bronze'};

class RacesTab extends StatefulWidget {
  const RacesTab({
    super.key,
    required this.host,
    required this.boards,
    required this.scope,
    required this.query,
    this.onRace,
  });

  final FlightHostController host;
  final FlightBoardsController boards;
  final BoardScope scope;
  final String query;
  final RaceGhostCall? onRace;

  @override
  State<RacesTab> createState() => _RacesTabState();
}

class _RacesTabState extends State<RacesTab> {
  String? _race;

  // Null is the current era
  int? _era;
  String _asked = '';

  FlightBoardsController get _boards => widget.boards;

  List<RaceName> _races(StatsFile stats) {
    final offered = offeredRaces(widget.host);
    return [
      ...offered,
      for (final id in stats.races.keys)
        if (!offered.any((l) => l.id == id)) (id: id, title: raceTitle(id, const [])),
    ];
  }

  void _ensure(String race, int era) {
    final key = '$race/$era';
    if (era <= 0 || key == _asked) return;
    _asked = key;
    WidgetsBinding.instance.addPostFrameCallback((_) => _boards.loadRace(race, era));
  }

  @override
  Widget build(BuildContext context) => BoardBody<StatsFile>(
    load: _boards.stats,
    retry: _boards.loadStats,
    builder: (stats) {
      final races = _races(stats);
      if (races.isEmpty) return const BoardNothing();
      final race = races.any((r) => r.id == _race) ? _race! : races.first.id;
      // Race files come before the hourly stats
      final current = stats.races[race]?.era ?? physicsVersion;
      final era = _era ?? current;
      _ensure(race, era);
      return Column(
        children: [
          BoardChips(
            labels: [for (final r in races) r.title],
            selected: races.indexWhere((r) => r.id == race),
            onPick: (i) => setState(() {
              _race = races[i].id;
              _era = null;
            }),
          ),
          if (stats.races[race]?.earlier.isNotEmpty ?? false)
            BoardChips(
              labels: ['Current', for (final e in stats.races[race]!.earlier) 'Hall of fame (physics $e)'],
              selected: _era == null ? 0 : stats.races[race]!.earlier.indexOf(_era!) + 1,
              onPick: (i) => setState(() => _era = i == 0 ? null : stats.races[race]!.earlier[i - 1]),
            ),
          Expanded(
            child: era > 0 ? _Board(tab: widget, race: race, era: era, live: era == current) : const BoardNothing(),
          ),
        ],
      );
    },
  );
}

class _Board extends StatelessWidget {
  const _Board({required this.tab, required this.race, required this.era, required this.live});

  final RacesTab tab;
  final String race;
  final int era;

  final bool live;

  FlightBoardsController get _boards => tab.boards;

  bool _canRace(RaceEntry e, int? myId, AircraftKind? aircraft) =>
      tab.onRace != null &&
      ghostRaceShown(era: era, hasGhost: e.ghost, entryId: e.id, myId: myId ?? 0, aircraft: aircraft);

  BoardRow _row(BuildContext context, RaceEntry e, int? myId, AircraftKind? aircraft, {bool mine = false}) {
    final canRace = _canRace(e, myId, aircraft);
    return BoardRow(
      place: '#${e.place}',
      name: e.name,
      tag: e.tag,
      value: lapTimeText(e.net),
      detail: _medals[e.medal],
      marks: [if (e.assisted) 'Assisted', if (e.reported) 'Reported', if (e.ghost) 'Ghost'],
      mine: mine,
      onTap: live && e.ghost && (canRace || e.id != myId) ? () => _open(context, e, e.id == myId, canRace) : null,
    );
  }

  void _open(BuildContext context, RaceEntry entry, bool mine, bool canRace) => showDialog<void>(
    context: context,
    builder: (_) => ClosesWithFlight(
      host: tab.host,
      child: RaceEntryDialog(
        host: tab.host,
        boards: tab.boards,
        race: race,
        era: era,
        entry: entry,
        mine: mine,
        onRace: canRace ? tab.onRace : null,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => BoardBody<RaceBoard>(
    load: _boards.race(race, era),
    retry: () => _boards.loadRace(race, era),
    builder: (board) {
      final flown = tab.host.progress.book.races[race]?.physics == era;
      final standing = _boards.raceStanding(race, era, hasLap: flown);
      final myId = _boards.filterFor(BoardScope.everyone).myId;
      final aircraft = raceAircraft(tab.host, race);
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(pilotsCountLabel(board.total), style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          Expanded(
            child: BoardList(
              rows: [
                for (final e in _boards.raceRows(race, era, scope: tab.scope, query: tab.query))
                  _row(context, e, myId, aircraft),
              ],
              mine: switch (standing.kind) {
                StandingKind.ranked => _row(context, standing.row!, myId, aircraft, mine: true),
                StandingKind.outsideTop => Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('Outside the top ${board.entries.length}'),
                ),
                _ => null,
              },
            ),
          ),
        ],
      );
    },
  );
}
