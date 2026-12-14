import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/territory_map/squawk_board_filters.dart';
import 'package:torn_pda/models/territory_map/squawk_board_labels.dart';
import 'package:torn_pda/models/territory_map/squawk_boards.dart';
import 'package:torn_pda/providers/squawk_boards_controller.dart';
import 'package:torn_pda/widgets/territory_map/squawk_board_parts.dart';

class RacersTab extends StatefulWidget {
  const RacersTab({super.key, required this.boards, required this.scope, required this.query});

  final SquawkBoardsController boards;
  final BoardScope scope;
  final String query;

  @override
  State<RacersTab> createState() => _RacersTabState();
}

class _RacersTabState extends State<RacersTab> {
  PointsPeriod _period = PointsPeriod.allTime;

  BoardRow _row(BoardRacer p, {bool mine = false}) => BoardRow(
    place: '#${p.placeIn(_period)}',
    name: p.name,
    tag: p.tag,
    value: '${p.pointsIn(_period)} pts',
    detail: [classList(p), if (p.secrets > 0) 'Secrets found: ${p.secrets}'].where((t) => t.isNotEmpty).join(' - '),
    mine: mine,
  );

  @override
  Widget build(BuildContext context) {
    final boards = widget.boards;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: SegmentedButton<PointsPeriod>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: PointsPeriod.allTime, label: Text('All time')),
              ButtonSegment(value: PointsPeriod.last30, label: Text('Last 30 days')),
            ],
            selected: {_period},
            onSelectionChanged: (s) => setState(() => _period = s.first),
          ),
        ),
        Expanded(
          child: BoardBody<RacersFile>(
            load: boards.racers,
            retry: boards.loadRacers,
            builder: (_) {
              final mine = boards.racerStanding(_period).row;
              return BoardList(
                rows: [
                  for (final p in boards.racerRows(_period, scope: widget.scope, query: widget.query))
                    _row(p, mine: p.id == mine?.id),
                ],
                mine: mine == null ? null : _row(mine, mine: true),
              );
            },
          ),
        ),
      ],
    );
  }
}

class HoursTab extends StatelessWidget {
  const HoursTab({super.key, required this.boards, required this.scope, required this.query});

  final SquawkBoardsController boards;
  final BoardScope scope;
  final String query;

  BoardRow _row(HoursRacer p, {bool mine = false}) => BoardRow(
    place: '#${p.rank}',
    name: p.name,
    tag: p.tag,
    value: hoursText(p.minutes),
    marks: [if (p.flagged) 'Under review'],
    mine: mine,
  );

  @override
  Widget build(BuildContext context) => BoardBody<HoursFile>(
    load: boards.hours,
    retry: boards.loadHours,
    builder: (_) {
      final mine = boards.hoursStanding().row;
      return BoardList(
        rows: [for (final p in boards.hourRows(scope: scope, query: query)) _row(p, mine: p.id == mine?.id)],
        mine: mine == null ? null : _row(mine, mine: true),
      );
    },
  );
}

class ClassesTab extends StatefulWidget {
  const ClassesTab({super.key, required this.boards, required this.scope, required this.query});

  final SquawkBoardsController boards;
  final BoardScope scope;
  final String query;

  @override
  State<ClassesTab> createState() => _ClassesTabState();
}

class _ClassesTabState extends State<ClassesTab> {
  String _classId = boardClasses.first.id;

  BoardRow _row(BoardRacer p, int? myId) {
    final held = p.classes[_classId]!;
    return BoardRow(
      place: held.n == null ? '-' : '#${held.n}',
      name: p.name,
      tag: p.tag,
      value: boardDateText(held.at),
      detail: held.mark == null ? null : 'Avg ${held.mark}',
      mine: p.id == myId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final boards = widget.boards;
    return Column(
      children: [
        BoardChips(
          labels: [for (final l in boardClasses) l.name],
          selected: boardClasses.indexWhere((l) => l.id == _classId),
          onPick: (i) => setState(() => _classId = boardClasses[i].id),
        ),
        Expanded(
          child: BoardBody<RacersFile>(
            load: boards.racers,
            retry: boards.loadRacers,
            builder: (file) {
              final holders = classHolders(file.racers, _classId);
              final shown = filterBoard(holders, boards.filterFor(widget.scope, query: widget.query));
              final mine = boards.racerStanding(PointsPeriod.allTime).row;
              final line = classOrderLine(mine, _classId);
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(racersCountLabel(holders.length), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  Expanded(
                    child: BoardList(
                      rows: [for (final p in shown) _row(p, mine?.id)],
                      mine: line == null
                          ? null
                          : Padding(
                              padding: const EdgeInsets.all(12),
                              child: Text(line, style: const TextStyle(fontWeight: FontWeight.w700)),
                            ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
