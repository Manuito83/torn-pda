import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/territory_map/squawk_boards.dart';
import 'package:torn_pda/providers/squawk_boards_controller.dart';

class FactionPicker extends StatefulWidget {
  const FactionPicker({super.key, required this.boards});

  final SquawkBoardsController boards;

  @override
  State<FactionPicker> createState() => _FactionPickerState();
}

class _FactionPickerState extends State<FactionPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final found = widget.boards.factionRows(FactionSort.points, query: _query).take(40).toList();
    return AlertDialog(
      content: SizedBox(
        width: double.maxFinite,
        height: 360,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              onChanged: (q) => setState(() => _query = q),
              decoration: const InputDecoration(
                isDense: true,
                prefixIcon: Icon(Icons.search, size: 18),
                hintText: 'Name or tag',
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (final f in found)
                    ListTile(
                      dense: true,
                      title: Text(f.name),
                      trailing: Text(f.tag),
                      onTap: () => Navigator.of(context).pop(f.id),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
