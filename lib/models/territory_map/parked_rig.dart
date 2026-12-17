import 'dart:math' as math;
import 'dart:ui';

import 'package:squawk/squawk.dart';

const rigLabelScale = 1.2;

// In dp
const rigMarkerRadius = 15.0;
const _hiddenRadius = 2.5;

const _doorReach = 20.0;

// In dp
const parkedTouchRadius = 24.0;

Offset lobbyDoorFor(RideEnd lobby) =>
    lobby.spot + Offset(-math.sin(lobby.heading), math.cos(lobby.heading)) * _doorReach;

final lobbyDoorAt = lobbyDoorFor(padSpot);

bool rigLabelShown(double scale) => scale >= rigLabelScale;

// 0 when hidden
double markerSize(double scale) {
  final size = math.min(1.0, scale / rigLabelScale);
  return size * rigMarkerRadius < _hiddenRadius ? 0 : size;
}

bool mastNudgeDue(Set<String> heard, LobbyState lobby) => heard.length == 3 && lobby != LobbyState.open;

bool lobbyTouchable({required bool lightOn, required double scale}) => lightOn || rigLabelShown(scale);

// Distances in dp
Object? parkedTouch({
  required RideEnd parked,
  required LobbyState lobby,
  required bool underWorks,
  required bool inWorks,
  required bool doorShut,
  bool inLobby = false,
  required double toRig,
  required double toDoor,
}) {
  if (underWorks) {
    if (toRig < parkedTouchRadius) return parked;
    return inWorks ? const LobbyWorks() : null;
  }
  final door = doorShut ? toDoor : double.infinity;
  if (door < parkedTouchRadius && door < toRig) return lobby;
  if (toRig < parkedTouchRadius) return parked;
  return doorShut && inLobby ? lobby : null;
}

// Helicopter on the H, jet on pad
Map<RigKind, RideEnd> spareRig(SiteGround? ground) {
  final pad = ground?.pads.firstOrNull;
  return {
    RigKind.dragonfly: RideEnd(spot: Offset(padH.mapX, padH.mapZ), heading: padSpot.heading, parked: true),
    if (pad != null && pad.length >= 8)
      RigKind.jet: RideEnd(
        spot: Offset(pad[0] + pad[4], pad[1] + pad[5]) / 2,
        heading: headingOfXZ(pad[2] - pad[0], pad[3] - pad[1]),
        parked: true,
      ),
  };
}

// Nearest one under the finger, in dp
RigKind? spareTouched(Map<RigKind, double> distances) {
  RigKind? best;
  for (final MapEntry(:key, :value) in distances.entries) {
    if (value < parkedTouchRadius && value < (distances[best] ?? double.infinity)) best = key;
  }
  return best;
}

final class BoardsLobby {
  const BoardsLobby(this.ring, this.centre);

  final List<double> ring;
  final Offset centre;
}

BoardsLobby? boardsLobbyOf(List<List<double>>? pads) {
  Offset? west;
  List<double>? ring;
  for (final r in pads ?? const <List<double>>[]) {
    if (r.length < 6) continue;
    var x = 0.0, y = 0.0;
    for (var i = 0; i < r.length; i += 2) {
      x += r[i];
      y += r[i + 1];
    }
    final centre = Offset(x, y) / (r.length / 2);
    if (west == null || centre.dx < west.dx) {
      west = centre;
      ring = r;
    }
  }
  return ring == null ? null : BoardsLobby(ring, west!);
}

// toCentre in dp
bool boardsLobbyTouched({required bool inside, required double toCentre}) => inside || toCentre < parkedTouchRadius;

bool courseInLobby({required int level, required LobbyState lobby}) => coursesOpen(level) && lobby == LobbyState.open;

final class LobbyWorks {
  const LobbyWorks();
}

// Map units
const _worksSize = Size(34, 18);
const _worksMinSize = Size(24, 13);

Rect lobbyWorksRect(double scale) => Rect.fromCenter(
  center: lobbyDoorAt,
  width: math.max(_worksSize.width, _worksMinSize.width / scale),
  height: math.max(_worksSize.height, _worksMinSize.height / scale),
);
