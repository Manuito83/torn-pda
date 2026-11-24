// ApplicationExitInfo reasons
const int kExitSignaled = 2;
const int kExitLowMemory = 3;
const int kExitCrashNative = 5;
const int kExitExcessiveResources = 9;

const Map<int, String> kTrackedExitReasons = {
  kExitSignaled: "SIGNALED",
  kExitLowMemory: "LOW_MEMORY",
  kExitCrashNative: "CRASH_NATIVE",
  kExitExcessiveResources: "EXCESSIVE_RESOURCE_USAGE",
};

const Map<int, String> _importanceNames = {
  100: "foreground",
  125: "foreground_service",
  200: "visible",
  230: "perceptible",
  300: "service",
  400: "cached",
};

class ProcessExit {
  const ProcessExit({
    required this.reason,
    required this.status,
    required this.importance,
    required this.timestamp,
    this.description = "",
    this.pssKb = 0,
    this.rssKb = 0,
    this.screen = "",
  });

  factory ProcessExit.fromMap(Map map) => ProcessExit(
    reason: (map["reason"] as num?)?.toInt() ?? -1,
    status: (map["status"] as num?)?.toInt() ?? -1,
    importance: (map["importance"] as num?)?.toInt() ?? -1,
    timestamp: (map["timestamp"] as num?)?.toInt() ?? 0,
    description: (map["description"] as String?) ?? "",
    pssKb: (map["pss"] as num?)?.toInt() ?? 0,
    rssKb: (map["rss"] as num?)?.toInt() ?? 0,
    screen: (map["screen"] as String?) ?? "",
  );

  final int reason;
  final int status;
  final int importance;
  final int timestamp;
  final String description;
  final int pssKb;
  final int rssKb;

  // Last screen the dead process reported
  final String screen;
}

int secsSinceRendererGone(int lastRendererGoneMs, int exitMs) {
  if (lastRendererGoneMs <= 0 || lastRendererGoneMs > exitMs) return -1;
  return (exitMs - lastRendererGoneMs) ~/ 1000;
}

/// Background kill without a recent renderer death
bool isQuietBackgroundKill(ProcessExit exit, int secsSinceRg) {
  return exit.importance > 200 && (secsSinceRg < 0 || secsSinceRg > 60);
}

/// Crashlytics already reports Java crashes and ANRs
bool shouldReportExit(ProcessExit exit, int secsSinceRg) {
  return switch (exit.reason) {
    kExitCrashNative => true,
    kExitSignaled || kExitExcessiveResources => !isQuietBackgroundKill(exit, secsSinceRg),
    kExitLowMemory => exit.importance <= 200,
    _ => false,
  };
}

/// Newest exit of each reason, newest first
List<ProcessExit> latestPerReason(Iterable<ProcessExit> exits) {
  final newest = <int, ProcessExit>{};
  for (final exit in exits) {
    final known = newest[exit.reason];
    if (known == null || exit.timestamp > known.timestamp) newest[exit.reason] = exit;
  }
  return newest.values.toList()..sort((a, b) => b.timestamp.compareTo(a.timestamp));
}

String exitImportanceParam(int importance) => _importanceNames.containsKey(importance) ? "$importance" : "other";

String exitStatusParam(int status) => const {6, 9, 11, 15}.contains(status) ? "$status" : "other";

/// Analytics caps parameter values at 100 chars
String exitScreenParam(String screen) {
  if (screen.isEmpty) return "unknown";
  return screen.length > 100 ? screen.substring(0, 100) : screen;
}

String processExitSummary(ProcessExit exit, {required int secsSinceRg, required String webView}) {
  final name = kTrackedExitReasons[exit.reason] ?? "UNKNOWN";
  final importance = _importanceNames[exit.importance] ?? "other";
  final time = DateTime.fromMillisecondsSinceEpoch(exit.timestamp).toUtc().toIso8601String();
  final description = exit.description.length > 200 ? exit.description.substring(0, 200) : exit.description;
  return "AppExit $name reason=${exit.reason} status=${exit.status} importance=$importance(${exit.importance}) "
      "time=$time secsSinceRg=$secsSinceRg pssMb=${exit.pssKb ~/ 1024} rssMb=${exit.rssKb ~/ 1024} "
      "webview=$webView screen=${exitScreenParam(exit.screen)} description=$description";
}
