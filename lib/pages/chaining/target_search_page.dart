import 'dart:async';

import 'package:bot_toast/bot_toast.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/drawer.dart';
import 'package:torn_pda/models/player_search/player_search_results.dart';
import 'package:torn_pda/providers/ffscouter_cache_controller.dart';
import 'package:torn_pda/providers/player_search_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/targets_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/widgets/pda_scaffold.dart';
import 'package:torn_pda/widgets/player_search/player_search_filters_form.dart';
import 'package:torn_pda/widgets/player_search/player_search_tile.dart';

class TargetSearchPage extends StatefulWidget {
  const TargetSearchPage({super.key});

  @override
  State<TargetSearchPage> createState() => _TargetSearchPageState();
}

class _TargetSearchPageState extends State<TargetSearchPage> {
  final _search = Get.find<PlayerSearchController>();
  final _ffCache = Get.find<FFScouterCacheController>();
  late final TargetsProvider _targets = Provider.of<TargetsProvider>(context, listen: false);
  late final SettingsProvider _settings = Provider.of<SettingsProvider>(context, listen: false);
  late StreamSubscription _willPopSubscription;

  List<PlayerSearchResult> _results = [];
  Map<String, String>? _next;
  int? _total;
  final Set<int> _selected = {};
  bool _loading = false;
  String? _error;
  bool _sortByFf = false;
  int? _addedSoFar;

  bool get _ffEnabled => _settings.ffScouterEnabledStatus == 1 && _ffCache.remoteConfigEnabled;

  @override
  void initState() {
    super.initState();
    routeWithDrawer = false;
    routeName = "target_search";
    _willPopSubscription = _settings.willPopShouldGoBackStream.stream.listen((event) {
      if (mounted && routeName == "target_search") _goBack();
    });
  }

  @override
  void dispose() {
    routeWithDrawer = true;
    routeName = "chaining_targets";
    _willPopSubscription.cancel();
    super.dispose();
  }

  double? _fairFight(int id) => _ffEnabled ? _ffCache.get(id)?.fairFight : null;

  Future<void> _fetch(Map<String, String> query, {required bool more}) async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
      if (!more) {
        _results = [];
        _selected.clear();
        _next = null;
        _total = null;
      }
    });

    PlayerSearchResults? results;
    try {
      final outcome = await _search.search(query);
      results = outcome.results;
      if (mounted) {
        setState(() {
          _error = outcome.error ?? (results!.players.isEmpty && !more ? 'No players found' : null);
          if (results != null) {
            _results = [..._results, ...results.players];
            _next = results.next;
            _total = results.total ?? _total;
          }
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }

    if (results != null && _ffEnabled && results.players.isNotEmpty) {
      await _ffCache.ensureFresh(results.players.map((p) => p.id).toList());
      if (mounted) setState(() {});
    }
  }

  Future<void> _addSelected() async {
    final ids = _selected.toList();
    setState(() => _addedSoFar = 0);
    var added = 0;
    try {
      added = await _targets.addTargets(
        [for (final id in ids) '$id'],
        onProgress: (id, _) {
          if (!mounted) return;
          setState(() {
            _addedSoFar = _addedSoFar! + 1;
            _selected.remove(int.parse(id));
          });
        },
      );
    } finally {
      if (mounted) setState(() => _addedSoFar = null);
    }
    final failed = ids.length - added;
    BotToast.showText(
      text: failed == 0 ? 'Added $added targets' : 'Added $added targets, $failed failed',
      textStyle: const TextStyle(fontSize: 14, color: Colors.white),
      contentColor: failed == 0 ? Colors.green : Colors.orange[700]!,
      duration: const Duration(seconds: 3),
      contentPadding: const EdgeInsets.all(10),
    );
  }

  void _goBack() {
    routeWithDrawer = true;
    routeName = "chaining_targets";
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Provider.of<ThemeProvider>(context);
    return PdaScaffold(
      appBar: AppBar(
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: _settings.appBarTop ? 2 : 0,
        title: const Text("Search players", style: TextStyle(color: Colors.white)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: _goBack),
      ),
      margin: PdaScaffoldMargin.grey,
      body: Container(
        color: theme.currentTheme == AppTheme.extraDark ? Colors.black : Colors.transparent,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => FocusScope.of(context).unfocus(),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                  child: Column(
                    children: [
                      PlayerSearchFiltersForm(
                        enabled: !_loading && _addedSoFar == null,
                        onSearch: (filters) => _fetch(filters.toQuery(), more: false),
                      ),
                      const SizedBox(height: 10),
                      ..._resultsSection(),
                    ],
                  ),
                ),
              ),
              _addBar(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _resultsSection() {
    final existing = {for (final t in _targets.allTargets) t.playerId};
    final shown = _sortByFf ? sortByFairFight(_results, _fairFight) : _results;
    return [
      if (_results.isNotEmpty)
        Row(
          children: [
            Expanded(
              child: Text(
                _total == null ? "${_results.length} players" : "${_results.length} of $_total players",
                style: const TextStyle(fontSize: 12),
              ),
            ),
            if (_ffEnabled)
              TextButton.icon(
                icon: Icon(_sortByFf ? Icons.check_box : Icons.check_box_outline_blank, size: 18),
                label: const Text("Sort by FF", style: TextStyle(fontSize: 12)),
                onPressed: () => setState(() => _sortByFf = !_sortByFf),
              ),
          ],
        ),
      for (final player in shown)
        PlayerSearchTile(
          player: player,
          onTap: existing.contains(player.id) || _addedSoFar != null ? null : () => _toggle(player.id),
          leading: existing.contains(player.id)
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: Icon(Icons.check, size: 20, color: Colors.green),
                )
              : Checkbox(
                  value: _selected.contains(player.id),
                  onChanged: _addedSoFar != null ? null : (_) => _toggle(player.id),
                ),
          trailing: _ffEnabled ? _ffText(player.id) : null,
        ),
      if (_loading)
        const Padding(
          padding: EdgeInsets.all(12),
          child: Center(child: CircularProgressIndicator()),
        ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.orange[800]),
          ),
        ),
      if (_next != null && !_loading && _results.isNotEmpty)
        Center(
          child: TextButton(onPressed: () => _fetch(_next!, more: true), child: const Text("Load more")),
        ),
    ];
  }

  Widget _ffText(int id) {
    final ff = _fairFight(id);
    return Text(
      ff == null ? "FF ?" : "FF ${ff.toStringAsFixed(2)}",
      style: TextStyle(fontSize: 12, color: ff == null ? Colors.grey : null),
    );
  }

  void _toggle(int id) {
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  Widget _addBar() {
    if (_selected.isEmpty && _addedSoFar == null) return const SizedBox.shrink();
    final total = (_addedSoFar ?? 0) + _selected.length;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: ElevatedButton(
          onPressed: _addedSoFar != null ? null : _addSelected,
          child: Text(_addedSoFar == null ? "Add ${_selected.length} to targets" : "Adding $_addedSoFar of $total..."),
        ),
      ),
    );
  }
}
