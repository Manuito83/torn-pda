import 'package:material_ui/material_ui.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/widgets/territory_map/closes_with_flight.dart';

Future<String?> showSchool(BuildContext context, FlightHostController host) => showDialog<String>(
  context: context,
  builder: (dialog) => ClosesWithFlight(
    host: host,
    child: Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ListenableBuilder(
        listenable: host.progress,
        builder: (_, _) => SchoolList(
          book: host.progress.book,
          level: host.progress.level,
          again: host.progress.sessionMissing,
          note: host.progress.sessionSyncing ? 'Syncing' : (host.progress.sessionFailed ? 'Not saved' : null),
          onPick: (id) => Navigator.of(dialog).pop(id),
          onClose: () => Navigator.of(dialog).pop(),
        ),
      ),
    ),
  ),
);
