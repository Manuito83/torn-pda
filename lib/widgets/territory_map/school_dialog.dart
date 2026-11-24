import 'package:material_ui/material_ui.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_usage.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/widgets/territory_map/closes_with_flight.dart';

// The daily has no id
typedef SchoolPick = ({SchoolFlight kind, String id});

Future<SchoolPick?> showSchool(BuildContext context, FlightHostController host) => showDialog<SchoolPick>(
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
          onPick: (id) => Navigator.of(dialog).pop((kind: SchoolFlight.lesson, id: id)),
          onRace: (id) => Navigator.of(dialog).pop((kind: SchoolFlight.race, id: id)),
          onContract: (id) => Navigator.of(dialog).pop((kind: SchoolFlight.contract, id: id)),
          onJob: (id) => Navigator.of(dialog).pop((kind: SchoolFlight.job, id: id)),
          onDaily: () => Navigator.of(dialog).pop((kind: SchoolFlight.daily, id: '')),
          onClose: () => Navigator.of(dialog).pop(),
        ),
      ),
    ),
  ),
);
