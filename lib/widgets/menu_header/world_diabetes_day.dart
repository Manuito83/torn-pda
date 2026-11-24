import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const worldDiabetesDaySky = SkyTheme(
  skyLight: [Color(0xFF3E4C66), Color(0xFF62769A), Color(0xFF9CB0D0), Color(0xFFCED9EA)],
  skyDark: [Color(0xFF060A12), Color(0xFF0C1424), Color(0xFF152038), Color(0xFF1E2B48)],
  towersLight: [Color(0x547D8CAA), Color(0xDB505E7C)],
  towersDark: [Color(0x542C3C64), Color(0xEB161E36)],
  fog: Color(0xFFE1EBFF),
  beams: null,
  carLights: (Color(0xFF5AA0FF), Color(0xFFFFFFFF)),
  steadyCarLights: true,
  plane: true,
  stillTime: 0.25,
  decor: WorldDiabetesDayDecor.new,
);

const _ringRadius = 13.0;
const _wrappers = [Color(0xFFFF6384), Color(0xFF5AB4FF), Color(0xFFFFCD46), Color(0xFF96E68C), Color(0xFFC896FF)];

typedef _Candy = ({double x, int loops, double phase, double size, double tilt, int spins, double sway, Color color});

List<_Candy> _candies() {
  final random = Random(1113);
  return [
    for (var i = 0; i < 13; i++)
      (
        x: random.nextDouble(),
        loops: 2 + random.nextInt(2),
        phase: random.nextDouble(),
        size: 2.4 + random.nextDouble() * 1.4,
        tilt: random.nextDouble() * 2 * pi,
        spins: (random.nextBool() ? 1 : -1) * (1 + random.nextInt(2)),
        sway: random.nextDouble() * 2 * pi,
        color: _wrappers[random.nextInt(_wrappers.length)],
      ),
  ];
}

// Diagonal bands kept inside the sweet
Path _candyStripes() {
  final bands = Path();
  const half = 0.099;
  for (var i = -2; i <= 2; i++) {
    final x = i * 0.6;
    bands.addPolygon([
      Offset(x - 1 + half, -1 - half),
      Offset(x + 1 + half, 1 - half),
      Offset(x + 1 - half, 1 + half),
      Offset(x - 1 - half, -1 + half),
    ], true);
  }
  final sweet = Path()..addOval(Rect.fromCenter(center: Offset.zero, width: 2, height: 1.44));
  return Path.combine(PathOperation.intersect, bands, sweet);
}

class WorldDiabetesDayDecor extends SkyDecor {
  final bool dark;

  WorldDiabetesDayDecor(this.dark);

  final _paint = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.4;
  final _ringHalo = glowShader(const Color(0xFF468CFF));
  final _sweets = _candies();
  final _stripes = _candyStripes();
  final _candy = Path()
    ..addPolygon(const [Offset(-0.9, 0), Offset(-1.8, -0.7), Offset(-1.8, 0.7)], true)
    ..addPolygon(const [Offset(0.9, 0), Offset(1.8, -0.7), Offset(1.8, 0.7)], true)
    ..addOval(Rect.fromCenter(center: Offset.zero, width: 2, height: 1.44));

  @override
  void back(Canvas canvas, Size size, double t, List<Rect> towers) {
    final at = Offset(size.width * 0.84, size.height * 0.17);
    final pulse = 0.85 + 0.15 * sin(2 * pi * 3 * t);
    drawGlow(canvas, _paint, at, _ringRadius * 2.6, _ringHalo, (dark ? 0.22 : 0.28) * pulse);
    _paint.shader = null;
    _line.color = Color.fromRGBO(80, 150, 255, 0.85 * pulse);
    canvas.drawCircle(at, _ringRadius, _line);
  }

  @override
  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {
    for (final sweet in _sweets) {
      final drift = fallingAt(
        size,
        t,
        x: sweet.x,
        loops: sweet.loops,
        phase: sweet.phase,
        sway: sweet.sway,
        floor: size.height - skylineHeight,
      );
      final alpha = skyFade(drift.progress, 0.1, 0.1) * (dark ? 0.85 : 0.95);
      canvas.save();
      canvas.translate(drift.at.dx, drift.at.dy);
      canvas.rotate(sweet.tilt + sweet.spins * 2 * pi * drift.progress);
      canvas.scale(sweet.size);
      _paint.color = sweet.color.withValues(alpha: alpha);
      canvas.drawPath(_candy, _paint);
      _paint.color = Color.fromRGBO(255, 255, 255, alpha * 0.75);
      canvas.drawPath(_stripes, _paint);
      canvas.restore();
    }
  }
}
