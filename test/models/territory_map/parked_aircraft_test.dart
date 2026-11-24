import 'package:flutter_test/flutter_test.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/parked_aircraft.dart';

import 'needs_game.dart';

void main() {
  group('tower nudge', () {
    test('is due with exactly three different jokes heard', () {
      expect(towerNudgeDue({'a', 'b'}, HangarState.closed), isFalse);
      expect(towerNudgeDue({'a', 'b', 'c'}, HangarState.closed), isTrue);
      expect(towerNudgeDue({'a', 'b', 'c', 'd'}, HangarState.closed), isFalse);
    });

    test('is not needed once the hangar is open', () {
      expect(towerNudgeDue({'a', 'b', 'c'}, HangarState.open), isFalse);
      expect(towerNudgeDue({'a', 'b', 'c'}, HangarState.key), isTrue);
    });
  });

  test('a dark shut hangar is touched only up close', () {
    expect(hangarTouchable(lightOn: true, scale: 0.1), isTrue);
    expect(hangarTouchable(lightOn: false, scale: aircraftLabelScale - 0.01), isFalse);
    expect(hangarTouchable(lightOn: false, scale: aircraftLabelScale), isTrue);
  });

  test('the school waits for the key', skip: needsGame, () {
    expect(schoolInHangar(level: schoolLevel, hangar: HangarState.key), isFalse);
    expect(schoolInHangar(level: schoolLevel, hangar: HangarState.open), isTrue);
    expect(schoolInHangar(level: freeLevel, hangar: HangarState.open), isFalse);
  });

  group('hangar door', () {
    const at = Offset(100, 200);

    test('is behind the tail, so it turns with the heading', () {
      final south = hangarDoorFor(const RideEnd(spot: at, heading: 3.141592653589793, parked: false));
      expect(south.dx, closeTo(100, 1e-9));
      expect(south.dy, closeTo(180, 1e-9));
      final east = hangarDoorFor(const RideEnd(spot: at, heading: 3.141592653589793 / 2, parked: false));
      expect(east.dx, closeTo(80, 1e-9));
      expect(east.dy, closeTo(200, 1e-9));
    });
  });

  group('parked touch', () {
    const parked = RideEnd(spot: Offset(10, 10), heading: 0, parked: true);

    Object? touch({
      bool works = false,
      bool inWorks = false,
      bool shut = true,
      bool inHangar = false,
      double aircraft = 100,
      double door = 100,
      HangarState hangar = HangarState.closed,
    }) => parkedTouch(
      parked: parked,
      hangar: hangar,
      underWorks: works,
      inWorks: inWorks,
      doorShut: shut,
      inHangar: inHangar,
      toAircraft: aircraft,
      toDoor: door,
    );

    test('under works the aircraft wins, then the tarp', () {
      expect(touch(works: true, aircraft: 5, inWorks: true), same(parked));
      expect(touch(works: true, inWorks: true), isA<HangarWorks>());
      expect(touch(works: true), isNull);
    });

    test('the door wins only when nearer', () {
      expect(touch(door: 5, aircraft: 20), HangarState.closed);
      expect(touch(door: 20, aircraft: 5), same(parked));
    });

    test('an open or hidden door is not touchable', () {
      expect(touch(door: 5, aircraft: 100, shut: false), isNull);
      expect(touch(door: 5, aircraft: 10, shut: false), same(parked));
    });

    test('a shut hangar is touched across its whole block', () {
      expect(touch(inHangar: true), HangarState.closed);
      expect(touch(inHangar: true, aircraft: 5), same(parked));
      expect(touch(inHangar: true, shut: false), isNull);
    });
  });

  group('boards hangar', () {
    final middle = <double>[936.0, -215, 994, -192, 979, -157, 922, -180];
    final west = <double>[855.0, -248, 912, -225, 898, -190, 841, -213];
    final east = <double>[1018.0, -182, 1075, -159, 1061, -124, 1004, -147];

    test('is the westmost hangar whatever the order', () {
      expect(boardsHangarOf([middle, east, west])?.ring, same(west));
      expect(boardsHangarOf([west, middle, east])?.centre.dx, closeTo(876.5, 0.01));
    });

    test('is touched inside or close to the centre', () {
      expect(boardsHangarTouched(inside: true, toCentre: 90), isTrue);
      expect(boardsHangarTouched(inside: false, toCentre: parkedTouchRadius - 1), isTrue);
      expect(boardsHangarTouched(inside: false, toCentre: parkedTouchRadius), isFalse);
    });
  });

  group('spare aircraft', () {
    AirportGround ground(List<List<double>> pads) => AirportGround(
      runways: const [],
      taxiways: const [],
      hangarLink: const [],
      apron: const [],
      pads: pads,
      stands: const [],
      fence: const [],
      cars: const [],
    );

    test('the jet waits in the middle of the first pad', () {
      final spares = spareAircraft(
        ground([
          [10, 20, 30, 20, 30, 28, 10, 28],
          [100, 100, 120, 100, 120, 108, 100, 108],
        ]),
      );
      expect(spares[AircraftKind.jet]?.spot, const Offset(20, 24));
      expect(spares[AircraftKind.dragonfly]?.spot, Offset(hangarH.mapX, hangarH.mapZ));
    });

    test('without a pad only the helicopter is out', () {
      expect(spareAircraft(ground(const [])).keys, [AircraftKind.dragonfly]);
      expect(spareAircraft(null).keys, [AircraftKind.dragonfly]);
    });

    test('the nearest one inside the finger takes the tap', () {
      expect(spareTouched({AircraftKind.dragonfly: parkedTouchRadius - 1, AircraftKind.jet: 4}), AircraftKind.jet);
      expect(
        spareTouched({AircraftKind.dragonfly: parkedTouchRadius, AircraftKind.jet: parkedTouchRadius + 9}),
        isNull,
      );
    });
  });

  test('markers shrink with the map and hide when tiny', () {
    expect(markerSize(aircraftLabelScale), 1);
    expect(markerSize(100), 1);
    expect(markerSize(aircraftLabelScale / 2), 0.5);
    expect(markerSize(0.01), 0);
  });
}
