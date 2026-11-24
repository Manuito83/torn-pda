import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const halloweenSky = SkyTheme(
  skyLight: [Color(0xFF2B2433), Color(0xFF4A3B52), Color(0xFF8A6E7E), Color(0xFFC9A99A)],
  skyDark: [Color(0xFF07050B), Color(0xFF120C1A), Color(0xFF21142A), Color(0xFF2E1B2E)],
  towersLight: [Color(0x52785F6E), Color(0xE0463442)],
  towersDark: [Color(0x4D462846), Color(0xEB1E1220)],
  fog: Color(0xFFEBE1F5),
  beams: Color(0xFFFFBE78),
  stillTime: 0.24,
  decor: HalloweenDecor.new,
);

const _moonRadius = 17.0;
const _craters = [(Offset(-5, -4), 3.4), (Offset(6, 3), 2.4), (Offset(-2, 7), 1.8), (Offset(4, -8), 1.4)];

// Start, end and x fraction
const _ghostVisits = [(0.2, 0.34, 0.14), (0.7, 0.84, 0.9)];

// X fraction, size and flicker offset
const _pumpkins = [(0.06, 6.0, 0.0), (0.5, 4.6, 1.7), (0.94, 6.4, 3.1)];

typedef _Bat = ({int crossings, double phase, double height, double size, bool rightward, double swing, int flaps});

List<_Bat> _bats() {
  final random = Random(1031);
  return [
    for (var i = 0; i < 7; i++)
      (
        crossings: 2 + random.nextInt(2),
        phase: random.nextDouble(),
        height: 0.1 + random.nextDouble() * 0.45,
        size: 4.6 + random.nextDouble() * 3,
        rightward: random.nextBool(),
        swing: 4 + random.nextDouble() * 10,
        flaps: 3 + random.nextInt(3),
      ),
  ];
}

class HalloweenDecor extends SkyDecor {
  final bool dark;

  HalloweenDecor(this.dark);

  final _paint = Paint();
  final _moonHalo = glowShader(const Color(0xFFFFECC8));
  final _cloudHalo = glowShader(const Color(0xFF463750));
  final _candleHalo = glowShader(const Color(0xFFFF8C28));
  final _flock = _bats();
  final _wings = Path();
  final _batBody = Path()
    ..addOval(Rect.fromCenter(center: const Offset(0, 0.05), width: 0.44, height: 0.72))
    ..addPolygon(const [Offset(-0.18, -0.25), Offset(-0.1, -0.5), Offset(-0.02, -0.28)], true)
    ..addPolygon(const [Offset(0.18, -0.25), Offset(0.1, -0.5), Offset(0.02, -0.28)], true);
  final _ghost = Path()
    ..moveTo(-6, -3)
    ..arcTo(Rect.fromCircle(center: const Offset(0, -3), radius: 6), pi, pi, false)
    ..lineTo(6, 6)
    ..quadraticBezierTo(4.5, 4, 3, 6)
    ..quadraticBezierTo(1.5, 8, 0, 6)
    ..quadraticBezierTo(-1.5, 4, -3, 6)
    ..quadraticBezierTo(-4.5, 8, -6, 6)
    ..close();
  final _ghostEyes = Path()
    ..addOval(Rect.fromCenter(center: const Offset(-2.2, -3), width: 1.8, height: 2.8))
    ..addOval(Rect.fromCenter(center: const Offset(2.2, -3), width: 1.8, height: 2.8));
  final _pumpkin = Path()
    ..addOval(Rect.fromCenter(center: const Offset(-0.45, 0), width: 1.24, height: 1.56))
    ..addOval(Rect.fromCenter(center: const Offset(0.45, 0), width: 1.24, height: 1.56))
    ..addOval(Rect.fromCenter(center: Offset.zero, width: 1.24, height: 1.56));
  final _pumpkinFace = Path()
    ..addPolygon(const [Offset(-0.42, -0.12), Offset(-0.22, -0.4), Offset(-0.06, -0.12)], true)
    ..addPolygon(const [Offset(0.06, -0.12), Offset(0.22, -0.4), Offset(0.42, -0.12)], true)
    ..addPolygon(const [
      Offset(-0.45, 0.15),
      Offset(0.45, 0.15),
      Offset(0.2, 0.42),
      Offset(0, 0.28),
      Offset(-0.2, 0.42),
    ], true);

