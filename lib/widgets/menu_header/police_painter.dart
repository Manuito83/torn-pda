import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';

const policeRed = Color(0xFFFF463C);
const policeBlue = Color(0xFF4678FF);

const _haloRadius = 44.0;
const _scale = 1.25;

// Lights and SWAT helicopter
class PolicePainter {
  final Color hull;

  PolicePainter({required this.hull});

  final _paint = Paint();
  final _redHalo = glowShader(policeRed);
  final _blueHalo = glowShader(policeBlue);
  final _whiteHalo = glowShader(const Color(0xFFFFFFFF));
  final _beamShader = ui.Gradient.linear(Offset.zero, const Offset(0, 1), const [Color(0xFFFFFFFF), Color(0x00FFFFFF)]);
  final _beam = Path()
    ..moveTo(-0.01, 0)
    ..lineTo(-0.2, 1)
    ..lineTo(0.2, 1)
    ..lineTo(0.01, 0)
    ..close();
  final _tail = Path()
    ..moveTo(-6, -2.4)
    ..lineTo(-17, -3)
    ..lineTo(-18.5, -7)
    ..lineTo(-16, -7)
    ..lineTo(-14.5, -3.6)
    ..lineTo(-6, -0.6)
    ..close();

  // No roof, no helicopter
  void paint(Canvas canvas, Size size, double t, double lightsY, Rect? roof) {
    final envelope = policeEnvelope(t);
    final beat = policeBeat(t);
    for (final (x, side) in const [(0.3, 1.0), (0.52, -1.0), (0.72, 1.0)]) {
      final phase = beat * side;
      final red = Offset(size.width * x - 10, lightsY);
      final blue = Offset(size.width * x + 12, lightsY);
      drawGlow(canvas, _paint, red, _haloRadius, _redHalo, 0.26 * max(0.0, phase) * envelope);
      drawGlow(canvas, _paint, blue, _haloRadius, _blueHalo, 0.26 * max(0.0, -phase) * envelope);
    }
    final scene = helicopterAt(t);
    if (scene != null && roof != null) _paintHelicopter(canvas, size, t, scene, roof);
  }

  void _paintHelicopter(Canvas canvas, Size size, double t, HelicopterScene scene, Rect roof) {
    const ropeLength = 30.0;
    final seconds = t * skyLoopSeconds;
    final fromEdge = scene.fromLeft ? -30.0 : size.width + 30;
    final x = fromEdge + (roof.center.dx - fromEdge) * scene.arrival;
    final hoverY = max(24.0, roof.top - ropeLength - 4);
    final y = hoverY - 14 * (1 - scene.arrival);
    final sign = scene.fromLeft != scene.leaving ? 1.0 : -1.0;

    _paintSpot(canvas, scene, Offset(x + 3 * sign * _scale, y + 3.5 * _scale), roof);

    canvas.save();
    canvas.translate(x, y);
    canvas.scale(sign * _scale, _scale);
    canvas.rotate(0.12 * (1 - scene.arrival));
    _paint
      ..shader = null
      ..color = hull.withValues(alpha: 0.92);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 16, height: 6.4), const Radius.circular(3.2)),
      _paint,
    );
    canvas.drawPath(_tail, _paint);
    canvas.drawRect(const Rect.fromLTWH(-1, -4.6, 2, 2), _paint);
    _paint.color = const Color(0x99C3CAD2);
    canvas.drawOval(Rect.fromCenter(center: const Offset(4, -0.6), width: 5, height: 3), _paint);

    final blade = 11 + 3 * sin(2 * pi * scene.rotor);
    _paint
      ..color = hull.withValues(alpha: 0.7)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(-blade, -4.8), Offset(blade, -4.8), _paint);
    canvas.drawLine(const Offset(-5, 4.6), const Offset(6, 4.6), _paint);
    canvas.drawLine(const Offset(-3, 3), const Offset(-3, 4.6), _paint);
    canvas.drawLine(const Offset(3, 3), const Offset(3, 4.6), _paint);
    _paint.style = PaintingStyle.fill;

    final blink = seconds % 1.2 < 0.18;
    _paint.color = Color.fromRGBO(255, 90, 74, blink ? 1 : 0.4);
    canvas.drawCircle(const Offset(-17.6, -6.4), 0.9, _paint);
    final beat = policeBeat(t);
    final strobe = beat >= 0 ? policeRed : policeBlue;
    _paint.color = strobe.withValues(alpha: 0.5 + 0.5 * beat.abs());
    canvas.drawCircle(const Offset(0, 3.4), 0.9, _paint);
    canvas.restore();

    _paintRopes(canvas, scene, Offset(x, y + 4.6 * _scale), seconds, roof.top - y - 4.6 * _scale);
  }

  void _paintSpot(Canvas canvas, HelicopterScene scene, Offset origin, Rect roof) {
    if (scene.spotlight <= 0.002) return;
    final length = max(36.0, roof.top - origin.dy + 10);
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.rotate(scene.spotAngle);
    canvas.scale(length);
    canvas.drawPath(
      _beam,
      _paint
        ..shader = _beamShader
        ..color = Color.fromRGBO(255, 255, 255, 0.34 * scene.spotlight),
    );
    canvas.restore();
    final onRoof = scene.ropes * scene.spotlight;
    drawGlow(canvas, _paint, Offset(roof.center.dx, roof.top), 26, _whiteHalo, 0.26 * onRoof);
  }

  void _paintRopes(Canvas canvas, HelicopterScene scene, Offset belly, double seconds, double reach) {
    if (scene.ropes <= 0.002) return;
    final sway = 1.6 * sin(2 * pi * seconds / 2);
    final ropeLength = max(12.0, reach);
    _paint
      ..shader = null
      ..color = const Color(0xCC464C54)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;
    for (final side in const [-1.0, 1.0]) {
      final top = belly + Offset(side * 4 * _scale, 0);
      canvas.drawLine(top, top + Offset(sway * scene.ropes, ropeLength * scene.ropes), _paint);
    }
    _paint.style = PaintingStyle.fill;
    for (var i = 0; i < scene.descent.length; i++) {
      final progress = scene.descent[i];
      final alpha = skyFade(progress, 0.1, 0.15);
      if (alpha <= 0.002) continue;
      final side = i.isEven ? -1.0 : 1.0;
      final at = belly + Offset(side * 4 * _scale + sway * progress, ropeLength * progress + 2);
      _paint.color = Color.fromRGBO(24, 28, 33, alpha);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: at, width: 2.8, height: 5.6), const Radius.circular(1.2)),
        _paint,
      );
      canvas.drawCircle(at + const Offset(0, -4.3), 1.5, _paint);
    }
  }
}
