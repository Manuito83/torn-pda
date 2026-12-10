import 'dart:math';

import 'package:squawk/squawk.dart' show manuitoLevel;

// Remote Config
const squawkOffKey = 'squawk_off';
const squawkLevelKey = 'badge_level';
const squawkBoardsKey = 'squawk_boards';

const squawkGateCollection = 'badge_access';
const squawkGateTimeout = Duration(seconds: 5);

bool squawkOffFrom({required bool windows, required bool? remote}) => windows || (remote ?? true);

int squawkLevelOf(Object? raw) => raw is num ? raw.toInt().clamp(0, manuitoLevel) : 0;

typedef SquawkGate = ({int level, bool all});

SquawkGate squawkGateOf(Map<String, Object?>? doc) {
  final level = squawkLevelOf(doc?['level']);
  return (level: level, all: level > 0 && doc?['all'] == true);
}

bool boardsOpenFor({required bool open, required int? listed}) => open || (listed ?? 0) > 0;

int openSquawkLevel(int remote, int? listed) => max(squawkLevelOf(remote), squawkLevelOf(listed));
