import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:vector_math/vector_math.dart';

import 'progress.dart';
import 'world.dart';

enum RigKind { sparrow, dragonfly, jet }

const fastName = '';

enum BoardPhase { approaching, climbing, cruising }

enum BoardScenario {
  detour;

  String get id => '';
  String get title => '';
}

List<BoardScenario> boardChoices(BoardPhase phase) => const [];

typedef BoardSpot = ({double x, double z, double metres, double heading, BoardPhase phase});

class BoardingRequest {
  const BoardingRequest({
    required this.x,
    required this.z,
    required this.metres,
    required this.heading,
    required this.phase,
    this.weather = const Weather(),
    this.night = 0,
    this.seed = 0,
    this.scenario,
  });

  final double x, z, metres, heading, night;
  final BoardPhase phase;
  final Weather weather;
  final int seed;
  final BoardScenario? scenario;
}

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

const padSpot = RideEnd(spot: Offset.zero, heading: 0, parked: false);

class SquawkScene {
  Future<void> load(World world) async => throw UnsupportedError('Not available in this build');

  void setMapOverlay(MapOverlay? overlay) {}

  void setFactionView(FactionView view) {}

  void setConflicts(List<ConflictSite> sites) {}

  void setTime(double night) {}

  void dispose() {}
}

class SquawkRide extends StatelessWidget {
  const SquawkRide({
    super.key,
    required this.stage,
    required this.world,
    required this.weather,
    required this.mapCamera,
    required this.spot,
    required this.heading,
    required this.padEnd,
    required this.icon,
    required this.onLeaving,
    required this.onLeft,
    required this.level,
    this.decal,
    this.tint,
    this.book = const CrewBook(),
    this.onBook,
    this.onTaskStart,
    this.onTaskDone,
    this.onTaskFailed,
    this.onTake,
    this.onLocalPass,
    this.onFreeWindow,
    this.onRig,
    this.onCrash,
    this.onPractice,
    this.onLowFps,
    this.lowQuality = false,
    this.onQualityJudged,
    this.lesson,
    this.race,
    this.contract,
    this.job,
    this.board,
    this.daily = false,
    this.today = const TornToday(),
    this.rig = RigKind.sparrow,
    this.ticket,
    this.waiting,
    this.refused,
    this.replayBytes,
    this.replayName,
    this.lessonSeed = 0,
    this.night = 0,
  });

  final SquawkScene stage;
  final World world;
  final Weather weather;
  final CameraShot mapCamera;
  final Offset spot;
  final double heading;
  final RideEnd padEnd;
  final Widget Function(double angle) icon;
  final CameraShot Function(RideEnd end) onLeaving;
  final ValueChanged<RideEnd> onLeft;
  final int level;
  final MapOverlay? decal;
  final MapOverlay? tint;
  final CrewBook book;
  final ValueChanged<CrewBook>? onBook;
  final ValueChanged<String>? onTaskStart;
  final ValueChanged<TrialSummary>? onTaskDone;
  final ValueChanged<TrialMiss>? onTaskFailed;
  final ValueChanged<SessionTake>? onTake;
  final VoidCallback? onLocalPass;
  final ValueChanged<FreeWindow>? onFreeWindow;
  final ValueChanged<RigKind>? onRig;
  final VoidCallback? onCrash;
  final VoidCallback? onPractice;
  final VoidCallback? onLowFps;
  final bool lowQuality;
  final ValueChanged<bool>? onQualityJudged;
  final String? lesson;
  final String? race;
  final String? contract;
  final String? job;
  final BoardingRequest? board;
  final bool daily;
  final TornToday today;
  final RigKind rig;
  final SessionTicket? ticket;
  final ValueGetter<bool>? waiting;
  final ValueGetter<String?>? refused;
  final Uint8List? replayBytes;
  final String? replayName;
  final int lessonSeed;
  final double night;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class NewsClippings extends StatelessWidget {
  const NewsClippings({super.key, required this.book});

  final CrewBook book;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class CourseList extends StatelessWidget {
  const CourseList({
    super.key,
    required this.book,
    required this.level,
    required this.onPick,
    required this.onClose,
    this.onRace,
    this.onContract,
    this.onJob,
    this.onDaily,
    this.note,
    this.again = const [],
  });

  final CrewBook book;
  final int level;
  final ValueChanged<String> onPick;
  final ValueChanged<String>? onRace;
  final ValueChanged<String>? onContract;
  final ValueChanged<String>? onJob;
  final VoidCallback? onDaily;
  final VoidCallback onClose;
  final String? note;
  final List<String> again;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class LockerList extends StatelessWidget {
  const LockerList({
    super.key,
    required this.book,
    required this.onLocker,
    required this.onSpin,
    required this.onPrize,
    required this.onClose,
    this.stage,
    this.world,
  });

  final CrewBook book;
  final ValueChanged<Locker> onLocker;
  final VoidCallback onSpin;
  final VoidCallback onPrize;
  final VoidCallback onClose;
  final SquawkScene? stage;
  final World? world;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class WheelView extends StatelessWidget {
  const WheelView({super.key, required this.spin, this.onClose});

  final WheelSpin spin;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class CosmeticChooser extends StatelessWidget {
  const CosmeticChooser({super.key, required this.book, required this.onChoose, this.onClose, this.stage, this.world});

  final CrewBook book;
  final ValueChanged<Locker> onChoose;
  final VoidCallback? onClose;
  final SquawkScene? stage;
  final World? world;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
