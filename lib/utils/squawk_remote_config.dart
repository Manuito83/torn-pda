import 'dart:io';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/territory_map/squawk_access.dart';

const _debugLevel = int.fromEnvironment('SQUAWK_DEBUG_LEVEL');

bool squawkRemoteOff() {
  if (kDebugMode && _debugLevel > 0) return false;
  try {
    final windows = Platform.isWindows;
    final value = windows ? null : FirebaseRemoteConfig.instance.getValue(squawkOffKey);
    final unset = value == null || value.source == ValueSource.valueStatic;
    return squawkOffFrom(windows: windows, remote: unset ? null : value.asBool());
  } catch (_) {
    return true;
  }
}

int squawkRemoteLevel() {
  if (kDebugMode && _debugLevel > 0) return squawkLevelOf(_debugLevel);
  try {
    return squawkLevelOf(FirebaseRemoteConfig.instance.getInt(squawkLevelKey));
  } catch (_) {
    return 0;
  }
}

bool squawkRemoteBoardsOpen() {
  if (kDebugMode && _debugLevel > 0) return true;
  try {
    return FirebaseRemoteConfig.instance.getBool(squawkBoardsKey);
  } catch (_) {
    return false;
  }
}
