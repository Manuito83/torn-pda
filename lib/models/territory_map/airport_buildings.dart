import 'dart:math' as math;
import 'dart:ui';

import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/city_buildings.dart' show metresPerMapUnit;
import 'package:torn_pda/models/territory_map/city_mesh.dart';
import 'package:torn_pda/models/territory_map/parked_aircraft.dart';

enum AirportKind { terminal, tower, hangar, hangar3 }

const _cabinFrom = 0.8;
const _cabinWidth = 1.5;

// In dp, 2D map only
const towerMinSide = 14.0;

const _cupGap = 16.0;

const towerWorksLine = 'Tower: Hangar 3 is closed for works';

final class AirportBuilding {
  AirportBuilding(this.kind, this.blocks, {this.ring = const []});

  final AirportKind kind;

  // Paint order, bottom first
  final List<AirportBlock> blocks;
  final List<double> ring;
  late final outline = [for (var i = 0; i < ring.length; i += 2) Offset(ring[i], ring[i + 1])];
  late final roof = ring.isEmpty ? const <int>[] : triangulate(ring, ring.length ~/ 2, const []);

  Offset get centre => Offset(blocks.first.x, blocks.first.z);

  // The ring stands for the first block
  bool outlined(AirportBlock b) => ring.isNotEmpty && identical(b, blocks.first);

  double floorOf(AirportBlock b) => (b.base - blocks.first.base) / metresPerMapUnit;
  double wallOf(AirportBlock b) => (b.top - blocks.first.base) / metresPerMapUnit;
  double vaultOf(AirportBlock b) => b.vault / metresPerMapUnit;
  double ridgeOf(AirportBlock b) => wallOf(b) + vaultOf(b);

  double get top => blocks.map(ridgeOf).reduce(math.max);

  bool covers(Offset at) {
    if (ring.isNotEmpty) return insideRing(at.dx, at.dy, ring);
    for (final b in blocks) {
      final away = at - Offset(b.x, b.z);
      final along = blockAlong(b), across = blockAcross(b);
      if ((away.dx * along.dx + away.dy * along.dy).abs() <= b.halfLength &&
          (away.dx * across.dx + away.dy * across.dy).abs() <= b.halfWidth) {
        return true;
      }
    }
    return false;
  }
}

final class AirportTower {
  const AirportTower();
}

List<AirportBuilding> airportBuildings(AirportPlan plan, Offset hangar3Spot) {
  final hangars = [...plan.hangars]..sort((a, b) => _distance(a, hangar3Spot).compareTo(_distance(b, hangar3Spot)));
  final tower = plan.tower, terminal = plan.terminal;
  return [
    if (terminal != null && terminal.ring.length >= 6) _terminal(terminal),
    if (tower.length == 3)
      AirportBuilding(AirportKind.tower, [
        tower[0],
        _onTop(tower[1], tower[0]),
        _cabin(tower[1]),
        _onTop(tower[2], tower[1]),
      ]),
    if (hangars.isNotEmpty) AirportBuilding(AirportKind.hangar3, [hangars.first]),
    for (final h in hangars.skip(1)) AirportBuilding(AirportKind.hangar, [h]),
  ];
}

double _distance(AirportBlock b, Offset to) => (Offset(b.x, b.z) - to).distance;

// Wound like blockCorners
AirportBuilding _terminal(AirportSlab slab) {
  final ring = ringArea(slab.ring) < 0 ? reverseRing(slab.ring) : slab.ring;
  var box = Rect.fromLTWH(ring[0], ring[1], 0, 0);
  for (var i = 2; i < ring.length; i += 2) {
    box = box.expandToInclude(Rect.fromLTWH(ring[i], ring[i + 1], 0, 0));
  }
  final block = AirportBlock(box.center.dx, box.center.dy, 0, box.width / 2, box.height / 2, slab.base, slab.top);
  return AirportBuilding(AirportKind.terminal, [
    block,
    if (slab.hall case final hall?) _onTop(hall, block),
  ], ring: ring);
}

// World blocks all start at the ground
AirportBlock _onTop(AirportBlock b, AirportBlock under) =>
    AirportBlock(b.x, b.z, b.angle, b.halfLength, b.halfWidth, under.top, b.top);

AirportBlock _cabin(AirportBlock shaft) => AirportBlock(
  shaft.x,
  shaft.z,
  shaft.angle,
  shaft.halfLength * _cabinWidth,
  shaft.halfWidth * _cabinWidth,
  shaft.base + (shaft.top - shaft.base) * _cabinFrom,
  shaft.top,
);

