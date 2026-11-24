import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:vector_math/vector_math.dart';

import 'progress.dart';
import 'world.dart';

enum AircraftKind { sparrow, dragonfly, jet }

const int maxRecordingBytes = 256 * 1024;

const int physicsVersion = 0;

class CameraShot {
  CameraShot({required this.position, required this.target, required this.up, required this.fovY});

  final Vector3 position, target, up;
  final double fovY;
}

CameraShot mapShot(Offset centre, double visibleHeight, {double fovY = 20 * degree}) => CameraShot(
  position: Vector3(centre.dx, visibleHeight, centre.dy),
  target: Vector3(centre.dx, 0, centre.dy),
  up: Vector3(0, 0, -1),
  fovY: fovY,
);

class RideEnd {
  const RideEnd({required this.spot, required this.heading, required this.parked});

  final Offset spot;
  final double heading;
  final bool parked;
}

const hangarSpot = RideEnd(spot: Offset.zero, heading: 0, parked: false);

class FlightScene {
  Future<void> load(World world, {RideEnd? hangar}) async => throw UnsupportedError('No flight game in this build');

  void setMapOverlay(MapOverlay? overlay) {}

  void setFactionView(FactionView view) {}

  void setConflicts(List<ConflictSite> sites) {}

  void setTime(double night) {}

  void dispose() {}
}

class FlightRide extends StatelessWidget {
  const FlightRide({
    super.key,
    required this.flight,
    required this.world,
    required this.weather,
    required this.mapCamera,
    required this.spot,
    required this.heading,
    required this.hangar,
    required this.icon,
    required this.onLeaving,
    required this.onLeft,
    required this.level,
    this.decal,
    this.tint,
    this.book = const PilotBook(),
    this.onBook,
    this.onTaskStart,
    this.onTaskDone,
    this.onTaskFailed,
    this.onTake,
    this.onAircraft,
    this.onCrash,
    this.onPractice,
    this.onLowFps,
    this.lesson,
    this.race,
    this.ghostBytes,
    this.ghostName,
    this.lessonSeed = 0,
  });

  final FlightScene flight;
  final World world;
  final Weather weather;
  final CameraShot mapCamera;
  final Offset spot;
  final double heading;
  final RideEnd hangar;
  final Widget Function(double angle) icon;
  final CameraShot Function(RideEnd end) onLeaving;
  final ValueChanged<RideEnd> onLeft;
  final int level;
  final MapOverlay? decal;
  final MapOverlay? tint;
  final PilotBook book;
  final ValueChanged<PilotBook>? onBook;
  final ValueChanged<String>? onTaskStart;
  final ValueChanged<ExamSummary>? onTaskDone;
  final ValueChanged<ExamMiss>? onTaskFailed;
  final ValueChanged<SessionTake>? onTake;
  final ValueChanged<AircraftKind>? onAircraft;
  final VoidCallback? onCrash;
  final VoidCallback? onPractice;
  final VoidCallback? onLowFps;
  final String? lesson;
  final String? race;
  final Uint8List? ghostBytes;
  final String? ghostName;
  final int lessonSeed;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class NewsClippings extends StatelessWidget {
  const NewsClippings({super.key, required this.book});

  final PilotBook book;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class SchoolList extends StatelessWidget {
  const SchoolList({
    super.key,
    required this.book,
    required this.level,
    required this.onPick,
    required this.onClose,
    this.note,
    this.again = const [],
  });

  final PilotBook book;
  final int level;
  final ValueChanged<String> onPick;
  final VoidCallback onClose;
  final String? note;
  final List<String> again;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
