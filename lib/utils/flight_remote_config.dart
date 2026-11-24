import 'dart:io';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/territory_map/flight_access.dart';

const _debugLevel = int.fromEnvironment('FLIGHT_DEBUG_LEVEL');

bool flightRemoteOff() {
  if (kDebugMode && _debugLevel > 0) return false;
  try {
    final windows = Platform.isWindows;
    final value = windows ? null : FirebaseRemoteConfig.instance.getValue(flightOffKey);
    final unset = value == null || value.source == ValueSource.valueStatic;
    return flightOffFrom(windows: windows, remote: unset ? null : value.asBool());
  } catch (_) {
    return true;
  }
}

int flightRemoteLevel() {
  if (kDebugMode && _debugLevel > 0) return flightLevelOf(_debugLevel);
  try {
    return flightLevelOf(FirebaseRemoteConfig.instance.getInt(flightLevelKey));
  } catch (_) {
    return 0;
  }
}

bool flightRemoteBoardsOpen() {
  if (kDebugMode && _debugLevel > 0) return true;
  try {
    return FirebaseRemoteConfig.instance.getBool(flightBoardsKey);
  } catch (_) {
    return false;
  }
}
