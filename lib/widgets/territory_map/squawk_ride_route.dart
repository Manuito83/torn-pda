import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/squawk_usage.dart';
import 'package:torn_pda/providers/squawk_host_controller.dart';
import 'package:torn_pda/providers/squawk_ride_tally.dart';
import 'package:torn_pda/widgets/territory_map/city_life_layer.dart' show showMapToast;
import 'package:torn_pda/widgets/territory_map/closes_with_squawk.dart';
import 'package:torn_pda/widgets/territory_map/rig_badge.dart';
import 'package:torn_pda/widgets/territory_map/squawk_board_parts.dart';
import 'package:torn_pda/widgets/territory_map/locker_dialog.dart';

const _turnWait = Duration(seconds: 2);
const _coverFade = Duration(milliseconds: 180);

CameraShot flatMapCamera(TransformationController transform, RenderBox view, Size screen) {
  final scale = transform.value.getMaxScaleOnAxis();
  return mapShot(transform.toScene(view.globalToLocal(screen.center(Offset.zero))), screen.height / scale);
}

CameraShot centreFlatMap(TransformationController transform, RenderBox view, Size screen, Offset spot) {
  final scale = transform.value.getMaxScaleOnAxis();
  final translation = view.globalToLocal(screen.center(Offset.zero)) - spot * scale;
  transform.value = Matrix4.identity()
    ..setTranslationRaw(translation.dx, translation.dy, 0)
    ..scaleByDouble(scale, scale, scale, 1);
  // May clamp near the edge
  return flatMapCamera(transform, view, screen);
}

class _MapCover extends StatelessWidget {
  const _MapCover(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: _coverFade,
    builder: (_, t, _) => ColoredBox(
      color: color.withValues(alpha: t),
      child: const SizedBox.expand(),
    ),
  );
}

// Null when the player backs out
Future<SessionTicket?> askTicket(
  BuildContext context,
  SquawkHostController host,
  String task, {
  BoardSpot? spot,
}) async {
  Future<SessionTicket> ask() => host.progress.sessionTicket(task, board: spot);
  final ticket = await ask();
  if (!ticket.missed || !context.mounted) return ticket;
  // The scene drops after 30 s
  host.loader.keep();
  final chosen = await showDialog<SessionTicket>(
    context: context,
    barrierDismissible: false,
    builder: (_) => ClosesWithSquawk(
      host: host,
      child: _NoServerDialog(host: host, ticket: ticket, ask: ask),
    ),
  );
  if (chosen == null) host.boardsClosed();
  return chosen;
}

class _NoServerDialog extends StatelessWidget {
  const _NoServerDialog({required this.host, required this.ticket, required this.ask});

  final SquawkHostController host;
  final SessionTicket ticket;
  final Future<SessionTicket> Function() ask;

  Future<void> _retry(BuildContext context) async {
    final again = await ask();
    if (again.missed || !context.mounted) return;
    // Already closing, the map is next
    if (ModalRoute.isCurrentOf(context) ?? false) Navigator.of(context).pop(again);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: host.progress,
    builder: (_, _) {
      final asking = host.progress.desk.asking;
      return AlertDialog(
        title: const Text("Can't reach the server"),
        content: const Text("This flight won't count."),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(context).pop(ticket), child: const Text('Fly anyway')),
          TextButton(
            onPressed: asking ? null : () => _retry(context),
            child: asking
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Retry'),
          ),
        ],
      );
    },
  );
}

