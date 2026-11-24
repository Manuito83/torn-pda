import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/territory_map/flight_board_compare.dart';
import 'package:torn_pda/models/territory_map/flight_board_factions.dart';
import 'package:torn_pda/models/territory_map/flight_board_labels.dart';
import 'package:torn_pda/models/territory_map/flight_boards.dart';
import 'package:torn_pda/providers/flight_boards_controller.dart';

class FactionLicenceTable extends StatelessWidget {
  const FactionLicenceTable({super.key, required this.boards, required this.licence, required this.onSort});

  final FlightBoardsController boards;
  final String licence;
  final ValueChanged<String> onSort;

  @override
  Widget build(BuildContext context) {
    final rows = boards.factionRows(FactionSort.licence, licence: licence).take(100).toList();
    final myId = boards.myFaction?.id;
    final all = boards.factions.data?.factions ?? const <BoardFaction>[];
    final mineColor = Theme.of(context).colorScheme.primary.withValues(alpha: 0.15);
    return ListView(
      children: [
        for (final l in boardLicences)
          if (licenceLeader(all, l.id) case final leader?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text('${mostLicenceLabel(l.id)}: ${factionShortName(leader)}'),
            ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columnSpacing: 18,
            sortColumnIndex: boardLicences.indexWhere((l) => l.id == licence) + 1,
            sortAscending: false,
            columns: [
              const DataColumn(label: Text('Faction')),
              for (final l in boardLicences)
                DataColumn(label: Text(l.name), numeric: true, onSort: (_, _) => onSort(l.id)),
            ],
            rows: [
              for (final f in rows)
                DataRow(
                  color: f.id == myId ? WidgetStatePropertyAll(mineColor) : null,
                  cells: [
                    DataCell(Text(factionShortName(f))),
                    for (final l in boardLicences) DataCell(Text('${f.licences[l.id] ?? 0}')),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}
