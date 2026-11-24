import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/widgets/territory_map/aircraft_badge.dart';

String aircraftNameOf(AircraftKind kind) => switch (kind) {
  AircraftKind.sparrow => 'Sparrow RG',
  AircraftKind.dragonfly => 'Dragonfly',
  AircraftKind.jet => jetName,
};

const _tarpColor = Color(0xFF2F6EA5);
const _poleColor = Color(0xFFD4D9DF);
const _lampColor = Color(0xFFFF6A3D);

// Map angle, nose along +x
double parkedMapAngle(double heading) => heading - pi / 2;

class ParkedAircraftArt {
  final _silhouettes = {for (final kind in AircraftKind.values) kind: AircraftSilhouette(kind)};
  final _ring = Paint()
    ..style = PaintingStyle.stroke
    ..color = Colors.white.withValues(alpha: 0.55);
  final _labels = {
    for (final kind in AircraftKind.values)
      kind: TextPainter(
        text: TextSpan(
          text: aircraftNameOf(kind),
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
  };

  void dispose() {
    for (final label in _labels.values) {
      label.dispose();
    }
  }

  void _glow(Canvas canvas, Offset at, double radius, Color color, double alpha) => canvas.drawCircle(
    at,
    radius,
    Paint()..shader = ui.Gradient.radial(at, radius, [color.withValues(alpha: alpha), color.withValues(alpha: 0)]),
  );

  void tarp(Canvas canvas, Rect box, double unit) {
    canvas.drawRect(box, Paint()..color = _tarpColor.withValues(alpha: 0.92));
    final folds = Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..strokeWidth = unit;
    for (var i = 1; i < 6; i++) {
      final x = box.left + box.width * i / 6;
      canvas.drawLine(Offset(x, box.top), Offset(x, box.bottom), folds);
    }
    final poles = Paint()
      ..color = _poleColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(0.6, 1.2 * unit);
    final bay = box.width / 4;
    for (var i = 0; i <= 4; i++) {
      canvas.drawLine(Offset(box.left + bay * i, box.top), Offset(box.left + bay * i, box.bottom), poles);
    }
    for (final y in [box.top, box.center.dy, box.bottom]) {
      canvas.drawLine(Offset(box.left, y), Offset(box.right, y), poles);
    }
    for (var i = 0; i < 4; i++) {
      final x = box.left + bay * i, down = i.isEven;
      canvas.drawLine(Offset(x, down ? box.top : box.bottom), Offset(x + bay, down ? box.bottom : box.top), poles);
    }
  }

  void lamps(Canvas canvas, List<Offset> at, double unit, double lights) {
    for (final lamp in at) {
      if (lights > 0) _glow(canvas, lamp, 14 * unit, _lampColor, 0.6 * lights);
      canvas.drawCircle(lamp, 2 * unit, Paint()..color = _lampColor);
    }
  }

  void aircraft(
    Canvas canvas,
    Offset at,
    double radius,
    double heading,
    double unit, {
    AircraftKind kind = AircraftKind.sparrow,
    bool locked = false,
  }) {
    canvas.drawCircle(at, radius * 1.5, _ring..strokeWidth = unit);
    _silhouettes[kind]!.paint(canvas, at, radius, parkedMapAngle(heading), locked: locked);
  }

  void label(Canvas canvas, Offset at, double radius, double unit, [AircraftKind kind = AircraftKind.sparrow]) =>
      _paintMapPill(canvas, _labels[kind]!, at + Offset(0, radius * 1.5 + 6 * unit), unit);
}

void _paintMapPill(Canvas canvas, TextPainter text, Offset top, double unit) {
  final pill = Rect.fromCenter(
    center: top + Offset(0, text.height / 2 * unit),
    width: (text.width + 12) * unit,
    height: (text.height + 4) * unit,
  );
  canvas
    ..drawRRect(RRect.fromRectAndRadius(pill, Radius.circular(4 * unit)), Paint()..color = const Color(0xE0202830))
    ..save()
    ..translate(pill.left + 6 * unit, pill.top + 2 * unit)
    ..scale(unit);
  text.paint(canvas, Offset.zero);
  canvas.restore();
}
