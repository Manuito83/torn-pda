import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const weekendRoadTripSky = SkyTheme(
  skyLight: [Color(0xFF4A3A48), Color(0xFF7A5C60), Color(0xFFC08A70), Color(0xFFE9C49A)],
  skyDark: [Color(0xFF0B0910), Color(0xFF1A1220), Color(0xFF2E1C26), Color(0xFF3E2628)],
  towersLight: [Color(0x52967878), Color(0xDB644E50)],
  towersDark: [Color(0x4D50323C), Color(0xEB281A20)],
  fog: Color(0xFFFFE6D2),
  beams: Color(0xFFFFDCB4),
  plane: true,
  stillTime: 0.277,
  decor: WeekendRoadTripDecor.new,
);

const _racers = [
  (PatrolCar(crossings: 9, rightward: true, phase: 0.05, lane: 0), Color(0xFFE63946)),
  (PatrolCar(crossings: 7, rightward: false, phase: 0.4, lane: 1), Color(0xFFFFC400)),
  (PatrolCar(crossings: 11, rightward: true, phase: 0.75, lane: 0), Color(0xFF4287F5)),
];

const _flagColumns = 8;
const _flagRows = 5;
const _flagSquare = 4.0;

class WeekendRoadTripDecor extends SkyDecor {
  final bool dark;

  WeekendRoadTripDecor(this.dark);

  final _paint = Paint();
  final _line = Paint()..style = PaintingStyle.stroke;
  final _headlightHalo = glowShader(const Color(0xFFFFF0C8));
  final _body = Path()
    ..moveTo(-9, 0)
    ..lineTo(-9, -3.4)
    ..lineTo(-7, -3.4)
    ..lineTo(-3, -4.6)
    ..lineTo(2, -4.6)
    ..lineTo(9, -1.8)
    ..lineTo(9, 0)
    ..close()
    ..addRect(const Rect.fromLTWH(-10, -5.2, 3, 1));
  final _glassAndWheels = Path()
    ..moveTo(-2, -4.4)
    ..lineTo(1.6, -4.4)
    ..lineTo(3.4, -3.3)
    ..lineTo(-2, -3.3)
    ..close()
    ..addOval(Rect.fromCircle(center: const Offset(-5.5, 0), radius: 1.8))
    ..addOval(Rect.fromCircle(center: const Offset(5.5, 0), radius: 1.8));

  @override
  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {
    const pole = 16.0;
    const top = 34.0;
    final flutter = 2 * pi * 38 * t;
    _line
      ..color = dark ? const Color(0xFF9AA3AE) : const Color(0xFF3A414A)
      ..strokeWidth = 1.4;
    canvas.drawLine(Offset(pole, size.height - skylineHeight), const Offset(pole, top - 2), _line);
    for (var column = 0; column < _flagColumns; column++) {
      final wave = sin(flutter - column * 0.8) * (0.4 + column * 0.45);
      final fold = 0.82 + 0.18 * cos(flutter - column * 0.8);
      for (var row = 0; row < _flagRows; row++) {
        _paint.color = (column + row).isOdd
            ? Color.fromRGBO(18, 20, 24, 0.9 * fold)
            : Color.fromRGBO(242, 244, 247, 0.92 * fold);
        canvas.drawRect(
          Rect.fromLTWH(
            pole + 0.7 + column * _flagSquare,
            top + row * _flagSquare + wave,
            _flagSquare + 0.25,
            _flagSquare + 0.25,
          ),
          _paint,
        );
      }
    }
  }

  @override
  void front(Canvas canvas, Size size, double t) {
    _line.strokeWidth = 0.8;
    for (final (route, color) in _racers) {
      final across = patrolCarX(route, t);
      if (across == null) continue;
      final x = size.width * across;
      final y = size.height - 2.5 - 3 * route.lane;
      final heading = route.rightward ? 1.0 : -1.0;
      for (var i = 1; i <= 4; i++) {
        _line.color = color.withValues(alpha: 0.35 - i * 0.07);
        final streak = y - 2 + i * 0.6;
        canvas.drawLine(Offset(x - heading * (10 + i * 5), streak), Offset(x - heading * (18 + i * 7), streak), _line);
      }
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(heading, 1);
      _paint
        ..shader = null
        ..color = color;
      canvas.drawPath(_body, _paint);
      canvas.drawPath(_glassAndWheels, _paint..color = const Color(0xE614181E));
      canvas.restore();
      drawGlow(canvas, _paint, Offset(x + heading * 9, y - 1.5), 14, _headlightHalo, 0.4, squash: 0.35);
    }
    _paint.shader = null;
  }
}
