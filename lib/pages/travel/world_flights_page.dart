import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/travel/stock_events.dart';
import 'package:torn_pda/models/travel/travel_stats.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/world_flights_controller.dart';
import 'package:torn_pda/utils/number_formatter.dart';
import 'package:torn_pda/widgets/pda_scaffold.dart';
import 'package:torn_pda/widgets/territory_map/flights_globe.dart';

class WorldFlightsPage extends StatefulWidget {
  const WorldFlightsPage({super.key});

  @override
  State<WorldFlightsPage> createState() => _WorldFlightsPageState();
}

class _WorldFlightsPageState extends State<WorldFlightsPage> {
  late final _flights = WorldFlightsController(settings: context.read<SettingsProvider>());
  final _now = ValueNotifier(DateTime.now());
  late final AppLifecycleListener _lifecycle;

  bool get _running =>
      (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) == AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: (_) => setState(() => _flights.run(_running)));
    _flights.run(true);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _flights.dispose();
    _now.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    return PdaScaffold(
      appBar: AppBar(
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: context.read<SettingsProvider>().appBarTop ? 2 : 0,
        title: const Text('World flights', style: TextStyle(color: Colors.white)),
      ),
      body: Container(
        color: theme.currentTheme == AppTheme.extraDark ? Colors.black : Colors.transparent,
        child: ListenableBuilder(
          listenable: _flights,
          builder: (context, _) => Column(
            children: [
              Expanded(
                flex: 3,
                child: Stack(
                  children: [
                    // As tall as the page, sides cut
                    LayoutBuilder(
                      builder: (context, box) => ClipRect(
                        child: OverflowBox(
                          maxWidth: max(box.maxWidth, box.maxHeight),
                          child: FlightsGlobe(
                            land: _flights.land,
                            routes: _flights.routes ?? const [],
                            pulses: stockPulses(_flights.events, DateTime.now()),
                            flat: false,
                            now: _now,
                            running: _running,
                            spin: !MediaQuery.disableAnimationsOf(context),
                          ),
                        ),
                      ),
                    ),
                    if (_flights.loading && _flights.routes == null) const Center(child: CircularProgressIndicator()),
                    if (!_flights.failed && _flights.routes?.isEmpty == true)
                      const Center(child: Text('No flights yet', style: TextStyle(color: Colors.white))),
                  ],
                ),
              ),
              if (_flights.failed && !_flights.loading)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Flights unavailable', style: TextStyle(fontSize: 12, color: Colors.orange)),
                    TextButton(onPressed: _flights.refresh, child: const Text('Retry')),
                  ],
                ),
              // Kept so the globe never resizes
              Expanded(
                flex: 2,
                child: switch (_flights.stats) {
                  final stats? => _TravelStatsList(stats: stats),
                  null => const SizedBox.shrink(),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TravelStatsList extends StatelessWidget {
  const _TravelStatsList({required this.stats});

  final TravelStats stats;

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(text: value),
          ],
        ),
        style: small,
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        Text('Last 7 days', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        if (stats.flightsPerHour case final rate?)
          line(
            'Flights',
            [
              '$rate/h',
              if (stats.busiestHour case final hour?) 'busiest ${hour.toString().padLeft(2, '0')}:00 TCT',
            ].join(' - '),
          ),
        if (stats.fastestSellout case final record?)
          line(
            'Fastest sellout',
            '${record.name} in ${record.place}, ${formatBigNumbers(record.quantity)} in ${statsSpan(record.seconds)}',
          ),
        for (final place in stats.places) _placeTile(place, line),
      ],
    );
  }

  Widget _placeTile(PlaceStats place, Widget Function(String, String) line) {
    final summary = [
      if (place.flightsPerHour case final rate?) '$rate flights/h',
      if (place.medianStay case final stay?) 'stay ${statsSpan(stay)}',
    ].join(' - ');
    final details = [
      if (place.averageStay case final stay?) line('Average stay', statsSpan(stay)),
      if (place.bought.isNotEmpty)
        line('Most bought', place.bought.map((b) => '${b.name} ${formatBigNumbers(b.perDay)}/day').join(', ')),
      if (place.bestProfit.isNotEmpty)
        line('Best vs market', place.bestProfit.map((p) => '${p.name} +\$${formatBigNumbers(p.profit)}').join(', ')),
      if (place.fastestSellout case final record?)
        line('Fastest sellout', '${record.name}, ${formatBigNumbers(record.quantity)} in ${statsSpan(record.seconds)}'),
    ];
    final title = Text(place.place);
    final subtitle = summary.isEmpty ? null : Text(summary);
    if (details.isEmpty) {
      return ListTile(dense: true, contentPadding: EdgeInsets.zero, title: title, subtitle: subtitle);
    }
    return ExpansionTile(
      dense: true,
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      shape: const Border(),
      title: title,
      subtitle: subtitle,
      children: details,
    );
  }
}
