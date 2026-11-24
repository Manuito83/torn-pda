import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';

const museumDaySky = SkyTheme(
  skyLight: [Color(0xFF4C463E), Color(0xFF76695A), Color(0xFFB4A28A), Color(0xFFDCCDB6)],
  skyDark: [Color(0xFF0A0908), Color(0xFF16120E), Color(0xFF241D16), Color(0xFF30271D)],
  towersLight: [Color(0x52968C78), Color(0xDB645A4C)],
  towersDark: [Color(0x4D504232), Color(0xEB282018)],
  fog: Color(0xFFFFF0D7),
  beams: Color(0xFFFFE0AA),
  plane: true,
  stillTime: 0.17,
  decor: MuseumDayDecor.new,
);

const _lampLight = Color(0xFFFFECBE);
const _lampReach = 52.0;

class MuseumDayDecor extends SkyDecor {
  final bool dark;

  MuseumDayDecor(this.dark);

  final _paint = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.6
    ..color = const Color.fromRGBO(220, 235, 245, 0.55);
  final _glass = RRect.fromRectAndRadius(const Rect.fromLTWH(-8, -26, 16, 17), const Radius.circular(1));
  final _caseHalo = glowShader(const Color(0xFFFFDC96));
  final _lampFade = ui.Gradient.linear(Offset.zero, const Offset(0, _lampReach), [
    _lampLight,
    _lampLight.withValues(alpha: 0),
  ]);
  final _cone = Path()
    ..moveTo(-1.5, 0)
    ..lineTo(-11, _lampReach)
    ..lineTo(11, _lampReach)
    ..lineTo(1.5, 0)
    ..close();
  final _vase = Path()
    ..moveTo(-2, -10)
    ..quadraticBezierTo(-5, -14, -2.6, -18)
    ..lineTo(-1.4, -21)
    ..lineTo(1.4, -21)
    ..lineTo(2.6, -18)
    ..quadraticBezierTo(5, -14, 2, -10)
    ..close();
  final _shine = Path()
    ..moveTo(0, -26)
    ..lineTo(3, -26)
    ..lineTo(-5, -9)
    ..lineTo(-8, -9)
    ..close();

  @override
  void front(Canvas canvas, Size size, double t) {
    canvas.save();
    canvas.translate(size.width * 0.5, size.height - 1);
    for (final (x, phase) in const [(-46.0, 0.0), (46.0, 2.0)]) {
      final alpha = 0.16 + 0.04 * sin(2 * pi * 8 * t + phase);
      canvas.save();
      canvas.translate(x, -44);
      canvas.rotate(atan2(30, -x) - pi / 2);
      _paint
        ..shader = _lampFade
        ..color = Color.fromRGBO(255, 255, 255, alpha * 1.6);
      canvas.drawPath(_cone, _paint);
      canvas.restore();
      _paint
        ..shader = null
        ..color = const Color(0xFF2C2A28);
      canvas.drawCircle(Offset(x, -44), 2, _paint);
    }
    drawGlow(canvas, _paint, const Offset(0, -12), 26, _caseHalo, 0.3);
    _paint
      ..shader = null
      ..color = dark ? const Color(0xFF3B3631) : const Color(0xFF5A5148);
    canvas.drawRect(const Rect.fromLTWH(-9, -8, 18, 8), _paint);
    _paint.color = dark ? const Color(0xFF4A443D) : const Color(0xFF6D6257);
    canvas.drawRect(const Rect.fromLTWH(-10.5, -9, 21, 1.6), _paint);
    _paint.color = const Color(0xFFE3B45A);
    canvas.drawPath(_vase, _paint);

    canvas.save();
    canvas.clipRRect(_glass);
    _paint.color = const Color.fromRGBO(200, 225, 240, 0.12);
    canvas.drawRRect(_glass, _paint);
    // Six sweeps of shine per loop
    canvas.translate(-20 + 40 * (t * 6 % 1), 0);
    _paint.color = const Color.fromRGBO(255, 255, 255, 0.28);
    canvas.drawPath(_shine, _paint);
    canvas.restore();
    canvas.drawRRect(_glass, _line);
    canvas.restore();
  }
}
