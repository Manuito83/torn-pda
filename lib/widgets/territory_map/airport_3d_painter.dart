import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/airport_buildings.dart';
import 'package:torn_pda/models/territory_map/city_camera.dart';
import 'package:torn_pda/models/territory_map/city_scene.dart';
import 'package:torn_pda/models/territory_map/parked_aircraft.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/providers/territory_map_3d_controller.dart';
import 'package:torn_pda/widgets/territory_map/airport_art.dart';
import 'package:torn_pda/widgets/territory_map/parked_aircraft_art.dart';

class Airport3dPainter {
  Airport3dPainter(this.host, this.boards, this.parked);

  final FlightHostController host;
  final BoardsHangar? Function() boards;
  final ParkedAircraftArt parked;
  final _art = AirportArt();
  final _matrix = Float64List(16);
  final _fill = Paint();
  final _edge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..color = airportEdgeColor.withValues(alpha: 0.7);

  bool _inView(CityProjection p, Size size, AirportBuilding building) {
    final centre = building.centre, first = building.blocks.first;
    final radius = Offset(first.halfLength, first.halfWidth).distance;
    if (p.place(centre.dx, centre.dy, 0)) {
      final margin = (radius + building.top) * p.k + 40;
      return p.sx >= -margin && p.sy >= -margin && p.sx <= size.width + margin && p.sy <= size.height + margin;
    }
    if (building.outline.isEmpty) return false;
    final dx = centre.dx - p.camera.x, dy = centre.dy - p.camera.y;
    final ry = dx * p.sinYaw + dy * p.cosYaw;
    if (p.distance - (ry - radius) * p.sinPitch < p.near) return false;
    return building.outline.any((at) => p.place(at.dx, at.dy, 0));
  }

  // With its depth, farthest first
  List<(AirportBuilding, double)> seen(CityProjection p, Size size) {
    if (!host.gameShown || host.riding) return const [];
    final seen = <(AirportBuilding, double)>[];
    for (final building in host.airport) {
      if (!_inView(p, size, building)) continue;
      final centre = building.centre;
      seen.add((building, depthKey(p, centre.dx, centre.dy)));
    }
    return seen..sort((a, b) => b.$2.compareTo(a.$2));
  }

  void ground(Canvas canvas, CityProjection p, Size size) {
    final cup = host.gameShown && !host.riding ? boardsCupAt(host.airport, boards()) : null;
    if (cup == null || !p.place(cup.dx, cup.dy, 0) || markerSize(p.k) == 0) return;
    final unit = markerSize(p.k) / p.k;
    if (p.sx < -60 || p.sy < -60 || p.sx > size.width + 60 || p.sy > size.height + 60) return;
    if (!p.flatten(cup, _matrix)) return;
    canvas
      ..save()
      ..transform(_matrix);
    _art.trophy(canvas, cup, unit);
    canvas.restore();
  }

  void _face(Canvas canvas, List<Offset?> corners, Color color, double light) {
    final points = corners.nonNulls.toList();
    if (points.length < corners.length) return;
    final path = Path()..addPolygon(points, true);
    canvas
      ..drawPath(path, _fill..color = Color.lerp(Colors.black, color, light)!)
      ..drawPath(path, _edge);
  }

  Offset? _at(CityProjection p, (Offset, double) spot) => p.project(spot.$1.dx, spot.$1.dy, spot.$2);

  void _vault(Canvas canvas, CityProjection p, AirportBlock block, Color color, double wall, double rise) {
    final across = blockAcross(block);
    final sun = across.dx * airportSun.dx + across.dy * airportSun.dy;
    final near = across.dx * p.sinYaw + across.dy * p.cosYaw > 0;
    for (final s in vaultStripOrder(nearSideLast: near)) {
      final tilt = -math.cos((s + 0.5) / vaultSegments * math.pi);
      _face(
        canvas,
        [
          _at(p, vaultSpot(block, wall, rise, s, -1)),
          _at(p, vaultSpot(block, wall, rise, s, 1)),
          _at(p, vaultSpot(block, wall, rise, s + 1, 1)),
          _at(p, vaultSpot(block, wall, rise, s + 1, -1)),
        ],
        color,
        0.8 + 0.2 * tilt * sun,
      );
    }
  }

