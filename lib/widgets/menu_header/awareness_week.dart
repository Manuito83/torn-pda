import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/police_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';

const awarenessWeekSky = SkyTheme(
  skyLight: [Color(0xFF3C4552), Color(0xFF626D7C), Color(0xFF97A2B0), Color(0xFFC4CCD6)],
  skyDark: [Color(0xFF070A10), Color(0xFF0E1420), Color(0xFF18202E), Color(0xFF232C3A)],
  towersLight: [Color(0x598C95A0), Color(0xDB606976)],
  towersDark: [Color(0x59384250), Color(0xEB202630)],
  beams: Color(0xFFFFFAE1),
  carLights: (policeRed, policeBlue),
  plane: true,
  stillTime: 0.3,
  decor: AwarenessWeekDecor.new,
);

// x, y as fractions of the sky
const _watchers = [(0.09, 0.2), (0.2, 0.5), (0.07, 0.66), (0.88, 0.27), (0.8, 0.55), (0.93, 0.7)];

Offset awarenessSpotlight(Size size, double t) =>
    Offset(size.width * (0.5 + 0.36 * sin(2 * pi * 2 * t)), size.height * (0.24 + 0.07 * sin(2 * pi * 3 * t + 1)));

class AwarenessWeekDecor extends SkyDecor {
  final bool dark;

  AwarenessWeekDecor(this.dark);

  final _paint = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8;
  final _spotHalo = glowShader(const Color(0xFFFFFADC));
  final _eyeHalo = glowShader(const Color(0xFFFFF0BE));
  final _lids = Path()
    ..moveTo(-13, 0)
    ..quadraticBezierTo(0, -12, 13, 0)
    ..quadraticBezierTo(0, 12, -13, 0);

  @override
  void back(Canvas canvas, Size size, double t, List<Rect> towers) {
    final spot = awarenessSpotlight(size, t);
    drawGlow(canvas, _paint, spot, 36, _spotHalo, dark ? 0.26 : 0.34, squash: 0.7);
    final ink = Color.fromRGBO(30, 34, 40, dark ? 0.5 : 0.4);
    canvas.save();
    canvas.translate(spot.dx, spot.dy);
    canvas.scale(1, 0.7);
    canvas.drawPath(_lids, _line..color = ink);
    _paint
      ..shader = null
      ..color = ink;
    canvas.drawCircle(Offset.zero, 4, _paint);
    canvas.restore();
  }

  @override
  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {
    final spot = awarenessSpotlight(size, t);
    for (var i = 0; i < _watchers.length; i++) {
      final at = Offset(size.width * _watchers[i].$1, size.height * _watchers[i].$2);
      final blinking = (t * 5 + i * 0.37) % 1 < 0.03;
      final gaze = (spot - at).direction;
      drawGlow(canvas, _paint, at, 9, _eyeHalo, 0.14);
      _paint.shader = null;
      for (final side in const [-2.4, 2.4]) {
        _paint.color = const Color(0xE6FFF6D7);
        canvas.drawOval(
          Rect.fromCenter(center: at.translate(side, 0), width: 3.8, height: blinking ? 0.3 : 2.5),
          _paint,
        );
        if (blinking) continue;
        _paint.color = const Color(0xFF12151A);
        canvas.drawCircle(at.translate(side + cos(gaze) * 0.9, sin(gaze) * 0.5), 0.75, _paint);
      }
    }
  }
}
