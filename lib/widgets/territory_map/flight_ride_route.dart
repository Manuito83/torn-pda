import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_usage.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/providers/flight_ride_tally.dart';
import 'package:torn_pda/widgets/territory_map/aircraft_badge.dart';
import 'package:torn_pda/widgets/territory_map/flight_board_parts.dart';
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

Future<void> rideFromMap(
  BuildContext context,
  FlightHostController host, {
  required Color background,
  required CameraShot Function() mapCamera,
  required CameraShot Function(Offset spot) centreMap,
  String? lesson,
  String? race,
  String? contract,
  String? job,
  ({BoardSpot spot, BoardScenario scenario})? board,
  bool daily = false,
  AircraftKind aircraft = AircraftKind.sparrow,
  TornToday today = const TornToday(),
  Uint8List? ghostBytes,
  String? ghostName,
}) async {
  final loader = host.loader;
  if (loader.scene == null || loader.world == null) return;
  final duke = contracts.where((c) => c.run == contract).firstOrNull;
  final hangarJob = jobs.where((j) => j.id == job).firstOrNull;
  final task =
      lesson ??
      race ??
      (duke == null ? null : contractTask(duke)) ??
      (hangarJob == null ? null : jobTask(hangarJob)) ??
      board?.scenario.id;
  final free = task == null && !daily;
  // Lessons tell their own start
  final counted = lesson != null ? null : task ?? (daily ? flightDailyTask : null);
  final usage = host.progress.usage;
  final ticket = switch (task) {
    final task? => await host.progress.sessionTicket(task, board: board?.spot),
    _ when free => await host.progress.freeTicket(),
    _ => null,
  };
  final scene = loader.scene, world = loader.world;
  if (!context.mounted || scene == null || world == null) return;
  final flown =
      lessonFor(lesson ?? duke?.run, host.progress.level)?.aircraft ??
      hangarJob?.lesson.aircraft ??
      (race == null ? null : raceAircraft(host, race)) ??
      aircraft;
  final silhouette = AircraftSilhouette(board == null ? flown : AircraftKind.jet);
  final parked = host.parked;
  final runway = aircraft == AircraftKind.jet ? jetRunwayEnd(world, host.weather) : null;
  final from = switch (aircraft) {
    _ when board != null => Offset(board.spot.x, board.spot.z),
    AircraftKind.dragonfly => Offset(hangarH.mapX, hangarH.mapZ),
    AircraftKind.jet when runway != null => Offset(runway.x, runway.z),
    _ => parked.spot,
  };
  // A night exam is dark at noon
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
  FlightRideTally? tally;
  // Popup route hides the chat bubble
  final route = host.ride = RawDialogRoute<void>(
    barrierDismissible: false,
    barrierColor: null,
    transitionDuration: Duration.zero,
    pageBuilder: (context, _, _) => ValueListenableBuilder<CameraShot?>(
      valueListenable: camera,
      builder: (_, shot, _) => shot == null
          ? _MapCover(background)
          : FlightRide(
              flight: scene,
              world: world,
              weather: host.weather,
              mapCamera: shot,
              spot: from,
              heading: board?.spot.heading ?? (aircraft == AircraftKind.sparrow ? parked.heading : hangarSpot.heading),
              hangar: hangarSpot,
              decal: loader.decal,
              tint: loader.tint,
              book: host.progress.book,
              onBook: host.progress.saveBook,
              onTaskStart: (task) => tally?.started(task),
              onTaskDone: (summary) => tally?.passed(summary),
              onTaskFailed: (_) => tally?.failed(),
              onAircraft: (kind) => tally?.boarded(kind),
              onCrash: () => tally?.crashed(),
              onPractice: () => tally?.practiced(),
              onLowFps: () => tally?.slow(),
              onTake: ticket == null || free ? null : (take) => host.progress.sessionTaken(ticket, take),
              onLocalPass: counted == null ? null : () => usage.count(flightTaskFeature(FlightTaskStep.pass, counted)),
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
              aircraft: aircraft,
              ticket: ticket,
              ghostBytes: ghostBytes,
              ghostName: ghostName,
              lessonSeed: ticket?.seed ?? 0,
              night: night,
              icon: (angle) => AircraftBadge(angle: angle, silhouette: silhouette),
              onLeaving: (end) {
                // Only the Sparrow parks on the map
                if (aircraft != AircraftKind.sparrow || board != null) return centreMap(parked.spot);
                host.land(end);
                return centreMap(end.parked ? end.spot : hangarSpot.spot);
              },
              onLeft: (_) => Navigator.of(context).pop(),
            ),
    ),
  );
  final ridden = Navigator.of(context, rootNavigator: true).push(route);
  // Dark when the flight is
  final flightNight = boarding?.night ?? ticketSky(ticket)?.night ?? 0;
  final shot = await _readyShot(context, route, host, mapCamera, max(night, flightNight));
  if (shot != null) {
    tally = FlightRideTally(usage, host.progress.book, free: free);
    if (counted != null) usage.count(flightTaskFeature(FlightTaskStep.start, counted));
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
  FlightHostController host,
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
