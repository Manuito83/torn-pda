import 'package:torn_flight/torn_flight.dart';

// User property flight_stage, in order
enum FlightStage { off, shut, works, closed, flown, seen, key, open, ppl, rated, duke, manuito }

enum FlightTaskStep { start, pass, quit }

const flightHangarVisibleFeature = 'flight_hangar_visible';
const flightHangarTapFeature = 'flight_hangar_tap';
const flightKeyTakenFeature = 'flight_key_taken';
const flightHangarOpenedFeature = 'flight_hangar_opened';
const flightAircraftTapFeature = 'flight_aircraft_tap';
const flightLoadFailFeature = 'flight_load_fail';
const flightBoardFeature = 'flight_board';
const flightSchoolOpenFeature = 'flight_school_open';
const flightLogbookOpenFeature = 'flight_logbook_open';
const flightSentFailFeature = 'flight_sent_fail';
const flightPracticeFeature = 'flight_practice';
const flightLowFpsFeature = 'flight_low_fps';
const flightBoardsOpenFeature = 'flight_boards_open';
const flightPilotsOpenFeature = 'flight_pilots_open';
const flightFactionsOpenFeature = 'flight_factions_open';
const flightCompareOpenFeature = 'flight_compare_open';
const flightFilterFactionFeature = 'flight_filter_faction';
const flightFilterFriendsFeature = 'flight_filter_friends';
const flightGhostRaceFeature = 'flight_ghost_race';
const flightGhostFailFeature = 'flight_ghost_fail';
const flightReportFeature = 'flight_report';

enum FlightAircraftCount {
  free('free'),
  airMinutes('air_min'),
  landing('landing'),
  crash('crash'),
  short('short');

  const FlightAircraftCount(this.label);

  final String label;
}

const flightShortRide = Duration(minutes: 1);

String flightTaskFeature(FlightTaskStep step, String task) => 'flight_${step.name}_$task';

// The jet is the Kestrel 200
String flightAircraftFeature(FlightAircraftCount count, AircraftKind kind) =>
    'flight_${count.label}_${kind == AircraftKind.jet ? 'kestrel' : kind.name}';

Set<String> flightFeatures(Iterable<String> tasks) => {
  flightHangarVisibleFeature,
  flightHangarTapFeature,
  flightKeyTakenFeature,
  flightHangarOpenedFeature,
  flightAircraftTapFeature,
  flightLoadFailFeature,
  flightBoardFeature,
  flightSchoolOpenFeature,
  flightLogbookOpenFeature,
  flightSentFailFeature,
  flightPracticeFeature,
  flightLowFpsFeature,
  flightBoardsOpenFeature,
  flightPilotsOpenFeature,
  flightFactionsOpenFeature,
  flightCompareOpenFeature,
  flightFilterFactionFeature,
  flightFilterFriendsFeature,
  flightGhostRaceFeature,
  flightGhostFailFeature,
  flightReportFeature,
  for (final count in FlightAircraftCount.values)
    for (final kind in AircraftKind.values) flightAircraftFeature(count, kind),
  for (final task in tasks)
    for (final step in FlightTaskStep.values) flightTaskFeature(step, task),
};

int flightMinutes(int seconds) => (seconds / 60).round();

FlightStage flightStageOf({
  required bool off,
  required int level,
  required HangarState hangar,
  required PilotBook book,
}) {
  if (off) return FlightStage.off;
  if (!flightOpen(level)) return FlightStage.shut;
  bool held(String badge) => (book.badges[badge] ?? BadgeState.none) != BadgeState.none;
  if (held(manuitoBadge)) return FlightStage.manuito;
  if (held(dukeBadge)) return FlightStage.duke;
  if (held(nightBadge) || held(fogBadge) || held(rotorBadge)) return FlightStage.rated;
  if (held(basicBadge)) return FlightStage.ppl;
  final puzzle = switch (hangar) {
    HangarState.closed => null,
    HangarState.seen => FlightStage.seen,
    HangarState.key => FlightStage.key,
    HangarState.open => FlightStage.open,
  };
  if (puzzle != null && schoolOpen(level)) return puzzle;
  if (book.flights > 0) return FlightStage.flown;
  return schoolOpen(level) ? FlightStage.closed : FlightStage.works;
}

FlightStage flightStageFrom(String saved) => FlightStage.values.asNameMap()[saved] ?? FlightStage.shut;

FlightStage furthestStage(FlightStage saved, FlightStage now) => now.index > saved.index ? now : saved;

FlightStage? shownStage(FlightStage furthest, FlightStage now) => now.index <= FlightStage.shut.index ? null : furthest;
