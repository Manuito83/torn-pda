import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/process_exit.dart';

ProcessExit exit(int reason, {int importance = 100, int timestamp = 1000}) =>
    ProcessExit(reason: reason, status: 0, importance: importance, timestamp: timestamp);

void main() {
  group("secsSinceRendererGone", () {
    test("is -1 without a renderer death before the exit", () {
      expect(secsSinceRendererGone(0, 5000), -1);
      expect(secsSinceRendererGone(9000, 5000), -1);
    });

    test("counts whole seconds", () {
      expect(secsSinceRendererGone(1000, 4900), 3);
    });
  });

  group("shouldReportExit", () {
    test("native crashes count in the background too", () {
      expect(shouldReportExit(exit(kExitCrashNative, importance: 400), -1), isTrue);
    });

    test("low memory only counts with the app on screen", () {
      expect(shouldReportExit(exit(kExitLowMemory, importance: 200), -1), isTrue);
      expect(shouldReportExit(exit(kExitLowMemory, importance: 400), -1), isFalse);
    });

    test("signal and resource kills in the background need a renderer death just before", () {
      for (final reason in [kExitSignaled, kExitExcessiveResources]) {
        expect(shouldReportExit(exit(reason, importance: 400), -1), isFalse);
        expect(shouldReportExit(exit(reason, importance: 400), 61), isFalse);
        expect(shouldReportExit(exit(reason, importance: 400), 60), isTrue);
        expect(shouldReportExit(exit(reason, importance: 200), -1), isTrue);
      }
    });

    test("reasons the app does not track are ignored", () {
      // USER_REQUESTED, EXIT_SELF, CRASH and ANR
      for (final reason in [10, 1, 4, 6]) {
        expect(shouldReportExit(exit(reason), 0), isFalse);
      }
    });
  });

  group("latestPerReason", () {
    test("keeps the newest of each reason, newest first", () {
      final result = latestPerReason([
        exit(kExitLowMemory, timestamp: 100),
        exit(kExitCrashNative, timestamp: 300),
        exit(kExitLowMemory, timestamp: 200),
        exit(kExitCrashNative, timestamp: 50),
      ]);
      expect(result.map((e) => e.reason), [kExitCrashNative, kExitLowMemory]);
      expect(result.map((e) => e.timestamp), [300, 200]);
    });

    test("an empty list gives an empty list", () {
      expect(latestPerReason(const []), isEmpty);
    });
  });

  group("ProcessExit.fromMap", () {
    test("reads memory as kilobytes and survives missing fields", () {
      final full = ProcessExit.fromMap({
        "reason": 5,
        "status": 11,
        "importance": 100,
        "timestamp": 1000,
        "description": "crash",
        "pss": 2048,
        "rss": 4096,
      });
      expect(full.pssKb, 2048);
      expect(full.rssKb, 4096);

      final bare = ProcessExit.fromMap({"reason": 3});
      expect(bare.pssKb, 0);
      expect(bare.description, "");
    });
  });

  group("screen of the dead process", () {
    test("goes from the native map into the AppExit text", () {
      final exit = ProcessExit.fromMap({"reason": 5, "timestamp": 1000, "screen": "territory_map_3d"});
      final text = processExitSummary(exit, secsSinceRg: -1, webView: "137");
      expect(text, contains("screen=territory_map_3d "));
    });

    test("is unknown when Android gave no summary", () {
      final text = processExitSummary(ProcessExit.fromMap({"reason": 3}), secsSinceRg: -1, webView: "137");
      expect(text, contains("screen=unknown "));
    });

    test("is cut to the analytics value limit", () {
      expect(exitScreenParam("a" * 128), hasLength(100));
    });
  });

  test("the analytics params keep their old allowed values", () {
    expect(exitImportanceParam(400), "400");
    expect(exitImportanceParam(150), "other");
    expect(exitStatusParam(11), "11");
    expect(exitStatusParam(7), "other");
  });
}
