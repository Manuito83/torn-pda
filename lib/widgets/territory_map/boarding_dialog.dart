import 'package:material_ui/material_ui.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/providers/squawk_host_controller.dart';
import 'package:torn_pda/providers/squawk_scene_loader.dart';
import 'package:torn_pda/widgets/territory_map/closes_with_squawk.dart';

Future<BoardScenario?> showBoarding(BuildContext context, SquawkHostController host, BoardPhase phase) =>
    showDialog<BoardScenario>(
      context: context,
      builder: (dialog) => ClosesWithSquawk(
        host: host,
        child: ListenableBuilder(
          listenable: host,
          builder: (_, _) {
            final passed = boardPassed(host.progress.book), ready = host.sceneReady;
            return SimpleDialog(
              title: Text(switch (host.loader.prep) {
                SquawkPrep.failed => 'Could not load. Tap it again',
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
