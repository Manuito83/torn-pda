import 'dart:math' as math;
import 'dart:ui';

import 'package:torn_flight/torn_flight.dart';

const aircraftLabelScale = 1.2;

// In dp
const aircraftMarkerRadius = 15.0;
const _hiddenRadius = 2.5;

const _doorReach = 20.0;

// In dp
const parkedTouchRadius = 24.0;

Offset hangarDoorFor(RideEnd hangar) =>
    hangar.spot + Offset(-math.sin(hangar.heading), math.cos(hangar.heading)) * _doorReach;

final hangarDoorAt = hangarDoorFor(hangarSpot);

bool aircraftLabelShown(double scale) => scale >= aircraftLabelScale;

// 0 when hidden
double markerSize(double scale) {
  final size = math.min(1.0, scale / aircraftLabelScale);
  return size * aircraftMarkerRadius < _hiddenRadius ? 0 : size;
}

bool towerNudgeDue(Set<String> heard, HangarState hangar) => heard.length == 3 && hangar != HangarState.open;

bool hangarTouchable({required bool lightOn, required double scale}) => lightOn || aircraftLabelShown(scale);

// Distances in dp
Object? parkedTouch({
  required RideEnd parked,
  required HangarState hangar,
  required bool underWorks,
  required bool inWorks,
  required bool doorShut,
  bool inHangar = false,
  required double toAircraft,
  required double toDoor,
}) {
  if (underWorks) {
    if (toAircraft < parkedTouchRadius) return parked;
    return inWorks ? const HangarWorks() : null;
  }
  final door = doorShut ? toDoor : double.infinity;
  if (door < parkedTouchRadius && door < toAircraft) return hangar;
  if (toAircraft < parkedTouchRadius) return parked;
  return doorShut && inHangar ? hangar : null;
}

// Helicopter on the H, jet on pad
Map<AircraftKind, RideEnd> spareAircraft(AirportGround? ground) {
  final pad = ground?.pads.firstOrNull;
  return {
    AircraftKind.dragonfly: RideEnd(
      spot: Offset(hangarH.mapX, hangarH.mapZ),
      heading: hangarSpot.heading,
      parked: true,
    ),
    if (pad != null && pad.length >= 8)
      AircraftKind.jet: RideEnd(
        spot: Offset(pad[0] + pad[4], pad[1] + pad[5]) / 2,
        heading: headingOfXZ(pad[2] - pad[0], pad[3] - pad[1]),
        parked: true,
      ),
  };
}

// Nearest one under the finger, in dp
AircraftKind? spareTouched(Map<AircraftKind, double> distances) {
  AircraftKind? best;
  for (final MapEntry(:key, :value) in distances.entries) {
    if (value < parkedTouchRadius && value < (distances[best] ?? double.infinity)) best = key;
  }
  return best;
}

final class BoardsHangar {
  const BoardsHangar(this.ring, this.centre);

  final List<double> ring;
  final Offset centre;
}

BoardsHangar? boardsHangarOf(List<List<double>>? hangars) {
  Offset? west;
  List<double>? ring;
  for (final r in hangars ?? const <List<double>>[]) {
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
  return ring == null ? null : BoardsHangar(ring, west!);
}

// toCentre in dp
bool boardsHangarTouched({required bool inside, required double toCentre}) => inside || toCentre < parkedTouchRadius;

bool schoolInHangar({required int level, required HangarState hangar}) =>
    schoolOpen(level) && hangar == HangarState.open;

final class HangarWorks {
  const HangarWorks();
}

// Map units
const _worksSize = Size(34, 18);
const _worksMinSize = Size(24, 13);

Rect hangarWorksRect(double scale) => Rect.fromCenter(
  center: hangarDoorAt,
  width: math.max(_worksSize.width, _worksMinSize.width / scale),
  height: math.max(_worksSize.height, _worksMinSize.height / scale),
);
