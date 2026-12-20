import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/player_search/player_search_filters.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/widgets/segmented_toggle.dart';

class PlayerSearchFiltersForm extends StatefulWidget {
  const PlayerSearchFiltersForm({super.key, required this.onSearch, this.enabled = true});

  final void Function(PlayerSearchFilters filters) onSearch;
  final bool enabled;

  @override
  State<PlayerSearchFiltersForm> createState() => _PlayerSearchFiltersFormState();
}

class _PlayerSearchFiltersFormState extends State<PlayerSearchFiltersForm> {
  final _minLevel = TextEditingController();
  final _maxLevel = TextEditingController();
  final _minOffences = TextEditingController();
  final _maxOffences = TextEditingController();
  final _minDaysOld = TextEditingController();
  final _maxDaysOld = TextEditingController();
  PlayerSearchStatus? _status;
  InactiveSince? _inactiveSince;
  PlayerSearchSort _sortBy = PlayerSearchSort.level;
  bool _descending = false;

  @override
  void dispose() {
    for (final c in [_minLevel, _maxLevel, _minOffences, _maxOffences, _minDaysOld, _maxDaysOld]) {
      c.dispose();
    }
    super.dispose();
  }

  PlayerSearchFilters _filters() {
    int? read(TextEditingController c) => int.tryParse(c.text.trim());
    return PlayerSearchFilters(
      minLevel: read(_minLevel),
      maxLevel: read(_maxLevel),
      status: _status,
      inactiveSince: _inactiveSince,
      minOffences: read(_minOffences),
      maxOffences: read(_maxOffences),
      minDaysOld: read(_minDaysOld),
      maxDaysOld: read(_maxDaysOld),
      sortBy: _sortBy,
      descending: _descending,
    );
  }

  @override
  Widget build(BuildContext context) {
    final mainText = Provider.of<ThemeProvider>(context).mainText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _rangeRow("Level", _minLevel, _maxLevel),
        _rangeRow("Offences", _minOffences, _maxOffences),
        _rangeRow("Account age (days)", _minDaysOld, _maxDaysOld),
        const SizedBox(height: 8),
        _row(
          "Status",
          _toggle(
            SegmentedToggle(
              selectedIndex: _status?.index,
              allowDeselect: true,
              itemWidth: 90,
              labels: const ["Okay", "No faction"],
              onToggle: (i) => setState(() => _status = i == null ? null : PlayerSearchStatus.values[i]),
            ),
          ),
        ),
        _row(
          "Inactive for",
          _toggle(
            SegmentedToggle(
              selectedIndex: _inactiveSince?.index,
              allowDeselect: true,
              itemWidth: 72,
              labels: const ["Week", "Month", "Year"],
              onToggle: (i) => setState(() => _inactiveSince = i == null ? null : InactiveSince.values[i]),
            ),
          ),
        ),
        _row(
          "Sort by",
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButton<PlayerSearchSort>(
                value: _sortBy,
                isDense: true,
                style: TextStyle(fontSize: 13, color: mainText),
                items: [
                  for (final sort in PlayerSearchSort.values)
                    DropdownMenuItem(
                      value: sort,
                      child: Text(switch (sort) {
                        PlayerSearchSort.level => "Level",
                        PlayerSearchSort.lastAction => "Last action",
                        PlayerSearchSort.age => "Account age",
                      }),
                    ),
                ],
                onChanged: (sort) => setState(() => _sortBy = sort ?? _sortBy),
              ),
              IconButton(
                icon: Icon(_descending ? Icons.arrow_downward : Icons.arrow_upward, size: 18),
                tooltip: _descending ? "Descending" : "Ascending",
                onPressed: () => setState(() => _descending = !_descending),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: ElevatedButton.icon(
            icon: const Icon(Icons.search),
            label: const Text("Search"),
            onPressed: widget.enabled ? () => widget.onSearch(_filters()) : null,
          ),
        ),
      ],
    );
  }

  Widget _rangeRow(String title, TextEditingController min, TextEditingController max) {
    Widget field(TextEditingController c, String hint) => SizedBox(
      width: 90,
      child: TextField(
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(isDense: true, hintText: hint, border: const OutlineInputBorder()),
      ),
    );
    return _row(title, Row(children: [field(min, "Min"), const SizedBox(width: 8), field(max, "Max")]));
  }

  Widget _toggle(Widget toggle) => SizedBox(height: 30, child: toggle);

  Widget _row(String title, Widget child) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(title, style: const TextStyle(fontSize: 13))),
          child,
        ],
      ),
    );
  }
}
