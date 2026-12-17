import 'package:flutter/foundation.dart';

import 'ride.dart';
import 'world.dart';

enum LobbyState { closed, seen, key, open }

enum LobbyStep { sawClosed, tookKey, opened }

LobbyState advanceLobby(LobbyState state, LobbyStep step) => state;

LobbyStep lobbyTapStep(LobbyState state) => LobbyStep.sawClosed;

bool noteShown(LobbyState state) => false;

LobbyState lobbyStateFrom(String? saved) => LobbyState.closed;

const freeLevel = 1;
const coursesLevel = 2;
const dukeLevel = 3;
const manuitoLevel = 4;

bool squawkOpen(int level) => false;

bool coursesOpen(int level) => false;

const basicBadge = 'basic';
const nightBadge = 'night';
const fogBadge = 'fog';
const dukeBadge = 'duke';
const spinBadge = 'rotor';
const manuitoBadge = 'manuito';
const basicTasks = <String>{};

Map<String, List<String>> trialLevels() => const {};

enum NewsFact { lobbySeen, lobbyKey, lobbyOpened }

NewsFact lobbyFact(LobbyStep step) => NewsFact.lobbySeen;

enum BadgeState { none, pending, valid }

String timeText(int seconds) => '';

class Lesson {
  const Lesson({required this.id, required this.title, this.rig = RigKind.sparrow, this.night = 0});

  final String id;
  final String title;
  final RigKind rig;
  final double night;
}

const lessons = <Lesson>[];

Lesson? lessonFor(String? id, int level) => null;

const ringRaces = <Lesson>[];

List<Lesson> racesOffered(CrewBook book, int level) => const [];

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

int ticketTurn(String task, CrewBook book) => 0;

bool rigOpen(RigKind kind, CrewBook book) => false;

const boardMissionsNeeded = 0;

int scoredMissions(CrewBook book) => 0;

bool boardOpen(CrewBook book) => false;

Set<BoardScenario> boardPassed(CrewBook book) => const {};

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

(CrewBook, WheelSpin)? spinFor(CrewBook book, {required String day, required int player, required int at}) => null;

String utcDay(DateTime time) => '';

class TrialSummary {
  const TrialSummary({required this.mission, required this.score});

  final String mission;
  final int score;
}

final class TrialMiss {
  const TrialMiss({required this.mission});

  final String mission;
}

class RaceRecord {
  const RaceRecord();

  int get physics => 0;
}

class CrewBook {
  const CrewBook();

  factory CrewBook.fromJson(String? text) => const CrewBook();

  int get runs => 0;
  int get finishes => 0;
  int get bestScore => 0;
  int get airSeconds => 0;
  Map<String, TrialSummary> get takes => const {};
  Map<String, BadgeState> get badges => const {};
  Map<String, RaceRecord> get races => const {};
  BadgeState get basic => BadgeState.none;
  int get basicDone => 0;
  String get basicText => '';
  Locker get locker => const Locker();
  bool get open => false;

  CrewBook withOpen(bool on) => this;

  bool done(String mission) => false;

  CrewBook withNews(NewsFact fact, int at) => this;

  CrewBook withLocker(Locker locker) => this;

  CrewBook withBadge(String id) => this;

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
  bool get waiting => false;

  String? refusedNote([String? task]) => null;

  Future<void> load() async {}

  Future<SessionTicket> ticket(String task, {required bool online, int turn = 0, BoardSpot? board}) async =>
      SessionTicket(task: task, seed: 0);

  Future<void> queue(SessionTicket ticket, SessionTake take) async {}

  Future<void> handInWindow(SessionTicket ticket, FreeWindow window) async {}

  Future<Set<String>> sync(CrewBook book) async => const {};
}
