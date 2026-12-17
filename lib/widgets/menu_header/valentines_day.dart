import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const valentinesDaySky = SkyTheme(
  skyLight: [Color(0xFF4A3A4A), Color(0xFF77606F), Color(0xFFB595A4), Color(0xFFE2C9D2)],
  skyDark: [Color(0xFF120A10), Color(0xFF20121C), Color(0xFF33202D), Color(0xFF42293A)],
  towersLight: [Color(0x52A08291), Color(0xD96E5462)],
  towersDark: [Color(0x4D5A3246), Color(0xE62E1A26)],
  fog: Color(0xFFFFE4EC),
  beams: Color(0xFFFFAAC3),
  carLights: (Color(0xFFFF6B8B), Color(0xFFFFBECD)),
  steadyCarLights: true,
  plane: true,
  stillTime: 0.12,
  decor: ValentinesDayDecor.new,
);

const _pinks = [Color(0xFFFF6B8B), Color(0xFFFF8FAB), Color(0xFFE84A6F), Color(0xFFFFBECD)];

// Start, then where in the sky
const _bursts = [(0.18, 0.2, 0.28), (0.68, 0.8, 0.24)];
const _burstLength = 0.09;
const _burstDots = 28;

typedef _Heart = ({double x, int loops, double phase, double size, Color color, double sway});

List<_Heart> _hearts() {
  final random = Random(214);
  return [
    for (var i = 0; i < 15; i++)
      (
        x: random.nextDouble(),
        loops: 3 + random.nextInt(3),
        phase: random.nextDouble(),
        size: 3.2 + random.nextDouble() * 4.5,
        color: _pinks[random.nextInt(4)],
        sway: random.nextDouble() * 2 * pi,
      ),
  ];
}

// Heart curve, about 16 wide each side
List<Offset> _heartOutline() => [
  for (var i = 0; i < _burstDots; i++)
    Offset(
      16 * pow(sin(i / _burstDots * 2 * pi), 3).toDouble(),
      -(13 * cos(i / _burstDots * 2 * pi) -
          5 * cos(2 * i / _burstDots * 2 * pi) -
          2 * cos(3 * i / _burstDots * 2 * pi) -
          cos(4 * i / _burstDots * 2 * pi)),
    ),
];

class ValentinesDayDecor extends SkyDecor {
  final bool dark;

  ValentinesDayDecor(this.dark);

  final _paint = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.6;
  final _floating = _hearts();
  final _outline = _heartOutline();
  final _burstHalo = glowShader(const Color(0xFFFF7896));
  final _heart = Path()
    ..moveTo(0, 0.55)
    ..cubicTo(-1.05, -0.1, -0.55, -0.95, 0, -0.4)
    ..cubicTo(0.55, -0.95, 1.05, -0.1, 0, 0.55)
    ..close();

  void _paintHeart(Canvas canvas, Offset at, double size, double turn, Color color) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(turn);
    canvas.scale(size);
    canvas.drawPath(_heart, _paint..color = color);
    canvas.restore();
  }

  @override
  void banner(Canvas canvas, double fade, double t) {
    canvas.drawLine(
      const Offset(-9, 0),
      const Offset(-20, 1.5),
      _line..color = Color.fromRGBO(120, 90, 100, 0.6 * fade),
    );
    _paint.shader = null;
    final bob = sin(t * skyLoopSeconds * 5) * 0.8;
    _paintHeart(canvas, Offset(-25, 2 + bob), 5, 0, Color.fromRGBO(232, 74, 111, 0.9 * fade));
  }

  @override
  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {
    _paint.shader = null;
    for (final heart in _floating) {
      final drift = risingAt(size, t, x: heart.x, loops: heart.loops, phase: heart.phase, sway: heart.sway);
      final rise = drift.progress;
      final alpha = skyFade(rise, 0.12, 0.3) * (dark ? 0.7 : 0.62);
      final tilt = 0.25 * sin(2 * pi * rise * 3 + heart.sway);
      _paintHeart(canvas, drift.at, heart.size, tilt, heart.color.withValues(alpha: alpha));
    }
    for (final (start, x, y) in _bursts) {
      final progress = (t - start) / _burstLength;
      if (progress <= 0 || progress >= 1) continue;
      final spread = skyEase(min(1.0, progress / 0.45));
      final alpha = 1 - skyRamp(progress, 0.45, 1);
      final center = Offset(size.width * x, size.height * y + 6 * progress);
      drawGlow(canvas, _paint, center, 28 * spread, _burstHalo, 0.25 * alpha);
      _paint.shader = null;
      for (var i = 0; i < _burstDots; i++) {
        _paint.color = Color.fromRGBO(255, 150 + (i % 3) * 30, 180 + (i % 2) * 40, alpha);
        canvas.drawCircle(center + _outline[i] * (1.15 * spread) + Offset(0, 4 * progress * progress), 1.1, _paint);
      }
    }
  }
}
