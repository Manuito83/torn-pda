import 'dart:math' as math;
import 'dart:ui';

import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/city_buildings.dart' show metresPerMapUnit;
import 'package:torn_pda/models/territory_map/city_mesh.dart';
import 'package:torn_pda/models/territory_map/parked_rig.dart';

enum SiteKind { terminal, mast, lobby, lobby3 }

const _cabinFrom = 0.8;
const _cabinWidth = 1.5;

// In dp, 2D map only
const mastMinSide = 14.0;

const _cupGap = 16.0;

const mastWorksLine = 'Tower: Hangar 3 is closed for works';

final class SiteBuilding {
  SiteBuilding(this.kind, this.blocks, {this.ring = const []});

  final SiteKind kind;

  // Paint order, bottom first
  final List<SiteBlock> blocks;
  final List<double> ring;
  late final outline = [for (var i = 0; i < ring.length; i += 2) Offset(ring[i], ring[i + 1])];
  late final roof = ring.isEmpty ? const <int>[] : triangulate(ring, ring.length ~/ 2, const []);

  Offset get centre => Offset(blocks.first.x, blocks.first.z);

  // The ring stands for the first block
  bool outlined(SiteBlock b) => ring.isNotEmpty && identical(b, blocks.first);

  double floorOf(SiteBlock b) => (b.base - blocks.first.base) / metresPerMapUnit;
  double wallOf(SiteBlock b) => (b.top - blocks.first.base) / metresPerMapUnit;
  double vaultOf(SiteBlock b) => b.vault / metresPerMapUnit;
  double ridgeOf(SiteBlock b) => wallOf(b) + vaultOf(b);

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

final class SiteMast {
  const SiteMast();
}

List<SiteBuilding> siteBuildings(SitePlan plan, Offset lobby3Spot) {
  final pads = [...plan.pads]..sort((a, b) => _distance(a, lobby3Spot).compareTo(_distance(b, lobby3Spot)));
  final mast = plan.mast, terminal = plan.terminal;
  return [
    if (terminal != null && terminal.ring.length >= 6) _terminal(terminal),
    if (mast.length == 3)
      SiteBuilding(SiteKind.mast, [mast[0], _onTop(mast[1], mast[0]), _cabin(mast[1]), _onTop(mast[2], mast[1])]),
    if (pads.isNotEmpty) SiteBuilding(SiteKind.lobby3, [pads.first]),
    for (final h in pads.skip(1)) SiteBuilding(SiteKind.lobby, [h]),
  ];
}

double _distance(SiteBlock b, Offset to) => (Offset(b.x, b.z) - to).distance;

// Wound like blockCorners
SiteBuilding _terminal(SiteSlab slab) {
  final ring = ringArea(slab.ring) < 0 ? reverseRing(slab.ring) : slab.ring;
  var box = Rect.fromLTWH(ring[0], ring[1], 0, 0);
  for (var i = 2; i < ring.length; i += 2) {
    box = box.expandToInclude(Rect.fromLTWH(ring[i], ring[i + 1], 0, 0));
  }
  final block = SiteBlock(box.center.dx, box.center.dy, 0, box.width / 2, box.height / 2, slab.base, slab.top);
  return SiteBuilding(SiteKind.terminal, [block, if (slab.hall case final hall?) _onTop(hall, block)], ring: ring);
}

// World blocks all start at the ground
SiteBlock _onTop(SiteBlock b, SiteBlock under) =>
    SiteBlock(b.x, b.z, b.angle, b.halfLength, b.halfWidth, under.top, b.top);

SiteBlock _cabin(SiteBlock shaft) => SiteBlock(
  shaft.x,
  shaft.z,
  shaft.angle,
  shaft.halfLength * _cabinWidth,
  shaft.halfWidth * _cabinWidth,
  shaft.base + (shaft.top - shaft.base) * _cabinFrom,
  shaft.top,
);

Offset blockAlong(SiteBlock b) => Offset(math.cos(b.angle), math.sin(b.angle));

Offset blockAcross(SiteBlock b) => Offset(-math.sin(b.angle), math.cos(b.angle));

List<Offset> siteFootprint(SiteBuilding building, SiteBlock b, {double grow = 1}) =>
    building.outlined(b) ? building.outline : blockCorners(b, grow: grow);

// Edge 0 on -across
List<Offset> blockCorners(SiteBlock b, {double grow = 1}) {
  final centre = Offset(b.x, b.z);
  final along = blockAlong(b) * b.halfLength * grow, across = blockAcross(b) * b.halfWidth * grow;
  return [centre - along - across, centre + along - across, centre + along + across, centre - along + across];
}

int lobbyDoorEdge(SiteBlock b) => math.cos(b.angle) >= 0 ? 2 : 0;

(Offset, Offset) lobbyDoor(SiteBlock b) {
  final ring = blockCorners(b), edge = lobbyDoorEdge(b), a = ring[edge], to = ring[(edge + 1) % 4];
  return (Offset.lerp(a, to, 0.18)!, Offset.lerp(a, to, 0.82)!);
}

bool lobbyDoorLit({required double dark, required bool underWorks}) => dark >= 1 && !underWorks;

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

SiteBuilding? siteMast(List<SiteBuilding> site) => site.where((b) => b.kind == SiteKind.mast).firstOrNull;

SiteBuilding? siteLobby3(List<SiteBuilding> site) => site.where((b) => b.kind == SiteKind.lobby3).firstOrNull;

double mastGrow(double foot, double scale) =>
    markerSize(scale) == 0 ? 1 : math.max(1, mastMinSide / (foot * 2 * scale));

// toMast in dp, foot in map units
bool mastTouched({required double toMast, required double foot, required double scale}) =>
    toMast < math.max(parkedTouchRadius * markerSize(scale), foot * scale);

Offset? boardsCupAt(List<SiteBuilding> site, BoardsLobby? boards) {
  if (boards == null) return null;
  for (final building in site) {
    if (building.ring.isNotEmpty || !building.covers(boards.centre)) continue;
    final block = building.blocks.first;
    final out = blockAcross(block) * (lobbyDoorEdge(block) == 2 ? 1 : -1);
    return building.centre + out * (block.halfWidth + _cupGap);
  }
  return null;
}

double siteWallLight(Offset out, Offset sun) {
  final length = out.distance;
  if (length == 0) return 0.6;
  return 0.42 + 0.2 * ((out.dx * sun.dx + out.dy * sun.dy) / length + 1);
}

List<int> vaultStripOrder({required bool nearSideLast}) => [
  for (var k = 0; k < vaultSegments; k++) nearSideLast ? k : vaultSegments - 1 - k,
];

// along goes from -1 to 1
(Offset, double) vaultSpot(SiteBlock b, double wall, double rise, int k, double along) {
  final (side, up) = vaultPoint(k);
  final at = Offset(b.x, b.z) + blockAlong(b) * b.halfLength * along + blockAcross(b) * b.halfWidth * side;
  return (at, wall + rise * up);
}

String mastReply({required bool gaveKey, required bool underWorks, required LobbyState lobby}) {
  if (gaveKey) return "Tower: key's yours, Hangar 3!";
  if (underWorks) return mastWorksLine;
  return lobby == LobbyState.open ? 'Tower: frequency is busy' : 'Tower: try Hangar 3';
}
