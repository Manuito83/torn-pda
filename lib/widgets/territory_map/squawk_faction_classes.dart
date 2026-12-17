import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/territory_map/squawk_board_compare.dart';
import 'package:torn_pda/models/territory_map/squawk_board_factions.dart';
import 'package:torn_pda/models/territory_map/squawk_board_labels.dart';
import 'package:torn_pda/models/territory_map/squawk_boards.dart';
import 'package:torn_pda/providers/squawk_boards_controller.dart';

class FactionClassTable extends StatelessWidget {
  const FactionClassTable({super.key, required this.boards, required this.classId, required this.onSort});

  final SquawkBoardsController boards;
  final String classId;
  final ValueChanged<String> onSort;

  @override
  Widget build(BuildContext context) {
    final rows = boards.factionRows(FactionSort.classId, classId: classId).take(100).toList();
    final myId = boards.myFaction?.id;
    final all = boards.factions.data?.factions ?? const <BoardFaction>[];
    final mineColor = Theme.of(context).colorScheme.primary.withValues(alpha: 0.15);
    return ListView(
      children: [
        for (final l in boardClasses)
          if (classLeader(all, l.id) case final leader?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text('${mostClassLabel(l.id)}: ${factionShortName(leader)}'),
            ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columnSpacing: 18,
            sortColumnIndex: boardClasses.indexWhere((l) => l.id == classId) + 1,
            sortAscending: false,
            columns: [
              const DataColumn(label: Text('Faction')),
              for (final l in boardClasses)
                DataColumn(label: Text(l.name), numeric: true, onSort: (_, _) => onSort(l.id)),
            ],
            rows: [
              for (final f in rows)
                DataRow(
                  color: f.id == myId ? WidgetStatePropertyAll(mineColor) : null,
                  cells: [
                    DataCell(Text(factionShortName(f))),
                    for (final l in boardClasses) DataCell(Text('${f.classes[l.id] ?? 0}')),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}
