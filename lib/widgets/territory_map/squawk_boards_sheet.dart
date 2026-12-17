import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/territory_map/squawk_board_filters.dart';
import 'package:torn_pda/models/territory_map/squawk_usage.dart';
import 'package:torn_pda/providers/squawk_boards_controller.dart';
import 'package:torn_pda/providers/squawk_host_controller.dart';
import 'package:torn_pda/providers/friends_provider.dart';
import 'package:torn_pda/widgets/territory_map/closes_with_squawk.dart';
import 'package:torn_pda/widgets/territory_map/squawk_boards_racers.dart';
import 'package:torn_pda/widgets/territory_map/squawk_boards_races.dart';
import 'package:torn_pda/widgets/territory_map/squawk_faction_compare.dart';
import 'package:torn_pda/widgets/territory_map/squawk_race_entry_dialog.dart';

const _tabNames = ['Pilots', 'Hours', 'Races', 'Licences', 'Factions'];

Future<void> showSquawkBoards(BuildContext context, SquawkHostController host, {RaceReplayCall? onRace}) {
  final boards = host.boardsFor(Provider.of<FriendsProvider>(context, listen: false));
  host.progress.count(squawkBoardsOpenFeature);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => ClosesWithSquawk(
      host: host,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.88,
        child: SquawkBoardsSheet(host: host, boards: boards, onRace: onRace),
      ),
    ),
  );
}

class SquawkBoardsSheet extends StatefulWidget {
  const SquawkBoardsSheet({super.key, required this.host, required this.boards, this.onRace});

  final SquawkHostController host;
  final SquawkBoardsController boards;
  final RaceReplayCall? onRace;

  @override
  State<SquawkBoardsSheet> createState() => _SquawkBoardsSheetState();
}

class _SquawkBoardsSheetState extends State<SquawkBoardsSheet> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: _tabNames.length, vsync: this)..addListener(_tabChanged);
  BoardScope _scope = BoardScope.everyone;
  String _query = '';

  SquawkBoardsController get _boards => widget.boards;

  @override
  void initState() {
    super.initState();
    widget.host.progress.count(squawkRacersOpenFeature);
    _boards.loadRacers();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _tabChanged() {
    if (_tabs.indexIsChanging) return;
    switch (_tabs.index) {
      case 0 || 3:
        _boards.loadRacers();
      case 1:
        _boards.loadHours();
      case 2:
        _boards.loadStats();
      case 4:
        widget.host.progress.count(squawkFactionsOpenFeature);
        _boards.loadFactions();
    }
    setState(() {});
  }

  void _race(String race, Uint8List replay, String racer) {
    Navigator.of(context).pop();
    widget.onRace?.call(race, replay, racer);
  }

  void _pickScope(BoardScope scope) {
    if (scope == BoardScope.myFaction) widget.host.progress.count(squawkFilterFactionFeature);
    if (scope == BoardScope.friends) widget.host.progress.count(squawkFilterFriendsFeature);
    setState(() => _scope = scope);
  }

  @override
  Widget build(BuildContext context) {
    final factions = _tabs.index == 4;
    final ink = Theme.of(context).colorScheme.onSurface;
    return SafeArea(
      top: false,
      child: Column(
        children: [
          TabBar(
            controller: _tabs,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: ink,
            unselectedLabelColor: ink.withValues(alpha: 0.6),
            tabs: [for (final name in _tabNames) Tab(text: name)],
          ),
          if (!factions) _FilterBar(scope: _scope, onScope: _pickScope, onQuery: (q) => setState(() => _query = q)),
          Expanded(
            child: ListenableBuilder(
              listenable: _boards,
              builder: (_, _) => TabBarView(
                controller: _tabs,
                children: [
                  RacersTab(boards: _boards, scope: _scope, query: _query),
                  HoursTab(boards: _boards, scope: _scope, query: _query),
                  RacesTab(
                    host: widget.host,
                    boards: _boards,
                    scope: _scope,
                    query: _query,
                    onRace: widget.onRace == null ? null : _race,
                  ),
                  ClassesTab(boards: _boards, scope: _scope, query: _query),
                  FactionsTab(host: widget.host, boards: _boards),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.scope, required this.onScope, required this.onQuery});

  final BoardScope scope;
  final ValueChanged<BoardScope> onScope;
  final ValueChanged<String> onQuery;

  static const _labels = {
    BoardScope.everyone: 'Everyone',
    BoardScope.myFaction: 'My faction',
    BoardScope.friends: 'Friends',
  };

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
    child: Column(
      children: [
        Row(
          children: [
            for (final MapEntry(:key, :value) in _labels.entries)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(value),
                  selected: scope == key,
                  onSelected: (_) => onScope(key),
                ),
              ),
          ],
        ),
        TextField(
          onChanged: onQuery,
          decoration: const InputDecoration(
            isDense: true,
            prefixIcon: Icon(Icons.search, size: 18),
            hintText: 'Name or tag',
          ),
        ),
      ],
    ),
  );
}
