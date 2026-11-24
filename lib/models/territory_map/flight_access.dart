import 'dart:math';

import 'package:torn_flight/torn_flight.dart' show manuitoLevel;

// Remote Config
const flightOffKey = 'flight_game_off';
const flightLevelKey = 'badge_level';
const flightBoardsKey = 'flight_boards_open';

const flightGateCollection = 'badge_access';
const flightGateTimeout = Duration(seconds: 5);

bool flightOffFrom({required bool windows, required bool? remote}) => windows || (remote ?? true);

int flightLevelOf(Object? raw) => raw is num ? raw.toInt().clamp(0, manuitoLevel) : 0;

bool boardsOpenFor({required bool open, required int? listed}) => open || (listed ?? 0) > 0;

int openFlightLevel(int remote, int? listed) => max(flightLevelOf(remote), flightLevelOf(listed));
