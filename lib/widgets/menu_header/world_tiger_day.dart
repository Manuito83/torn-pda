import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';

const worldTigerDaySky = SkyTheme(
  skyLight: [Color(0xFF4F4434), Color(0xFF7E6A4C), Color(0xFFC09A66), Color(0xFFE8C998)],
  skyDark: [Color(0xFF0B0906), Color(0xFF1A130B), Color(0xFF2C1F12), Color(0xFF3A2A16)],
  towersLight: [Color(0x52968264), Color(0xDB64543E)],
  towersDark: [Color(0x4D503C24), Color(0xEB281E12)],
  fog: Color(0xFFFFE1B4),
  beams: null,
  plane: true,
  stillTime: 0.22,
  decor: WorldTigerDayDecor.new,
);

const _fur = Color(0xFFE8892A);
const _legs = Color(0xFFC46A1C);
const _belly = Color(0xFFF6E3C8);
const _black = Color(0xFF2A1608);

const _walk = PatrolCar(crossings: 2, rightward: true, phase: 0.15, lane: 0);

// Whole cycles per loop
const _strides = 67;
const _tailSwings = 29;

Path _coatStripes() {
  final stripes = Path();
  for (var x = -8.0; x <= 7; x += 3) {
    stripes
      ..moveTo(x, -10)
      ..quadraticBezierTo(x + 1.5, -6.5, x, -4.4);
  }
  return stripes;
}

class WorldTigerDayDecor extends SkyDecor {
  final bool dark;

  WorldTigerDayDecor(this.dark);

  final _paint = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final _cornerStripes = [
    for (var i = 0; i < 4; i++)
      Path()
        ..moveTo(0, 18.0 + i * 22)
        ..quadraticBezierTo(34.0 - i * 5, 28.0 + i * 22, 46.0 - i * 7, 14.0 + i * 24),
  ];
  final _body = Path()..addOval(Rect.fromCenter(center: const Offset(0, -6), width: 20, height: 7.2));
  final _ears = Path()
    ..moveTo(8.4, -10.2)
    ..lineTo(8.9, -12.5)
    ..lineTo(10.4, -10.9)
    ..close()
    ..moveTo(11.2, -11)
    ..lineTo(12.5, -12.7)
    ..lineTo(12.9, -10.3)
    ..close();
  final _coat = _coatStripes();
  final _tail = Path();

  @override
  void back(Canvas canvas, Size size, double t, List<Rect> towers) {
    _line.color = Color.fromRGBO(10, 6, 2, dark ? 0.35 : 0.16);
    for (final mirrored in const [false, true]) {
      canvas.save();
      if (mirrored) {
        canvas.translate(size.width, 0);
        canvas.scale(-1, 1);
      }
      for (var i = 0; i < 4; i++) {
        _line.strokeWidth = 5.0 - i;
        canvas.drawPath(_cornerStripes[i], _line);
      }
      canvas.restore();
    }
  }

  @override
  void front(Canvas canvas, Size size, double t) {
    final across = patrolCarX(_walk, t);
    if (across == null) return;
    final x = size.width * across;
    final ground = size.height - 1.5;

    // Paw prints fade behind it
    for (var k = 0; k * 7 < size.width; k++) {
      final at = k * 7.0;
      final behind = x - at;
      if (behind < 10 || behind > 120) continue;
      final alpha = (1 - behind / 120) * (dark ? 0.6 : 0.5);
      final y = ground - 1.5 + (k.isOdd ? -1.4 : 1.4);
      _paint.color = dark ? Color.fromRGBO(240, 200, 150, alpha) : Color.fromRGBO(60, 40, 20, alpha);
      canvas.drawOval(Rect.fromCenter(center: Offset(at, y), width: 2.2, height: 1.7), _paint);
      for (final toe in const [-0.9, 0.0, 0.9]) {
        canvas.drawCircle(Offset(at + 1.5, y + toe), 0.38, _paint);
      }
    }

    canvas.save();
    canvas.translate(x, ground);
    final gait = 2 * pi * _strides * t;
    _line
      ..color = _legs
      ..strokeWidth = 1.6;
    for (final (leg, offset) in const [(-6.5, 0.0), (-4.5, pi), (5.0, pi), (7.0, 0.0)]) {
      canvas.drawLine(Offset(leg, -4), Offset(leg + 1.6 * sin(gait + offset), 0), _line);
    }
    final swing = sin(2 * pi * _tailSwings * t);
    _tail
      ..reset()
      ..moveTo(-9, -6.5)
      ..quadraticBezierTo(-14, -6 + 2 * swing, -15, -10 + 1.5 * swing);
    _line.strokeWidth = 1.1;
    canvas.drawPath(_tail, _line);

    _paint.color = _fur;
    canvas.drawPath(_body, _paint);
    canvas.drawCircle(const Offset(10.5, -8), 3.2, _paint);
    canvas.drawPath(_ears, _paint);
    _paint.color = _belly;
    canvas.drawOval(Rect.fromCenter(center: const Offset(12.6, -7), width: 3.2, height: 2.4), _paint);
    canvas.drawOval(Rect.fromCenter(center: const Offset(1, -3.6), width: 14, height: 2.2), _paint);

    canvas.save();
    canvas.clipPath(_body);
    _line
      ..color = _black
      ..strokeWidth = 0.9;
    canvas.drawPath(_coat, _line);
    canvas.restore();

    _paint.color = _black;
    canvas.drawCircle(const Offset(11.8, -8.8), 0.5, _paint);
    canvas.restore();
  }
}
