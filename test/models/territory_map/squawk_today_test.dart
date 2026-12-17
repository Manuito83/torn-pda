import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/menu_header/celebrations.dart';
import 'package:torn_pda/models/territory_map/city_planes.dart';
import 'package:torn_pda/models/territory_map/squawk_today.dart';

import 'needs_game.dart';

void main() {
  test('every event the game counts has a celebration behind it', skip: needsGame, () {
    expect({for (final celebration in TornCelebration.values) squawkEventName(celebration)}, containsAll(tornEvents));
  });

  test('today carries the faction and the event under its game name', skip: needsGame, () {
    final birthday = squawkToday(DateTime.utc(2026, 11, 15, 12), {'ABC'});
    expect(birthday.event, 'Torn Birthday');
    expect(birthday.faction, {'ABC'});
    expect(squawkToday(DateTime.utc(2026, 9, 27, 12), const {}).event, 'World Tourism Day');
    expect(squawkToday(DateTime.utc(2026, 2, 3, 12), const {}).event, isNull);
  });

  test('Easter still counts on the day it shares with 420 Day', skip: needsGame, () {
    expect(squawkToday(DateTime.utc(2028, 4, 19, 12), const {}).event, 'Easter Egg Hunt');
    expect(squawkToday(DateTime.utc(2028, 4, 20, 12), const {}).event, isNull);
  });

  group('boarding spot', () {
    Plane plane(PlanePhase phase, [double heading = 0]) => Plane(
      arriving: true,
      phase: phase,
      x: 300,
      y: -40,
      z: 50,
      heading: heading,
      speed: 1,
      destination: 0,
      alpha: 1,
      size: 10,
    );

    test('follows what the liner is doing', () {
      expect(boardSpotOf(plane(PlanePhase.approach))?.phase, BoardPhase.approaching);
      expect(boardSpotOf(plane(PlanePhase.goAround))?.phase, BoardPhase.climbing);
      expect(boardSpotOf(plane(PlanePhase.inbound))?.phase, BoardPhase.cruising);
    });

    test('is where the map draws it, height in metres', () {
      final spot = boardSpotOf(plane(PlanePhase.climb))!;
      expect((spot.x, spot.z), (300, -40));
      expect(spot.metres, 50 * metresPerUnit);
    });

    test('up the map is north, right is east', skip: needsGame, () {
      double heading(double onMap) => boardSpotOf(plane(PlanePhase.inbound, onMap))!.heading;
      expect(heading(-pi / 2), closeTo(0, 1e-9));
      expect(heading(0), closeTo(pi / 2, 1e-9));
      expect(heading(pi), closeTo(-pi / 2, 1e-9));
    });

    test('there is none on the strip or the taxiway', () {
      for (final phase in [PlanePhase.roll, PlanePhase.rollout, PlanePhase.taxi, PlanePhase.rejected]) {
        expect(boardSpotOf(plane(phase)), isNull, reason: phase.name);
      }
    });
  });
}
