import 'package:flutter/foundation.dart';

import 'ride.dart';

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

Map<String, List<String>> examLevels() => const {};

enum NewsFact { hangarSeen, hangarKey, hangarOpened }

NewsFact hangarFact(HangarStep step) => NewsFact.hangarSeen;

enum BadgeState { none, pending, valid }

String airTimeText(int seconds) => '';

class Lesson {
  const Lesson({required this.id, required this.title, this.aircraft = AircraftKind.sparrow});

  final String id;
  final String title;
  final AircraftKind aircraft;
}

const lessons = <Lesson>[];

List<Lesson> racesOffered(PilotBook book, int level) => const [];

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

  bool done(String mission) => false;

  PilotBook withNews(NewsFact fact, int at) => this;

  PilotBook withBasicBadge() => this;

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

  Future<SessionTicket> ticket(String task, {required bool online}) async => SessionTicket(task: task, seed: 0);

  Future<void> queue(SessionTicket ticket, SessionTake take) async {}

  Future<bool> sync(BadgeState basic) async => false;
}
