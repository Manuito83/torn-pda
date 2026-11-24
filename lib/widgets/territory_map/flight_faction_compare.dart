import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/territory_map/flight_board_compare.dart';
import 'package:torn_pda/models/territory_map/flight_board_factions.dart';
import 'package:torn_pda/models/territory_map/flight_board_labels.dart';
import 'package:torn_pda/models/territory_map/flight_boards.dart';
import 'package:torn_pda/models/territory_map/flight_usage.dart';
import 'package:torn_pda/providers/flight_boards_controller.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/widgets/territory_map/closes_with_flight.dart';
import 'package:torn_pda/widgets/territory_map/flight_board_parts.dart';
import 'package:torn_pda/widgets/territory_map/flight_faction_licences.dart';
import 'package:torn_pda/widgets/territory_map/flight_faction_picker.dart';

const _views = ['Compare', 'Active', 'Licences', 'Points'];

class FactionsTab extends StatefulWidget {
  const FactionsTab({super.key, required this.host, required this.boards});

  final FlightHostController host;
  final FlightBoardsController boards;

  @override
  State<FactionsTab> createState() => _FactionsTabState();
}

class _FactionsTabState extends State<FactionsTab> {
  int _view = 0;
  PointsPeriod _period = PointsPeriod.allTime;
  String _licence = boardLicences.first.id;

  int? _left, _right;

  FlightBoardsController get _boards => widget.boards;

  @override
  void initState() {
    super.initState();
    _boards.loadFactions();
    _boards.loadPilots();
    widget.host.progress.count(flightCompareOpenFeature);
  }

  void _pickView(int i) {
    if (i == 0) widget.host.progress.count(flightCompareOpenFeature);
    setState(() => _view = i);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const SizedBox(height: 8),
      BoardChips(labels: _views, selected: _view, onPick: _pickView),
      Expanded(
        child: BoardBody<FactionsFile>(
          load: _boards.factions,
          retry: _boards.loadFactions,
          builder: (file) => switch (_view) {
            0 => _Compare(
              host: widget.host,
              boards: _boards,
              file: file,
              left: _left ?? _boards.myFaction?.id,
              right: _right ?? _boards.defaultRival?.id,
              onLeft: (id) => setState(() => _left = id),
              onRight: (id) => setState(() => _right = id),
            ),
            1 => _ranking(FactionSort.active),
            2 => FactionLicenceTable(boards: _boards, licence: _licence, onSort: (id) => setState(() => _licence = id)),
            _ => _ranking(_period == PointsPeriod.allTime ? FactionSort.points : FactionSort.points30),
          },
        ),
      ),
    ],
  );

  Widget _ranking(FactionSort sort) {
    final rows = _boards.factionRows(sort);
    final myId = _boards.myFaction?.id;
    return Column(
      children: [
        if (sort != FactionSort.active)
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
          child: BoardList(
            rows: [
              for (var i = 0; i < rows.length; i++)
                BoardRow(
                  place: '#${i + 1}',
                  name: rows[i].name,
                  tag: rows[i].tag,
                  value: factionRankValue(rows[i], sort),
                  detail: factionRankDetail(rows[i], sort),
                  mine: rows[i].id == myId,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Compare extends StatelessWidget {
  const _Compare({
    required this.host,
    required this.boards,
    required this.file,
    required this.left,
    required this.right,
    required this.onLeft,
    required this.onRight,
  });

  final FlightHostController host;
  final FlightBoardsController boards;
  final FactionsFile file;
  final int? left, right;
  final ValueChanged<int> onLeft, onRight;

  Future<void> _pick(BuildContext context, ValueChanged<int> done) async {
    final id = await showDialog<int>(
      context: context,
      builder: (_) => ClosesWithFlight(
        host: host,
        child: FactionPicker(boards: boards),
      ),
    );
    if (id != null) done(id);
  }

  @override
  Widget build(BuildContext context) {
    final a = factionById(file.factions, left ?? 0), b = factionById(file.factions, right ?? 0);
    final rows = compareRows(
      a,
      b,
      raceTitles: {for (final r in offeredRaces(host)) r.id: r.title},
      pilots: boards.pilots.data?.pilots,
    );
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              const SizedBox(width: 100),
              Expanded(child: _Header(a, () => _pick(context, onLeft))),
              Expanded(child: _Header(b, () => _pick(context, onRight))),
            ],
          ),
        ),
        for (final (label, x, y) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 100,
                  child: Text(label, style: TextStyle(color: muted, fontSize: 12)),
                ),
                Expanded(
                  child: Text(x, style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                Expanded(
                  child: Text(y, style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.faction, this.onTap);

  final BoardFaction? faction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    child: Text(faction == null ? 'Compare' : factionShortName(faction!), overflow: TextOverflow.ellipsis),
  );
}
