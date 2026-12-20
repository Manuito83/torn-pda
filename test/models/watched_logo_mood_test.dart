import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/menu_header/watched_logo_mood.dart';

void main() {
  void run(WatchedLogoMood mood, double seconds, {required bool caught}) {
    for (var t = 0.0; t < seconds; t += 0.033) {
      mood.step(0.033, caught: caught);
    }
  }

  test('hides after widening in the light', () {
    final mood = WatchedLogoMood(Random(1));
    run(mood, 0.4, caught: true);
    expect(mood.wide, greaterThan(0.5));
    expect(mood.shut, 0);

    run(mood, 1.5, caught: true);
    expect(mood.shut, 1);

    run(mood, 1, caught: false);
    expect(mood.shut, 0);
    expect(mood.lit, 0);
  });

  test('a tap opens the eyes while hiding', () {
    final mood = WatchedLogoMood(Random(1));
    run(mood, 2, caught: true);
    mood.startle();
    run(mood, 0.5, caught: true);
    expect(mood.shut, lessThan(0.5));
    expect(mood.alarm, greaterThan(0));
  });
}
