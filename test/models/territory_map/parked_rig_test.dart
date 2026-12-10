import 'package:flutter_test/flutter_test.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/parked_rig.dart';

import 'needs_game.dart';

void main() {
  group('mast nudge', () {
    test('is due with exactly three different jokes heard', () {
      expect(mastNudgeDue({'a', 'b'}, LobbyState.closed), isFalse);
      expect(mastNudgeDue({'a', 'b', 'c'}, LobbyState.closed), isTrue);
      expect(mastNudgeDue({'a', 'b', 'c', 'd'}, LobbyState.closed), isFalse);
    });

    test('is not needed once the lobby is open', () {
      expect(mastNudgeDue({'a', 'b', 'c'}, LobbyState.open), isFalse);
      expect(mastNudgeDue({'a', 'b', 'c'}, LobbyState.key), isTrue);
    });
  });

  test('a dark shut lobby is touched only up close', () {
    expect(lobbyTouchable(lightOn: true, scale: 0.1), isTrue);
    expect(lobbyTouchable(lightOn: false, scale: rigLabelScale - 0.01), isFalse);
    expect(lobbyTouchable(lightOn: false, scale: rigLabelScale), isTrue);
  });

  test('the course waits for the key', skip: needsGame, () {
    expect(courseInLobby(level: coursesLevel, lobby: LobbyState.key), isFalse);
    expect(courseInLobby(level: coursesLevel, lobby: LobbyState.open), isTrue);
    expect(courseInLobby(level: freeLevel, lobby: LobbyState.open), isFalse);
  });

  group('lobby door', () {
    const at = Offset(100, 200);

    test('is behind the tail, so it turns with the heading', () {
      final south = lobbyDoorFor(const RideEnd(spot: at, heading: 3.141592653589793, parked: false));
      expect(south.dx, closeTo(100, 1e-9));
      expect(south.dy, closeTo(180, 1e-9));
      final east = lobbyDoorFor(const RideEnd(spot: at, heading: 3.141592653589793 / 2, parked: false));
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
      bool inLobby = false,
      double rig = 100,
      double door = 100,
      LobbyState lobby = LobbyState.closed,
    }) => parkedTouch(
      parked: parked,
      lobby: lobby,
      underWorks: works,
      inWorks: inWorks,
      doorShut: shut,
      inLobby: inLobby,
      toRig: rig,
      toDoor: door,
    );

    test('under works the rig wins, then the tarp', () {
      expect(touch(works: true, rig: 5, inWorks: true), same(parked));
      expect(touch(works: true, inWorks: true), isA<LobbyWorks>());
      expect(touch(works: true), isNull);
    });

    test('the door wins only when nearer', () {
      expect(touch(door: 5, rig: 20), LobbyState.closed);
      expect(touch(door: 20, rig: 5), same(parked));
    });

    test('an open or hidden door is not touchable', () {
      expect(touch(door: 5, rig: 100, shut: false), isNull);
      expect(touch(door: 5, rig: 10, shut: false), same(parked));
    });

    test('a shut lobby is touched across its whole block', () {
      expect(touch(inLobby: true), LobbyState.closed);
      expect(touch(inLobby: true, rig: 5), same(parked));
      expect(touch(inLobby: true, shut: false), isNull);
    });
  });

  group('boards lobby', () {
    final middle = <double>[936.0, -215, 994, -192, 979, -157, 922, -180];
    final west = <double>[855.0, -248, 912, -225, 898, -190, 841, -213];
    final east = <double>[1018.0, -182, 1075, -159, 1061, -124, 1004, -147];

    test('is the westmost lobby whatever the order', () {
      expect(boardsLobbyOf([middle, east, west])?.ring, same(west));
      expect(boardsLobbyOf([west, middle, east])?.centre.dx, closeTo(876.5, 0.01));
    });

    test('is touched inside or close to the centre', () {
      expect(boardsLobbyTouched(inside: true, toCentre: 90), isTrue);
      expect(boardsLobbyTouched(inside: false, toCentre: parkedTouchRadius - 1), isTrue);
      expect(boardsLobbyTouched(inside: false, toCentre: parkedTouchRadius), isFalse);
    });
  });

  group('spare rig', () {
    SiteGround ground(List<List<double>> pads) => SiteGround(
      strips: const [],
      lanes: const [],
      padLink: const [],
      yard: const [],
      pads: pads,
      stands: const [],
      fence: const [],
      cars: const [],
    );

    test('the jet waits in the middle of the first pad', () {
      final spares = spareRig(
        ground([
          [10, 20, 30, 20, 30, 28, 10, 28],
          [100, 100, 120, 100, 120, 108, 100, 108],
        ]),
      );
      expect(spares[RigKind.jet]?.spot, const Offset(20, 24));
      expect(spares[RigKind.dragonfly]?.spot, Offset(padH.mapX, padH.mapZ));
    });

    test('without a pad only the helicopter is out', () {
      expect(spareRig(ground(const [])).keys, [RigKind.dragonfly]);
      expect(spareRig(null).keys, [RigKind.dragonfly]);
    });

    test('the nearest one inside the finger takes the tap', () {
      expect(spareTouched({RigKind.dragonfly: parkedTouchRadius - 1, RigKind.jet: 4}), RigKind.jet);
      expect(spareTouched({RigKind.dragonfly: parkedTouchRadius, RigKind.jet: parkedTouchRadius + 9}), isNull);
    });
  });

  test('markers shrink with the map and hide when tiny', () {
    expect(markerSize(rigLabelScale), 1);
    expect(markerSize(100), 1);
    expect(markerSize(rigLabelScale / 2), 0.5);
    expect(markerSize(0.01), 0);
  });
}
