import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/travel/stock_events.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/world_flights_controller.dart';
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
            ],
          ),
        ),
      ),
    );
  }
}
