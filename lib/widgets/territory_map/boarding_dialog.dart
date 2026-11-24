import 'package:material_ui/material_ui.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/providers/flight_scene_loader.dart';
import 'package:torn_pda/widgets/territory_map/closes_with_flight.dart';

Future<BoardScenario?> showBoarding(BuildContext context, FlightHostController host, BoardPhase phase) =>
    showDialog<BoardScenario>(
      context: context,
      builder: (dialog) => ClosesWithFlight(
        host: host,
        child: ListenableBuilder(
          listenable: host,
          builder: (_, _) {
            final passed = boardPassed(host.progress.book), ready = host.sceneReady;
            return SimpleDialog(
              title: Text(switch (host.loader.prep) {
                FlightPrep.failed => 'Could not load. Tap it again',
                _ => ready ? 'Board this airliner' : 'Boarding...',
              }),
              children: [
                for (final scenario in boardChoices(phase))
                  ListTile(
                    enabled: ready,
                    leading: Icon(passed.contains(scenario) ? Icons.check_circle : Icons.flight),
                    title: Text(scenario.title),
                    onTap: () => Navigator.of(dialog).pop(scenario),
                  ),
              ],
            );
          },
        ),
      ),
    );
