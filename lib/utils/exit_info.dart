import 'dart:developer';
import 'dart:io';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/services.dart';
import 'package:torn_pda/main.dart';
import 'package:torn_pda/models/process_exit.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/webview/webview_utils.dart';

class ExitInfo {
  static const MethodChannel _platform = MethodChannel('tornpda.channel');

  static Future<void> reportPreviousExits() async {
    if (!Platform.isAndroid) return;
    try {
      final raw = await _platform.invokeListMethod<Map>('getProcessExitReasons');
      if (raw == null || raw.isEmpty) return;

      final int lastRendererGoneMs = await Prefs().getLastRendererGoneMs();
      int secsSinceRg(ProcessExit exit) => secsSinceRendererGone(lastRendererGoneMs, exit.timestamp);

      final exits = raw.map(ProcessExit.fromMap).where((exit) => shouldReportExit(exit, secsSinceRg(exit))).toList();
      if (exits.isEmpty) return;

      for (final exit in exits) {
        final signaled = exit.reason == kExitSignaled;
        analytics?.logEvent(
          name: signaled ? "app_killed_signaled" : "app_exit",
          parameters: {
            if (!signaled) "reason": kTrackedExitReasons[exit.reason]!,
            if (!signaled) "screen": exitScreenParam(exit.screen),
            "importance": exitImportanceParam(exit.importance),
            "status": exitStatusParam(exit.status),
            "secs_since_rg": secsSinceRg(exit),
          },
        );
      }

      final webView = await currentWebViewPackage();
      for (final exit in latestPerReason(exits)) {
        final message = processExitSummary(exit, secsSinceRg: secsSinceRg(exit), webView: webView);
        log(message);
        FirebaseCrashlytics.instance.recordError(
          message,
          null,
          reason: "Android process exit in a previous session",
          fatal: false,
        );
      }
    } catch (e) {
      log("Error reporting previous exits: $e");
    }
  }
}