Future<void> rideFromMap(
  BuildContext context,
  SquawkHostController host, {
  required Color background,
  required CameraShot Function() mapCamera,
  required CameraShot Function(Offset spot) centreMap,
  String? lesson,
  String? race,
  String? contract,
  String? job,
  ({BoardSpot spot, BoardScenario scenario})? board,
  bool daily = false,
  RigKind rig = RigKind.sparrow,
  TornToday today = const TornToday(),
  Uint8List? replayBytes,
  String? replayName,
}) async {
  final loader = host.loader;
  if (loader.scene == null || loader.world == null) return;
  final duke = contracts.where((c) => c.run == contract).firstOrNull;
  final lobbyJob = jobs.where((j) => j.id == job).firstOrNull;
  final task =
      lesson ??
      race ??
      (duke == null ? null : contractTask(duke)) ??
      (lobbyJob == null ? null : jobTask(lobbyJob)) ??
      board?.scenario.id;
  final free = task == null && !daily;
  // Lessons tell their own start
  final counted = lesson != null ? null : task ?? (daily ? squawkDailyTask : null);
  final usage = host.progress.usage;
  final ticket = switch (task) {
    final task? => await askTicket(context, host, task, spot: board?.spot),
    _ when free => await host.progress.freeTicket(),
    _ => null,
  };
  if (task != null && ticket == null) return;
  final scene = loader.scene, world = loader.world;
  if (!context.mounted || scene == null || world == null) return;
  final flown =
      lessonFor(lesson ?? duke?.run, host.progress.level)?.rig ??
      lobbyJob?.lesson.rig ??
      (race == null ? null : raceRig(host, race)) ??
      rig;
  final silhouette = RigSilhouette(board == null ? flown : RigKind.jet);
  final parked = host.parked;
  final strip = rig == RigKind.jet ? fastStripEnd(world, host.weather) : null;
  final from = switch (rig) {
    _ when board != null => Offset(board.spot.x, board.spot.z),
    RigKind.dragonfly => Offset(padH.mapX, padH.mapZ),
    RigKind.jet when strip != null => Offset(strip.x, strip.z),
    _ => parked.spot,
  };
  // A night trial is dark at noon
  final fixedNight = (duke?.alwaysNight ?? false) ? 1.0 : lessonFor(lesson, host.progress.level)?.night ?? 0;
  final night = max(host.night().dark, fixedNight);
  // The server's sky, else the map's
  final boarding = board == null || ticket == null
      ? null
      : boardingOf(ticket) ??
            BoardingRequest(
              x: board.spot.x,
              z: board.spot.z,
              metres: board.spot.metres,
              heading: board.spot.heading,
              phase: board.spot.phase,
              weather: host.weather,
              night: night,
              seed: ticket.seed,
              scenario: board.scenario,
            );
  final camera = ValueNotifier<CameraShot?>(null);
  SquawkRideTally? tally;
  // Popup route hides the chat bubble
  final route = host.ride = RawDialogRoute<void>(
    barrierDismissible: false,
    barrierColor: null,
    transitionDuration: Duration.zero,
    pageBuilder: (context, _, _) => ValueListenableBuilder<CameraShot?>(
      valueListenable: camera,
      builder: (_, shot, _) => shot == null
          ? _MapCover(background)
          : SquawkRide(
              stage: scene,
              world: world,
              weather: host.weather,
              mapCamera: shot,
              spot: from,
              heading: board?.spot.heading ?? (rig == RigKind.sparrow ? parked.heading : padSpot.heading),
              padEnd: padSpot,
              decal: loader.decal,
              tint: loader.tint,
              book: host.progress.book,
              onBook: host.progress.saveBook,
              onTaskStart: (task) => tally?.started(task),
              onTaskDone: (summary) => tally?.passed(summary),
              onTaskFailed: (_) => tally?.failed(),
              onRig: (kind) => tally?.boarded(kind),
              onCrash: () => tally?.crashed(),
              onPractice: () => tally?.practiced(),
              onLowFps: () => tally?.slow(),
              lowQuality: host.progress.flyLow,
              onQualityJudged: !host.progress.judgesQuality
                  ? null
                  : (low) {
                      host.progress.qualityJudged(low);
                      if (low) showMapToast('Lower quality for smoother flights. Change it in Settings');
                    },
              onTake: ticket == null || free ? null : (take) => host.progress.sessionTaken(ticket, take),
              onLocalPass: counted == null ? null : () => usage.count(squawkTaskFeature(SquawkTaskStep.pass, counted)),
              onFreeWindow: ticket == null || !free
                  ? null
                  : (window) => host.progress.desk.handInWindow(ticket, window),
              level: host.progress.level,
              lesson: lesson,
              race: race,
              contract: contract,
              job: job,
              board: boarding,
              daily: daily,
              today: today,
              rig: rig,
              ticket: ticket,
              waiting: () => host.progress.sessionWaiting,
              refused: ticket == null ? null : () => host.progress.sessionRefused(ticket.task),
              replayBytes: replayBytes,
              replayName: replayName,
              lessonSeed: ticket?.seed ?? 0,
              night: night,
              icon: (angle) => RigBadge(angle: angle, silhouette: silhouette),
              onLeaving: (end) {
                // Only the Sparrow parks on the map
                if (rig != RigKind.sparrow || board != null) return centreMap(parked.spot);
                host.land(end);
                return centreMap(end.parked ? end.spot : padSpot.spot);
              },
              onLeft: (_) => Navigator.of(context).pop(),
            ),
    ),
  );
  final ridden = Navigator.of(context, rootNavigator: true).push(route);
  // Dark when the ride is
  final squawkNight = boarding?.night ?? ticketSky(ticket)?.night ?? 0;
  final shot = await _readyShot(context, route, host, mapCamera, max(night, squawkNight));
  if (shot != null) {
    tally = SquawkRideTally(usage, host.progress.book, free: free);
    if (counted != null) usage.count(squawkTaskFeature(SquawkTaskStep.start, counted));
    camera.value = shot;
  }
  await ridden;
  camera.dispose();
  if (host.disposed) return;
  tally?.ended(host.progress.book);
  if (!context.mounted) return;
  host.endRide();
  await spinWheel(context, host);
}

// Null if the cover went away first
Future<CameraShot?> _readyShot(
  BuildContext context,
  Route<void> route,
  SquawkHostController host,
  CameraShot Function() mapCamera,
  double night,
) async {
  await Future<void>.delayed(_coverFade);
  if (!context.mounted || !route.isActive || host.disposed) return null;
  host.startRide(dark: night);
  final clock = Stopwatch()..start();
  while (clock.elapsed < _turnWait) {
    final size = MediaQuery.sizeOf(context);
    await WidgetsBinding.instance.endOfFrame;
    if (!context.mounted || !route.isActive || host.disposed) return null;
    if (size.width > size.height && clock.elapsedMilliseconds > 150) break;
  }
  // The map settles after turning
  var shot = mapCamera();
  for (var still = 0; still < 3 && clock.elapsed < _turnWait * 2;) {
    await WidgetsBinding.instance.endOfFrame;
    if (!context.mounted || !route.isActive || host.disposed) return null;
    final next = mapCamera();
    still = (next.position - shot.position).length < 0.1 ? still + 1 : 0;
    shot = next;
  }
  return shot;
}
