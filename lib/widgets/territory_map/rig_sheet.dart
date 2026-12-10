import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/squawk_boarding.dart';
import 'package:torn_pda/models/territory_map/squawk_boards.dart';
import 'package:torn_pda/models/territory_map/squawk_briefing.dart';
import 'package:torn_pda/models/territory_map/squawk_usage.dart';
import 'package:torn_pda/providers/squawk_boards_controller.dart';
import 'package:torn_pda/providers/squawk_host_controller.dart';
import 'package:torn_pda/providers/squawk_scene_loader.dart';
import 'package:torn_pda/providers/friends_provider.dart';
import 'package:torn_pda/widgets/territory_map/squawk_boards_sheet.dart';
import 'package:torn_pda/widgets/territory_map/squawk_race_entry_dialog.dart';
import 'package:torn_pda/widgets/territory_map/locker_dialog.dart';
import 'package:torn_pda/widgets/territory_map/crew_book_dialog.dart';
import 'package:torn_pda/widgets/territory_map/map_sheet.dart';
import 'package:torn_pda/widgets/territory_map/parked_rig_art.dart';
import 'package:torn_pda/widgets/territory_map/course_dialog.dart';

class RigSheet extends StatefulWidget {
  const RigSheet({
    super.key,
    required this.host,
    required this.onBoard,
    required this.onCourse,
    required this.onRetry,
    this.onRace,
  });

  final SquawkHostController host;
  final ValueChanged<RigKind> onBoard;
  final ValueChanged<CoursePick> onCourse;
  final VoidCallback onRetry;

  final RaceReplayCall? onRace;

  @override
  State<RigSheet> createState() => _RigSheetState();
}

class _RigSheetState extends State<RigSheet> {
  late final SquawkBoardsController _boards;

  SquawkHostController get host => widget.host;

  @override
  void initState() {
    super.initState();
    _boards = host.boardsFor(Provider.of<FriendsProvider>(context, listen: false))..loadRacers();
  }

  Future<void> _openCourse(BuildContext context) async {
    host.progress.usage.count(squawkCourseOpenFeature);
    final pick = await showCourse(context, host);
    if (pick == null) return;
    host.progress.usage.count(squawkCourseFeature(pick.kind));
    widget.onCourse(pick);
  }

  @override
  Widget build(BuildContext context) {
    final portrait = MediaQuery.orientationOf(context) == Orientation.portrait;
    final world = host.loader.world, prep = host.loader.prep, kind = host.sheetRig;
    final strip = world == null
        ? null
        : switch (kind) {
            RigKind.sparrow => stripInUse(stripEnds(world.strips), host.weather, host.parked.spot),
            RigKind.jet => fastStripEnd(world, host.weather)?.name,
            RigKind.dragonfly => null,
          };
    final dark = host.night().dark;
    final asking = host.progress.desk.asking, open = rigOpen(kind, host.progress.book);
    final type = switch (kind) {
      RigKind.sparrow => 'Retractable single',
      RigKind.dragonfly => 'Light helicopter',
      RigKind.jet => 'Private jet',
    };
    return MapSheet(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rigNameOf(kind), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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
            if (strip != null) _Capsule('RWY $strip'),
            _Capsule(dayOrNight(dark)),
            _Capsule(windCapsule(host.weather)),
          ],
        ),
        const SizedBox(height: 12),
        if (!open)
          Text(
            kind == RigKind.dragonfly ? 'Duke has the key!' : 'Manuito has the key!',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        if (prep == SquawkPrep.failed)
          OutlinedButton.icon(
            onPressed: widget.onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Could not load. Retry'),
          )
        else if (open)
          prep == SquawkPrep.ready
              ? FilledButton.icon(
                  onPressed: asking
                      ? null
                      : () {
                          host.progress.usage.count(squawkBoardFeature);
                          widget.onBoard(kind);
                        },
                  icon: asking ? const _Wheel() : Icon(portrait ? Icons.screen_rotation : Icons.flight_takeoff),
                  label: const Text('Board'),
                )
              : const _BoardingWait(),
        if (host.courseShown) ...[
          TextButton.icon(
            onPressed: host.sceneReady ? () => _openCourse(context) : null,
            icon: asking ? const _Wheel() : const Icon(Icons.school_outlined),
            label: const Text('School'),
          ),
          TextButton.icon(
            onPressed: () {
              host.progress.usage.count(squawkLockerOpenFeature);
              showLocker(context, host);
            },
            icon: const Icon(Icons.checkroom_outlined),
            label: const Text('Locker'),
          ),
        ],
        TextButton.icon(
          onPressed: () {
            host.progress.usage.count(squawkCrewBookOpenFeature);
            showCrewBook(context, host, me: _boards.racerStanding(PointsPeriod.allTime).row);
          },
          icon: const Icon(Icons.menu_book_outlined),
          label: const Text('Logbook'),
        ),
        ListenableBuilder(
          listenable: _boards,
          builder: (_, _) => !host.boardsShown || _boards.racers.data == null
              ? const SizedBox.shrink()
              : TextButton.icon(
                  onPressed: () => showSquawkBoards(context, host, onRace: host.sceneReady ? widget.onRace : null),
                  icon: const Icon(Icons.leaderboard_outlined),
                  label: const Text('Boards'),
                ),
        ),
      ],
    );
  }
}

class _Wheel extends StatelessWidget {
  const _Wheel();

  @override
  Widget build(BuildContext context) =>
      const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2));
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
    icon: const _Wheel(),
    label: Text(boardingLine(boardingLineEvery * _step, _seed), maxLines: 1, overflow: TextOverflow.ellipsis),
  );
}

class LobbySheet extends StatelessWidget {
  const LobbySheet({super.key, required this.host});

  final SquawkHostController host;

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