  @override
  void back(Canvas canvas, Size size, double t, List<Rect> towers) {
    final moon = Offset(size.width * 0.83, size.height * 0.16);
    drawGlow(canvas, _paint, moon, _moonRadius * 3.2, _moonHalo, dark ? 0.22 : 0.3);
    _paint
      ..shader = null
      ..color = dark ? const Color(0xFFF2E6C8) : const Color(0xFFFBF1D6);
    canvas.drawCircle(moon, _moonRadius, _paint);
    _paint.color = const Color(0x47BEAA82);
    for (final (at, radius) in _craters) {
      canvas.drawCircle(moon + at, radius, _paint);
    }
    // Cloud drifting across the moon
    final cloudX = -60 + (t * 2 % 1) * (size.width + 120);
    drawGlow(canvas, _paint, Offset(cloudX, moon.dy + 6), 46, _cloudHalo, dark ? 0.4 : 0.5, squash: 8 / 46);
    _paint.shader = null;
  }

  @override
  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {
    final seconds = t * skyLoopSeconds;
    _paint.shader = null;
    for (final (start, end, x) in _ghostVisits) {
      final out = skyWindow(t, start, end, fade: 0.035);
      if (out <= 0) continue;
      canvas.save();
      canvas.translate(
        size.width * x + 3 * sin(seconds * 1.7),
        size.height - skylineHeight - 2 - 16 * out + 2 * sin(seconds * 3),
      );
      _paint.color = Color.fromRGBO(240, 240, 250, 0.75 * out);
      canvas.drawPath(_ghost, _paint);
      _paint.color = Color.fromRGBO(30, 20, 40, 0.85 * out);
      canvas.drawPath(_ghostEyes, _paint);
      canvas.restore();
    }
    _paint.color = dark ? const Color(0xF208060C) : const Color(0xE61E1824);
    for (final bat in _flock) {
      final progress = (bat.phase + bat.crossings * t) % 1;
      final travel = progress * (size.width + 40);
      final lift = sin(2 * pi * seconds * bat.flaps + bat.phase * 20) * 0.9;
      _wings
        ..reset()
        ..moveTo(0, -0.2)
        ..quadraticBezierTo(-0.7, -0.2 - lift, -1.6, -lift * 0.6)
        ..quadraticBezierTo(-1.2, 0.05, -1.05, 0.35)
        ..quadraticBezierTo(-0.8, 0.1, -0.5, 0.35)
        ..quadraticBezierTo(-0.35, 0.1, 0, 0.35)
        ..quadraticBezierTo(0.35, 0.1, 0.5, 0.35)
        ..quadraticBezierTo(0.8, 0.1, 1.05, 0.35)
        ..quadraticBezierTo(1.2, 0.05, 1.6, -lift * 0.6)
        ..quadraticBezierTo(0.7, -0.2 - lift, 0, -0.2)
        ..close();
      canvas.save();
      canvas.translate(
        bat.rightward ? travel - 20 : size.width + 20 - travel,
        size.height * bat.height + bat.swing * sin(2 * pi * progress * 2 + bat.phase * 9),
      );
      canvas.scale(bat.size);
      canvas.drawPath(_wings, _paint);
      canvas.drawPath(_batBody, _paint);
      canvas.restore();
    }
  }

  @override
  void front(Canvas canvas, Size size, double t) {
    final seconds = t * skyLoopSeconds;
    for (final (x, scale, offset) in _pumpkins) {
      final at = Offset(size.width * x, size.height - scale * 0.75 - 1);
      final flicker = 0.7 + 0.2 * sin(seconds * 7 + offset) + 0.1 * sin(seconds * 13 + offset * 2);
      drawGlow(canvas, _paint, at, scale * 4, _candleHalo, 0.42 * flicker);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(scale);
      _paint
        ..shader = null
        ..color = const Color(0xFFD9641C);
      canvas.drawPath(_pumpkin, _paint);
      _paint.color = const Color(0xFF3D5A24);
      canvas.drawRect(Rect.fromLTWH(-0.6 / scale, -0.95, 1.4 / scale, 0.35), _paint);
      _paint.color = Color.fromRGBO(255, 214, 90, flicker);
      canvas.drawPath(_pumpkinFace, _paint);
      canvas.restore();
    }
  }
}