  List<Offset?> _door(CityProjection p, AirportBuilding hangar) {
    final block = hangar.blocks.first;
    final (from, to) = hangarDoor(block);
    final floor = hangar.floorOf(block), lintel = floor + (hangar.wallOf(block) - floor) * 0.8;
    return [
      p.project(from.dx, from.dy, floor),
      p.project(to.dx, to.dy, floor),
      p.project(to.dx, to.dy, lintel),
      p.project(from.dx, from.dy, lintel),
    ];
  }

  // Drawn over the night veil
  void doorLight(Canvas canvas, CityProjection p) {
    final hangar = host.gameShown && !host.riding ? airportHangar3(host.airport) : null;
    if (hangar == null || !hangarDoorLit(dark: host.night().dark, underWorks: host.underWorks)) return;
    final (from, to) = hangarDoor(hangar.blocks.first);
    if ((to.dy - from.dy) * p.sinYaw + (from.dx - to.dx) * p.cosYaw <= 0) return;
    final corners = _door(p, hangar).nonNulls.toList();
    if (corners.length == 4) canvas.drawPath(Path()..addPolygon(corners, true), _fill..color = airportDoorLitColor);
  }

  void _block(Canvas canvas, CityProjection p, AirportBuilding building, int i) {
    final block = building.blocks[i], kind = building.kind, ring = blockCorners(block);
    final floor = building.floorOf(block), wall = building.wallOf(block);
    final wallColor = _art.wall(kind, i, host.night().lights), roofColor = _art.roof(kind, i);
    final hangar = kind == AirportKind.hangar || kind == AirportKind.hangar3;
    final gables = <(int, double)>[];
    Offset? up(Offset at, double z) => p.project(at.dx, at.dy, z);
    for (var e = 0; e < 4; e++) {
      final a = ring[e], b = ring[(e + 1) % 4], out = Offset(b.dy - a.dy, a.dx - b.dx);
      if (out.dx * p.sinYaw + out.dy * p.cosYaw <= 0) continue;
      final light = airportWallLight(out, airportSun);
      _face(canvas, [up(a, floor), up(b, floor), up(b, wall), up(a, wall)], wallColor, light);
      if (block.vault > 0 && e.isOdd) gables.add((e, light));
      if (!hangar || e != hangarDoorEdge(block)) continue;
      _face(canvas, _door(p, building), airportDoorColor, light);
    }
    if (block.vault == 0) {
      return _face(canvas, [for (final corner in ring) up(corner, wall)], roofColor, 1);
    }
    final rise = building.vaultOf(block);
    _vault(canvas, p, block, roofColor, wall, rise);
    for (final (e, light) in gables) {
      final end = e == 1 ? 1.0 : -1.0;
      _face(
        canvas,
        [for (var s = 0; s <= vaultSegments; s++) _at(p, vaultSpot(block, wall, rise, s, end))],
        wallColor,
        light,
      );
    }
  }

