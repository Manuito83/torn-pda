import 'package:flutter/services.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/foreign_stock_sort.dart';
import 'package:torn_pda/models/travel/stock_sources.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';
import 'package:torn_pda/widgets/travel/country_code_and_flag.dart';
import 'package:torn_pda/widgets/travel/stock_options_sheet.dart';
import 'package:torn_pda/widgets/travel/stock_window_header.dart';

Widget _row(String label, Widget control) {
  return Row(
    children: [
      Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
      control,
    ],
  );
}

class StockTripOptions extends StatelessWidget {
  final TravelTicket? flightTicket;
  final ValueChanged<bool> onFlightTicketAnswer;
  final TravelTicket ticket;
  final ValueChanged<TravelTicket> onTicketChanged;
  final int capacity;
  final ValueChanged<int> onCapacityChanged;
  final int fee;
  final ValueChanged<int> onFeeChanged;

  const StockTripOptions({
    required this.flightTicket,
    required this.onFlightTicketAnswer,
    required this.ticket,
    required this.onTicketChanged,
    required this.capacity,
    required this.onCapacityChanged,
    required this.fee,
    required this.onFeeChanged,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const StockSheetTitle('Trip'),
        if (flightTicket case final flight?)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FlightTicketQuestion(flight: flight, onAnswer: onFlightTicketAnswer),
          ),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<TravelTicket>(
            segments: [
              for (final MapEntry(key: value, value: name) in travelTicketNames.entries)
                ButtonSegment(
                  value: value,
                  label: Text(name, style: const TextStyle(fontSize: 11)),
                ),
            ],
            selected: {ticket},
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            onSelectionChanged: (selection) => onTicketChanged(selection.first),
          ),
        ),
        Row(
          children: [
            Text('Capacity: $capacity', style: const TextStyle(fontSize: 13)),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(MdiIcons.minus, size: 18),
              onPressed: capacity > 1 ? () => onCapacityChanged(capacity - 1) : null,
            ),
            Expanded(
              child: Slider(
                value: capacity.clamp(1, 44).toDouble(),
                min: 1,
                max: 44,
                divisions: 43,
                label: capacity.toString(),
                onChanged: (value) => onCapacityChanged(value.round()),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(MdiIcons.plus, size: 18),
              onPressed: capacity < 44 ? () => onCapacityChanged(capacity + 1) : null,
            ),
          ],
        ),
        _row(
          'Market selling fee (%)',
          SizedBox(
            width: 60,
            height: 30,
            child: TextFormField(
              initialValue: fee.toString(),
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14),
              decoration: const InputDecoration(
                contentPadding: EdgeInsets.all(5),
                border: OutlineInputBorder(),
                counterText: "",
              ),
              maxLength: 3,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                TextInputFormatter.withFunction((oldValue, newValue) {
                  if (newValue.text.isEmpty) return newValue;
                  final value = int.tryParse(newValue.text);
                  if (value == null || value > 100) return oldValue;
                  return newValue;
                }),
              ],
              onChanged: (value) {
                final fee = int.tryParse(value);
                if (fee != null) onFeeChanged(fee);
              },
            ),
          ),
        ),
      ],
    );
  }
}

class StockClockOptions extends StatelessWidget {
  final bool onlyFits;
  final ValueChanged<bool> onOnlyFitsChanged;
  final Set<TravelClock> clocks;
  final Map<TravelClock, String> clockTimes;
  final ValueChanged<TravelClock> onClockTapped;
  final TravelLimit? limit;
  final String? limitTime;
  final bool ocLoading;
  final bool ocFailed;

  const StockClockOptions({
    required this.onlyFits,
    required this.onOnlyFitsChanged,
    required this.clocks,
    required this.clockTimes,
    required this.onClockTapped,
    required this.limit,
    required this.limitTime,
    required this.ocLoading,
    required this.ocFailed,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StockSheetTitle(
          'Only trips that fit',
          trailing: Row(
            children: [
              if (ocLoading) const SizedBox.square(dimension: 12, child: CircularProgressIndicator(strokeWidth: 1.5)),
              if (ocFailed)
                Text('OC unavailable', style: TextStyle(fontSize: 11, color: themeProvider.getTextColor(Colors.red))),
              Switch(
                value: onlyFits,
                onChanged: onOnlyFitsChanged,
                activeTrackColor: Colors.lightGreenAccent,
                activeThumbColor: Colors.green,
              ),
            ],
          ),
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final clock in TravelClock.values)
              FilterChip(
                label: Text.rich(
                  TextSpan(
                    text: travelClockNames[clock],
                    children: [
                      TextSpan(
                        text: '  ${clockTimes[clock] ?? 'ready'}',
                        style: TextStyle(fontSize: 10, color: themeProvider.mainText.withAlpha(160)),
                      ),
                    ],
                  ),
                  style: const TextStyle(fontSize: 11),
                ),
                selected: clocks.contains(clock),
                selectedColor: Colors.green.withAlpha(70),
                side: BorderSide(color: clocks.contains(clock) ? Colors.green : Colors.grey.withAlpha(90)),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => onClockTapped(clock),
              ),
          ],
        ),
        if (onlyFits && limit != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Back by $limitTime - ${travelClockNames[limit!.reason]}',
              style: TextStyle(fontSize: 12, color: Colors.orange[800]),
            ),
          ),
      ],
    );
  }
}

