import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_boarding.dart';
import 'package:torn_pda/models/territory_map/flight_boards.dart';
import 'package:torn_pda/models/territory_map/flight_briefing.dart';
import 'package:torn_pda/models/territory_map/flight_usage.dart';
import 'package:torn_pda/providers/flight_boards_controller.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/providers/flight_scene_loader.dart';
import 'package:torn_pda/providers/friends_provider.dart';
import 'package:torn_pda/widgets/territory_map/flight_boards_sheet.dart';
import 'package:torn_pda/widgets/territory_map/flight_race_entry_dialog.dart';
import 'package:torn_pda/widgets/territory_map/locker_dialog.dart';
import 'package:torn_pda/widgets/territory_map/logbook_dialog.dart';
import 'package:torn_pda/widgets/territory_map/map_sheet.dart';
import 'package:torn_pda/widgets/territory_map/parked_aircraft_art.dart';
import 'package:torn_pda/widgets/territory_map/school_dialog.dart';

class AircraftSheet extends StatefulWidget {
  const AircraftSheet({
    super.key,
    required this.host,
    required this.onBoard,
    required this.onSchool,
    required this.onRetry,
    this.onRace,
  });

  final FlightHostController host;
  final ValueChanged<AircraftKind> onBoard;
  final ValueChanged<SchoolPick> onSchool;
  final VoidCallback onRetry;

  final RaceGhostCall? onRace;

  @override
  State<AircraftSheet> createState() => _AircraftSheetState();
}

class _AircraftSheetState extends State<AircraftSheet> {
  late final FlightBoardsController _boards;

  FlightHostController get host => widget.host;

  @override
  void initState() {
    super.initState();
    _boards = host.boardsFor(Provider.of<FriendsProvider>(context, listen: false))..loadPilots();
  }

  Future<void> _openSchool(BuildContext context) async {
    host.progress.usage.count(flightSchoolOpenFeature);
    final pick = await showSchool(context, host);
    if (pick == null) return;
    host.progress.usage.count(flightSchoolFeature(pick.kind));
    widget.onSchool(pick);
  }

  @override
  Widget build(BuildContext context) {
    final portrait = MediaQuery.orientationOf(context) == Orientation.portrait;
    final world = host.loader.world, prep = host.loader.prep, kind = host.sheetAircraft;
    final runway = world == null
        ? null
        : switch (kind) {
            AircraftKind.sparrow => runwayInUse(runwayEnds(world.runways), host.weather, host.parked.spot),
            AircraftKind.jet => jetRunwayEnd(world, host.weather)?.name,
            AircraftKind.dragonfly => null,
          };
    final dark = host.night().dark;
    final asking = host.progress.desk.asking, open = aircraftOpen(kind, host.progress.book);
    final type = switch (kind) {
      AircraftKind.sparrow => 'Retractable single',
      AircraftKind.dragonfly => 'Light helicopter',
      AircraftKind.jet => 'Private jet',
    };
    return MapSheet(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(aircraftNameOf(kind), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Text(type, style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ],
      ),
      onClose: host.closeSheet,
      endGap: mapSheetEndGap,
      fitContent: true,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (runway != null) _Capsule('RWY $runway'),
            _Capsule(dayOrNight(dark)),
            _Capsule(windCapsule(host.weather)),
          ],
        ),
        const SizedBox(height: 12),
        if (!open)
          Text(
            kind == AircraftKind.dragonfly ? 'Duke has the key!' : 'Manuito has the key!',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        if (prep == FlightPrep.failed)
          OutlinedButton.icon(
            onPressed: widget.onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Could not load. Retry'),
          )
        else if (open)
          prep == FlightPrep.ready
              ? FilledButton.icon(
                  onPressed: asking
                      ? null
                      : () {
                          host.progress.usage.count(flightBoardFeature);
                          widget.onBoard(kind);
                        },
                  icon: Icon(portrait ? Icons.screen_rotation : Icons.flight_takeoff),
                  label: const Text('Board'),
                )
              : const _BoardingWait(),
        if (host.schoolShown) ...[
          TextButton.icon(
            onPressed: host.sceneReady ? () => _openSchool(context) : null,
            icon: asking
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.school_outlined),
            label: const Text('School'),
          ),
          TextButton.icon(
            onPressed: () {
              host.progress.usage.count(flightLockerOpenFeature);
              showLocker(context, host);
            },
            icon: const Icon(Icons.checkroom_outlined),
            label: const Text('Locker'),
          ),
        ],
        TextButton.icon(
          onPressed: () {
            host.progress.usage.count(flightLogbookOpenFeature);
            showLogbook(context, host, me: _boards.pilotStanding(PointsPeriod.allTime).row);
          },
          icon: const Icon(Icons.menu_book_outlined),
          label: const Text('Logbook'),
        ),
        ListenableBuilder(
          listenable: _boards,
          builder: (_, _) => !host.boardsShown || _boards.pilots.data == null
              ? const SizedBox.shrink()
              : TextButton.icon(
                  onPressed: () => showFlightBoards(context, host, onRace: host.sceneReady ? widget.onRace : null),
                  icon: const Icon(Icons.leaderboard_outlined),
                  label: const Text('Boards'),
                ),
        ),
      ],
    );
  }
}

class _BoardingWait extends StatefulWidget {
  const _BoardingWait();

  @override
  State<_BoardingWait> createState() => _BoardingWaitState();
}

class _BoardingWaitState extends State<_BoardingWait> {
  final _seed = Random().nextInt(1 << 31);
  late final Timer _tick;
  int _step = 0;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(boardingLineEvery, (_) => setState(() => _step++));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: null,
    icon: const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
    label: Text(boardingLine(boardingLineEvery * _step, _seed), maxLines: 1, overflow: TextOverflow.ellipsis),
  );
}

class HangarSheet extends StatelessWidget {
  const HangarSheet({super.key, required this.host});

  final FlightHostController host;

  @override
  Widget build(BuildContext context) => MapSheet(
    title: const Text('Hangar 3', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
    onClose: host.closeDoorSheet,
    endGap: mapSheetEndGap,
    fitContent: true,
    children: const [Text('Locked. Ask the tower')],
  );
}

class _Capsule extends StatelessWidget {
  const _Capsule(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)),
    child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
  );
}