Offset blockAlong(AirportBlock b) => Offset(math.cos(b.angle), math.sin(b.angle));

Offset blockAcross(AirportBlock b) => Offset(-math.sin(b.angle), math.cos(b.angle));

List<Offset> airportFootprint(AirportBuilding building, AirportBlock b, {double grow = 1}) =>
    building.outlined(b) ? building.outline : blockCorners(b, grow: grow);

// Edge 0 on -across
List<Offset> blockCorners(AirportBlock b, {double grow = 1}) {
  final centre = Offset(b.x, b.z);
  final along = blockAlong(b) * b.halfLength * grow, across = blockAcross(b) * b.halfWidth * grow;
  return [centre - along - across, centre + along - across, centre + along + across, centre - along + across];
}

int hangarDoorEdge(AirportBlock b) => math.cos(b.angle) >= 0 ? 2 : 0;

(Offset, Offset) hangarDoor(AirportBlock b) {
  final ring = blockCorners(b), edge = hangarDoorEdge(b), a = ring[edge], to = ring[(edge + 1) % 4];
  return (Offset.lerp(a, to, 0.18)!, Offset.lerp(a, to, 0.82)!);
}

bool hangarDoorLit({required double dark, required bool underWorks}) => dark >= 1 && !underWorks;

List<Offset> sweptRing(List<Offset> ring, Offset shift) {
  final n = ring.length;
  bool leads(int i) {
    final edge = ring[(i + 1) % n] - ring[i];
    return edge.dx * shift.dy - edge.dy * shift.dx < 0;
  }

  final out = <Offset>[];
  for (var i = 0; i < n; i++) {
    final before = leads((i + n - 1) % n), after = leads(i);
    if (!before) out.add(ring[i]);
    if (before || after) out.add(ring[i] + shift);
    if (before && !after) out.add(ring[i]);
  }
  return out;
}

double segmentDistance(Offset p, Offset a, Offset b) {
  final ab = b - a, length = ab.distanceSquared;
  if (length == 0) return (p - a).distance;
  final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / length).clamp(0.0, 1.0);
  return (p - (a + ab * t)).distance;
}

AirportBuilding? airportTower(List<AirportBuilding> airport) =>
    airport.where((b) => b.kind == AirportKind.tower).firstOrNull;

AirportBuilding? airportHangar3(List<AirportBuilding> airport) =>
    airport.where((b) => b.kind == AirportKind.hangar3).firstOrNull;

double towerGrow(double foot, double scale) =>
    markerSize(scale) == 0 ? 1 : math.max(1, towerMinSide / (foot * 2 * scale));

// toTower in dp, foot in map units
bool towerTouched({required double toTower, required double foot, required double scale}) =>
    toTower < math.max(parkedTouchRadius * markerSize(scale), foot * scale);

Offset? boardsCupAt(List<AirportBuilding> airport, BoardsHangar? boards) {
  if (boards == null) return null;
  for (final building in airport) {
    if (building.ring.isNotEmpty || !building.covers(boards.centre)) continue;
    final block = building.blocks.first;
    final out = blockAcross(block) * (hangarDoorEdge(block) == 2 ? 1 : -1);
    return building.centre + out * (block.halfWidth + _cupGap);
  }
  return null;
}

double airportWallLight(Offset out, Offset sun) {
  final length = out.distance;
  if (length == 0) return 0.6;
  return 0.42 + 0.2 * ((out.dx * sun.dx + out.dy * sun.dy) / length + 1);
}

List<int> vaultStripOrder({required bool nearSideLast}) => [
  for (var k = 0; k < vaultSegments; k++) nearSideLast ? k : vaultSegments - 1 - k,
];

// along goes from -1 to 1
(Offset, double) vaultSpot(AirportBlock b, double wall, double rise, int k, double along) {
  final (side, up) = vaultPoint(k);
  final at = Offset(b.x, b.z) + blockAlong(b) * b.halfLength * along + blockAcross(b) * b.halfWidth * side;
  return (at, wall + rise * up);
}

String towerReply({required bool gaveKey, required bool underWorks, required HangarState hangar}) {
  if (gaveKey) return "Tower: key's yours, Hangar 3!";
  if (underWorks) return towerWorksLine;
  return hangar == HangarState.open ? 'Tower: frequency is busy' : 'Tower: try Hangar 3';
}