  void _slab(Canvas canvas, CityProjection p, AirportBuilding building) {
    final outline = building.outline, count = outline.length, roof = building.roof;
    final wall = building.wallOf(building.blocks.first), color = _art.wall(building.kind, 0, 0);
    final foot = [for (final at in outline) p.project(at.dx, at.dy, 0)];
    final top = [for (final at in outline) p.project(at.dx, at.dy, wall)];
    final walls = <(double, int)>[];
    for (var e = 0; e < count; e++) {
      final a = outline[e], b = outline[(e + 1) % count];
      if ((b.dy - a.dy) * p.sinYaw + (a.dx - b.dx) * p.cosYaw <= 0) continue;
      walls.add((depthKey(p, (a.dx + b.dx) / 2, (a.dy + b.dy) / 2), e));
    }
    walls.sort((a, b) => b.$1.compareTo(a.$1));
    for (final (_, e) in walls) {
      final next = (e + 1) % count, a = outline[e], b = outline[next];
      final light = airportWallLight(Offset(b.dy - a.dy, a.dx - b.dx), airportSun);
      _face(canvas, [foot[e], foot[next], top[next], top[e]], color, light);
    }
    final positions = Float32List(roof.length * 2);
    var n = 0;
    for (var i = 0; i < roof.length; i += 3) {
      final a = top[roof[i]], b = top[roof[i + 1]], c = top[roof[i + 2]];
      if (a == null || b == null || c == null) continue;
      for (final corner in [a, b, c]) {
        positions[n++] = corner.dx;
        positions[n++] = corner.dy;
      }
    }
    if (n > 0) {
      final vertices = ui.Vertices.raw(ui.VertexMode.triangles, Float32List.sublistView(positions, 0, n));
      canvas.drawVertices(vertices, BlendMode.srcOver, _fill..color = _art.roof(building.kind, 0));
      vertices.dispose();
    }
    final rim = Path();
    for (var e = 0; e < count; e++) {
      final a = top[e], b = top[(e + 1) % count];
      if (a == null || b == null) continue;
      rim
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy);
    }
    canvas.drawPath(rim, _edge);
  }

  double? _scaleAt(CityProjection p, Offset at, double margin) {
    if (!p.place(at.dx, at.dy, 0)) return null;
    final size = p.size;
    final out = p.sx < -margin || p.sy < -margin || p.sx > size.width + margin || p.sy > size.height + margin;
    return out ? null : p.k;
  }

  void _countDoorSeen(CityProjection p) {
    final k = _scaleAt(p, hangarDoorAt, 80);
    if (k != null && !host.hangarOpen && hangarTouchable(lightOn: host.lightOn, scale: k)) host.countHangarSeen();
  }

  void _works(Canvas canvas, CityProjection p) {
    final door = hangarDoorAt, k = _scaleAt(p, door, 140);
    if (k == null) return;
    host.countHangarSeen();
    final box = hangarWorksRect(k);
    final lamps = [
      for (final corner in [box.topLeft, box.topRight]) ?p.project(corner.dx, corner.dy, 0),
    ];
    if (!p.flatten(door, _matrix)) return;
    canvas
      ..save()
      ..transform(_matrix);
    parked.tarp(canvas, box, 1 / k);
    canvas.restore();
    parked.lamps(canvas, lamps, 1, host.night().lights);
  }

  void body(Canvas canvas, CityProjection p, AirportBuilding building) {
    final placed = p.place(building.centre.dx, building.centre.dy, 0);
    if (!placed && building.outline.isEmpty) return;
    _edge.strokeWidth = math.min(1, math.max(0.4, placed ? p.k : 1));
    final slab = building.outline.isNotEmpty;
    if (slab) _slab(canvas, p, building);
    for (var i = slab ? 1 : 0; i < building.blocks.length; i++) {
      _block(canvas, p, building, i);
    }
    if (building.kind == AirportKind.hangar3) {
      if (host.underWorks) {
        _works(canvas, p);
      } else {
        _countDoorSeen(p);
      }
    }
  }
}

Object? airportHit3d(FlightHostController host, TerritoryMap3dController scene, Offset at) {
  final tower = host.gameShown && !host.riding && scene.mesh != null ? airportTower(host.airport) : null;
  if (tower == null) return null;
  final p = scene.projection, centre = tower.centre;
  final foot = p.project(centre.dx, centre.dy, 0), tip = p.project(centre.dx, centre.dy, tower.top);
  if (foot == null || tip == null) return null;
  final touched = towerTouched(toTower: segmentDistance(at, foot, tip), foot: tower.blocks.first.halfWidth, scale: p.k);
  return touched ? const AirportTower() : null;
}
