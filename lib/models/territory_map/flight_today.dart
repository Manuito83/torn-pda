import 'dart:math';

import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/menu_header/celebrations.dart';
import 'package:torn_pda/models/territory_map/city_planes.dart';

// Where the game names it differently
const _gameNames = {TornCelebration.tourism: 'World Tourism Day', TornCelebration.anniversary: 'Torn Birthday'};

String flightEventName(TornCelebration celebration) => _gameNames[celebration] ?? celebration.title;

// Only an event the game counts
TornToday flightToday(DateTime now, Set<String> faction) =>
    TornToday(faction: faction, event: celebrationsOn(now).map(flightEventName).where(tornEvents.contains).firstOrNull);

// Null on the ground
BoardSpot? boardSpotOf(Plane plane) {
  final phase = switch (plane.phase) {
    PlanePhase.approach => BoardPhase.approaching,
    PlanePhase.climb || PlanePhase.goAround => BoardPhase.climbing,
    PlanePhase.departing || PlanePhase.inbound || PlanePhase.turn => BoardPhase.cruising,
    _ => null,
  };
  if (phase == null) return null;
  return (
    x: plane.x,
    z: plane.y,
    metres: plane.z * metresPerUnit,
    heading: headingOfXZ(cos(plane.heading), sin(plane.heading)),
    phase: phase,
  );
}
