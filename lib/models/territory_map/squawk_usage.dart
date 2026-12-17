import 'package:squawk/squawk.dart';

// User property squawk_stage, in order
enum SquawkStage { off, shut, works, closed, played, seen, key, open, basic, rated, duke, manuito }

enum SquawkTaskStep { start, pass, quit }

enum CourseRun { lesson, race, contract, job, daily }

const squawkLobbyVisibleFeature = 'squawk_lobby_visible';
const squawkLobbyTapFeature = 'squawk_lobby_tap';
const squawkKeyTakenFeature = 'squawk_key_taken';
const squawkLobbyOpenedFeature = 'squawk_lobby_opened';
const squawkRigTapFeature = 'squawk_rig_tap';
const squawkLoadFailFeature = 'squawk_load_fail';
const squawkBoardFeature = 'squawk_board';
const squawkCourseOpenFeature = 'squawk_course_open';
const squawkCrewBookOpenFeature = 'squawk_crew_book_open';
const squawkSentFailFeature = 'squawk_sent_fail';
const squawkPracticeFeature = 'squawk_practice';
const squawkLowFpsFeature = 'squawk_low_fps';
const squawkBoardsOpenFeature = 'squawk_boards_open';
const squawkRacersOpenFeature = 'squawk_racers_open';
const squawkFactionsOpenFeature = 'squawk_factions_open';
const squawkCompareOpenFeature = 'squawk_compare_open';
const squawkFilterFactionFeature = 'squawk_filter_faction';
const squawkFilterFriendsFeature = 'squawk_filter_friends';
const squawkReplayRaceFeature = 'squawk_replay_race';
const squawkReplayFailFeature = 'squawk_replay_fail';
const squawkReportFeature = 'squawk_report';
const squawkLockerOpenFeature = 'squawk_locker_open';
const squawkLinerTapFeature = 'squawk_liner_tap';
const squawkDailyTask = 'daily';

enum SquawkRigCount {
  tap('tap'),
  free('free'),
  minutes('min'),
  finish('finish'),
  crash('crash'),
  short('short');

  const SquawkRigCount(this.label);

  final String label;
}

const squawkShortRide = Duration(minutes: 1);

String squawkTaskFeature(SquawkTaskStep step, String task) => 'squawk_${step.name}_${task.replaceAll('/', '_')}';

String squawkRigFeature(SquawkRigCount count, RigKind kind) =>
    'squawk_${count.label}_${switch (kind) {
      RigKind.sparrow => 'light',
      RigKind.dragonfly => 'spin',
      RigKind.jet => 'fast',
    }}';

String squawkCourseFeature(CourseRun kind) => 'squawk_course_${kind.name}';

String squawkWheelFeature(WheelSlice slice) => 'squawk_wheel_${slice.name}';

// Local tasks never count a quit
Set<String> squawkFeatures(Iterable<String> tasks, {Iterable<String> local = const []}) => {
  squawkLobbyVisibleFeature,
  squawkLobbyTapFeature,
  squawkKeyTakenFeature,
  squawkLobbyOpenedFeature,
  squawkRigTapFeature,
  squawkLoadFailFeature,
  squawkBoardFeature,
  squawkCourseOpenFeature,
  squawkCrewBookOpenFeature,
  squawkSentFailFeature,
  squawkPracticeFeature,
  squawkLowFpsFeature,
  squawkBoardsOpenFeature,
  squawkRacersOpenFeature,
  squawkFactionsOpenFeature,
  squawkCompareOpenFeature,
  squawkFilterFactionFeature,
  squawkFilterFriendsFeature,
  squawkReplayRaceFeature,
  squawkReplayFailFeature,
  squawkReportFeature,
  squawkLockerOpenFeature,
  squawkLinerTapFeature,
  for (final kind in CourseRun.values) squawkCourseFeature(kind),
  for (final slice in WheelSlice.values) squawkWheelFeature(slice),
  for (final count in SquawkRigCount.values)
    for (final kind in RigKind.values) squawkRigFeature(count, kind),
  for (final task in tasks)
    for (final step in SquawkTaskStep.values) squawkTaskFeature(step, task),
  for (final task in local)
    for (final step in [SquawkTaskStep.start, SquawkTaskStep.pass]) squawkTaskFeature(step, task),
};

int squawkMinutes(int seconds) => (seconds / 60).round();

SquawkStage squawkStageOf({required bool off, required int level, required LobbyState lobby, required CrewBook book}) {
  if (off) return SquawkStage.off;
  if (!squawkOpen(level)) return SquawkStage.shut;
  bool held(String badge) => (book.badges[badge] ?? BadgeState.none) != BadgeState.none;
  if (held(manuitoBadge)) return SquawkStage.manuito;
  if (held(dukeBadge)) return SquawkStage.duke;
  if (held(nightBadge) || held(fogBadge) || held(spinBadge)) return SquawkStage.rated;
  if (held(basicBadge)) return SquawkStage.basic;
  final puzzle = switch (lobby) {
    LobbyState.closed => null,
    LobbyState.seen => SquawkStage.seen,
    LobbyState.key => SquawkStage.key,
    LobbyState.open => SquawkStage.open,
  };
  if (puzzle != null && coursesOpen(level)) return puzzle;
  if (book.runs > 0) return SquawkStage.played;
  return coursesOpen(level) ? SquawkStage.closed : SquawkStage.works;
}

SquawkStage squawkStageFrom(String saved) => SquawkStage.values.asNameMap()[saved] ?? SquawkStage.shut;

SquawkStage furthestStage(SquawkStage saved, SquawkStage now) => now.index > saved.index ? now : saved;

SquawkStage? shownStage(SquawkStage furthest, SquawkStage now) => now.index <= SquawkStage.shut.index ? null : furthest;
