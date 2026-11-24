import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/territory_map/airport_buildings.dart';

const _concrete = Color(0xFFC2BFB8);
const _metal = Color(0xFFADB3BA);
const _roofMetal = Color(0xFF7F8C99);
const _glass = Color(0xFF4C7C9C);
const _cabinLit = Color(0xFFFFD27A);
const _cupColor = Color(0xFFFFC21A);
const _cupEdge = Color(0xFF5A3A00);
const _cupShine = Color(0xFFFFE9A3);
const airportDoorColor = Color(0xFF38404A);
const airportDoorLitColor = Color(0xFFFFC46B);
const airportEdgeColor = Color(0xFF2B323A);

const airportSun = Offset(-0.62, -0.78);

// Shadow length per unit of height
const _cast = Offset(0.55, 0.7);

class AirportArt {
  final _edge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..color = airportEdgeColor;

  Color roof(AirportKind kind, int block) => switch (kind) {
    AirportKind.terminal => block == 0 ? _concrete : _roofMetal,
    AirportKind.tower => block < 2 ? _concrete : _roofMetal,
    _ => _roofMetal,
  };

  Color wall(AirportKind kind, int block, double lights) => switch (kind) {
    AirportKind.terminal => block == 0 ? _concrete : _glass,
    AirportKind.tower => switch (block) {
      2 => Color.lerp(_glass, _cabinLit, lights)!,
      3 => _roofMetal,
      _ => _concrete,
    },
    _ => _metal,
  };

  // One path, shadows never add up
  void shadows(Canvas canvas, Iterable<(AirportBuilding, double)> buildings) {
    final path = Path();
    for (final (building, grow) in buildings) {
      for (final block in building.blocks) {
        final from = building.floorOf(block) * grow, to = building.ridgeOf(block) * grow;
        final foot = airportFootprint(building, block, grow: grow);
        if (building.outlined(block)) {
          path.addPolygon([for (final corner in foot) corner + _cast * to], true);
          continue;
        }
        path.addPolygon(sweptRing([for (final corner in foot) corner + _cast * from], _cast * (to - from)), true);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
    );
  }

  // Canvas in map units
  void flat(Canvas canvas, AirportBuilding building, double scale, double grow, Color veil, {bool doorLit = false}) {
    final line = math.max(0.5, 1 / scale), kind = building.kind;
    for (var i = 0; i < building.blocks.length; i++) {
      final block = building.blocks[i], ring = airportFootprint(building, block, grow: grow);
      final path = Path()..addPolygon(ring, true);
      canvas.drawPath(path, Paint()..color = roof(kind, i));
      if (block.vault > 0) {
        final a = (ring[0] + ring[3]) / 2, b = (ring[1] + ring[2]) / 2, across = blockAcross(block);
        final lit = across.dx * airportSun.dx + across.dy * airportSun.dy > 0;
        canvas
          ..drawPath(
            Path()..addPolygon(lit ? [ring[0], ring[1], b, a] : [a, b, ring[2], ring[3]], true),
            Paint()..color = Colors.black.withValues(alpha: 0.16),
          )
          ..drawLine(
            a,
            b,
            Paint()
              ..color = Colors.white.withValues(alpha: 0.55)
              ..strokeWidth = line,
          );
      }
      canvas
        ..drawPath(path, Paint()..color = veil)
        ..drawPath(path, _edge..strokeWidth = line);
    }
    if (kind != AirportKind.hangar && kind != AirportKind.hangar3) return;
    final (from, to) = hangarDoor(building.blocks.first);
    canvas.drawLine(
      from,
      to,
      Paint()
        ..color = doorLit ? airportDoorLitColor : airportDoorColor
        ..strokeWidth = math.max(1.6, 2.5 / scale),
    );
  }

  void trophy(Canvas canvas, Offset at, double unit) {
    final cup = Path()
      ..moveTo(-7, -11)
      ..lineTo(7, -11)
      ..quadraticBezierTo(7, 1, 1.6, 3)
      ..lineTo(1.6, 7)
      ..lineTo(6, 7)
      ..lineTo(6, 11)
      ..lineTo(-6, 11)
      ..lineTo(-6, 7)
      ..lineTo(-1.6, 7)
      ..lineTo(-1.6, 3)
      ..quadraticBezierTo(-7, 1, -7, -11)
      ..close();
    final handles = Path()
      ..addArc(Rect.fromCircle(center: const Offset(-7, -6), radius: 3.6), math.pi / 2, math.pi)
      ..addArc(Rect.fromCircle(center: const Offset(7, -6), radius: 3.6), -math.pi / 2, math.pi);
    final edge = Paint()
      ..color = _cupEdge
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(unit)
      ..drawPath(handles, edge..strokeWidth = 4)
      ..drawPath(
        handles,
        Paint.from(edge)
          ..color = _cupColor
          ..strokeWidth = 2,
      )
      ..drawPath(cup, edge..strokeWidth = 2.4)
      ..drawPath(cup, Paint()..color = _cupColor)
      ..drawRect(const Rect.fromLTWH(-4.4, -9.4, 2, 7), Paint()..color = _cupShine)
      ..restore();
  }
}
