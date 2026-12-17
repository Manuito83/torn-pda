// Same in WidgetCommon.java and PdaWidgetParts.swift
const widgetsReminderAfter = Duration(days: 6);
const widgetsPauseAfter = Duration(days: 10);

/// [lastOpenSeconds] is the last app open (epoch seconds), null or 0 if never recorded.
/// [switchedOff] is the Remote Config switch turned off: never paused
bool widgetsPaused(int? lastOpenSeconds, DateTime now, {bool switchedOff = false}) {
  if (switchedOff || lastOpenSeconds == null || lastOpenSeconds <= 0) return false;
  final lastOpen = DateTime.fromMillisecondsSinceEpoch(lastOpenSeconds * 1000);
  return now.difference(lastOpen) > widgetsPauseAfter;
}
