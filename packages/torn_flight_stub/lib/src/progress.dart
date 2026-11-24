import 'package:flutter/foundation.dart';

import 'ride.dart';
import 'world.dart';

enum HangarState { closed, seen, key, open }

enum HangarStep { sawClosed, tookKey, opened }

HangarState advanceHangar(HangarState state, HangarStep step) => state;

HangarStep hangarTapStep(HangarState state) => HangarStep.sawClosed;

bool towerLineShown(HangarState state) => false;

HangarState hangarStateFrom(String? saved) => HangarState.closed;

const freeLevel = 1;
const schoolLevel = 2;
const dukeLevel = 3;
const manuitoLevel = 4;

bool flightOpen(int level) => false;

bool schoolOpen(int level) => false;

const basicBadge = 'basic';
const nightBadge = 'night';
const fogBadge = 'fog';
const dukeBadge = 'duke';
const rotorBadge = 'rotor';
const manuitoBadge = 'manuito';
const basicTasks = <String>{};

Map<String, List<String>> examLevels() => const {};

enum NewsFact { hangarSeen, hangarKey, hangarOpened }

NewsFact hangarFact(HangarStep step) => NewsFact.hangarSeen;

enum BadgeState { none, pending, valid }

String airTimeText(int seconds) => '';

class Lesson {
  const Lesson({required this.id, required this.title, this.aircraft = AircraftKind.sparrow, this.night = 0});

  final String id;
  final String title;
  final AircraftKind aircraft;
  final double night;
}

const lessons = <Lesson>[];

Lesson? lessonFor(String? id, int level) => null;

const ringRaces = <Lesson>[];

List<Lesson> racesOffered(PilotBook book, int level) => const [];

class Contract {
  const Contract({required this.run, this.alwaysNight = false});

  final String run;
  final bool alwaysNight;
}

const contracts = <Contract>[];

String contractTask(Contract c) => '';

class Job {
  const Job(this.lesson);

  final Lesson lesson;

  String get id => lesson.id;
}

const jobs = <Job>[];

String jobTask(Job j) => '';

int ticketTurn(String task, PilotBook book) => 0;

bool aircraftOpen(AircraftKind kind, PilotBook book) => false;

const boardMissionsNeeded = 0;

int scoredMissions(PilotBook book) => 0;

Set<BoardScenario> boardPassed(PilotBook book) => const {};

const tornEvents = <String>{};

class TornToday {
  const TornToday({this.faction = const {}, this.event});

  final Set<String> faction;
  final String? event;
}

class Locker {
  const Locker();
}

enum WheelSlice { none }

final class WheelSpin {
  const WheelSpin._();

  WheelSlice get slice => WheelSlice.none;
}

(PilotBook, WheelSpin)? spinFor(PilotBook book, {required String day, required int pilot, required int at}) => null;

String utcDay(DateTime time) => '';

class ExamSummary {
  const ExamSummary({required this.mission, required this.score});

  final String mission;
  final int score;
}

final class ExamMiss {
  const ExamMiss({required this.mission});

  final String mission;
}

class RaceRecord {
  const RaceRecord();

  int get physics => 0;
}

class PilotBook {
  const PilotBook();

  factory PilotBook.fromJson(String? text) => const PilotBook();

  int get flights => 0;
  int get landings => 0;
  int get bestScore => 0;
  int get airSeconds => 0;
  Map<String, ExamSummary> get takes => const {};
  Map<String, BadgeState> get badges => const {};
  Map<String, RaceRecord> get races => const {};
  BadgeState get basic => BadgeState.none;
  int get basicDone => 0;
  String get basicText => '';
  Locker get locker => const Locker();

  bool done(String mission) => false;

  PilotBook withNews(NewsFact fact, int at) => this;

  PilotBook withLocker(Locker locker) => this;

  PilotBook withBadge(String id) => this;

  String toJson() => '{}';
}

typedef SessionCall = Future<Map<String, Object?>> Function(String name, Map<String, Object?> data);

class SessionCallFailed implements Exception {
  const SessionCallFailed(this.code, [this.reason]);

  final String code;
  final String? reason;
}

final class SessionTicket {
  const SessionTicket({required this.task, required this.seed, this.token, this.missed = false});

  final String task;
  final int seed;
  final String? token;
  final bool missed;
}

final class SessionTake {
  const SessionTake._();
}

const freeTask = '';

final class FreeWindow {
  const FreeWindow._();
}

BoardingRequest? boardingOf(SessionTicket ticket) => null;

({Weather weather, double night})? ticketSky(SessionTicket? ticket) => null;

class SessionDesk extends ChangeNotifier {
  SessionDesk({
    required SessionCall call,
    required Future<bool> Function() hasBasicBadge,
    required Future<String?> Function() readOutbox,
    required Future<void> Function(String json) writeOutbox,
  });

  bool asking = false;
  bool failed = false;
  List<String> missing = const [];
  bool get syncing => false;

  Future<void> load() async {}

  Future<SessionTicket> ticket(String task, {required bool online, int turn = 0, BoardSpot? board}) async =>
      SessionTicket(task: task, seed: 0);

  Future<void> queue(SessionTicket ticket, SessionTake take) async {}

  Future<void> handInWindow(SessionTicket ticket, FreeWindow window) async {}

  Future<Set<String>> sync(PilotBook book) async => const {};
}