class StockViewOptions extends StatelessWidget {
  final List<StockSort> sorts;
  final StockSortType? sort;
  final ValueChanged<StockSort> onSortSelected;

  // Null while loading
  final String? lastUpdate;
  final String? provider;
  final List<({String label, bool value, ValueChanged<bool> onChanged})> displaySwitches;
  final List<StockSource> sources;
  final ValueChanged<StockSource> onSourceChanged;
  // Null hides the switch
  final bool? mix;
  final Set<StockSource> excluded;
  final ValueChanged<bool> onMixChanged;

  final List<ForeignStock> hiddenStocks;
  final Map<int, String> blacklistedItems;
  final void Function(int? id, String? countryCode) onUnhide;
  final ValueChanged<int> onUnblacklist;

  const StockViewOptions({
    required this.sorts,
    required this.sort,
    required this.onSortSelected,
    required this.lastUpdate,
    required this.provider,
    required this.displaySwitches,
    required this.sources,
    required this.onSourceChanged,
    required this.mix,
    required this.excluded,
    required this.onMixChanged,
    required this.hiddenStocks,
    required this.blacklistedItems,
    required this.onUnhide,
    required this.onUnblacklist,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_sort(), _display(context), _hidden()]);
  }

  Widget _sort() {
    return Column(
      children: [
        const StockSheetTitle('Sort'),
        for (final choice in sorts)
          InkWell(
            onTap: () => onSortSelected(choice),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(
                    choice.type == sort ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    size: 18,
                    color: choice.type == sort ? Colors.orange[800] : Colors.grey,
                  ),
                  const SizedBox(width: 10),
                  Text(choice.description!, style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _display(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const StockSheetTitle('Display'),
        Text(
          lastUpdate == null
              ? 'Fetching data...'
              : 'Last server update: $lastUpdate${provider == null ? '' : ' - Provider: $provider'}',
          style: TextStyle(fontSize: 11, color: Colors.grey[600]),
        ),
        for (final option in displaySwitches)
          _row(
            option.label,
            Switch(
              value: option.value,
              onChanged: option.onChanged,
              activeTrackColor: Colors.lightGreenAccent,
              activeThumbColor: Colors.green,
            ),
          ),
        _row(
          'Data provider',
          SegmentedButton<StockSource>(
            segments: [
              for (final source in StockSource.values)
                if (sources.contains(source))
                  ButtonSegment(
                    value: source,
                    label: Text(
                      source == StockSource.tornPda ? 'Torn PDA\nDatabase' : source.label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
            ],
            selected: {sources.first},
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            onSelectionChanged: (selection) => onSourceChanged(selection.first),
          ),
        ),
        Text(
          stockSourceSubtitle(sources.first, excluded),
          style: TextStyle(
            fontSize: 11,
            color: sources.first == StockSource.tornPda
                ? theme.mainText.withValues(alpha: 0.7)
                : theme.getTextColor(Colors.orange[800]),
          ),
        ),
        if (mix case final mixing? when sources.first == StockSource.tornPda)
          _row(
            'Mix sources',
            Switch(
              value: mixing,
              onChanged: onMixChanged,
              activeTrackColor: Colors.lightGreenAccent,
              activeThumbColor: Colors.green,
            ),
          ),
      ],
    );
  }

  Widget _hidden() {
    Widget undoRow(VoidCallback onUndo, List<Widget> children) {
      return Row(
        children: [
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.undo, size: 20), onPressed: onUndo),
          ...children,
        ],
      );
    }

    const none = Padding(
      padding: EdgeInsets.only(bottom: 4),
      child: Text('None', style: TextStyle(fontSize: 12, color: Colors.grey)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const StockSheetTitle('Hidden stocks'),
        if (hiddenStocks.isEmpty) none,
        for (final stock in hiddenStocks)
          undoRow(() => onUnhide(stock.id, stock.countryCode), [
            Expanded(child: Text(stock.name ?? '', style: const TextStyle(fontSize: 13))),
            CountryCodeAndFlag(stock: stock, dense: true),
          ]),
        const StockSheetTitle('Blacklisted items'),
        if (blacklistedItems.isEmpty) none,
        for (final MapEntry(key: id, value: name) in blacklistedItems.entries)
          undoRow(() => onUnblacklist(id), [
            Expanded(child: Text('$name (all countries)', style: const TextStyle(fontSize: 13))),
          ]),
      ],
    );
  }
}
