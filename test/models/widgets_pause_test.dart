import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/appwidget/widgets_pause.dart';

void main() {
  final now = DateTime(2026, 12, 20, 12);
  int daysAgo(int days, {int extraSeconds = 0}) =>
      now.subtract(Duration(days: days)).millisecondsSinceEpoch ~/ 1000 - extraSeconds;

  test('never recorded counts as open', () {
    expect(widgetsPaused(null, now), isFalse);
    expect(widgetsPaused(0, now), isFalse);
  });

  test('5 and 6 days are still running', () {
    expect(widgetsPaused(daysAgo(5), now), isFalse);
    expect(widgetsPaused(daysAgo(6), now), isFalse);
  });

  test('pauses only after 10 full days', () {
    expect(widgetsPaused(daysAgo(10), now), isFalse);
    expect(widgetsPaused(daysAgo(10, extraSeconds: 1), now), isTrue);
    expect(widgetsPaused(daysAgo(11), now), isTrue);
  });

  test('switch off never pauses', () {
    expect(widgetsPaused(daysAgo(30), now, switchedOff: true), isFalse);
    expect(widgetsPaused(daysAgo(30), now, switchedOff: false), isTrue);
  });
}
