import 'dart:io';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('tornpda.channel');

/// Read back by the next launch's AppExit
void reportCrashScreen(String name) {
  try {
    if (Platform.isWindows) return;
    FirebaseCrashlytics.instance.setCustomKey("screen", name).catchError((_) {});
    if (Platform.isAndroid) _channel.invokeMethod("setProcessStateSummary", {"screen": name}).catchError((_) {});
  } catch (_) {}
}
