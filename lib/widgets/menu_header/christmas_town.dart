import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const christmasTownSky = SkyTheme(
  skyLight: [Color(0xFF3A4452), Color(0xFF5E6B7C), Color(0xFF9BA7B5), Color(0xFFD3DAE2)],
  skyDark: [Color(0xFF060A12), Color(0xFF0D1420), Color(0xFF18212F), Color(0xFF222C3B)],
  towersLight: [Color(0x598C96A5), Color(0xE05C6674)],
  towersDark: [Color(0x59323E50), Color(0xEB1A202A)],
  fog: Color(0xFFF5FAFF),
  beams: Color(0xFFFFECC8),
  carLights: (Color(0xFFFF5046), Color(0xFF5AD278)),
  steadyCarLights: true,
  snowcap: true,
  stillTime: 0.16,
  decor: ChristmasTownDecor.new,
);

const _windows = [Color(0xFFFFD68C), Color(0xFFFFECBE), Color(0xFFFFC478)];
const _bulbs = [Color(0xFFFF4646), Color(0xFF5ADC78), Color(0xFFFFD25A), Color(0xFF6EAAFF)];

typedef _Flake = ({double x, int loops, double phase, double size, double sway, double alpha});

List<_Flake> _snow(int count, int seed, {required int loops, required double size, required double alpha}) {
  final random = Random(seed);
  return [
    for (var i = 0; i < count; i++)
      (
        x: random.nextDouble(),
        loops: loops + random.nextInt(3),
        phase: random.nextDouble(),
        size: size * (1 + random.nextDouble()),
        sway: random.nextDouble() * 2 * pi,
        alpha: alpha + random.nextDouble() * 0.35,
      ),
  ];
}

class ChristmasTownDecor extends SkyDecor {
  final bool dark;

  ChristmasTownDecor(this.dark);

  final _paint = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.6;
  final _farSnow = _snow(42, 1219, loops: 3, size: 0.7, alpha: 0.45);
  final _nearSnow = _snow(26, 1224, loops: 5, size: 1.2, alpha: 0.6);
  final _bulbHalos = [for (final color in _bulbs) glowShader(color)];
  final _noseHalo = glowShader(const Color(0xFFFF3C32));
  final _sled = Path()
    ..moveTo(-14, -4)
    ..lineTo(-4, -4)
    ..lineTo(-2, 0)
    ..lineTo(-13, 0)
    ..close();
  final _runner = Path()
    ..moveTo(-16, 1.6)
    ..lineTo(-1, 1.6)
    ..quadraticBezierTo(1.5, 1.6, 1, -0.6);

  void _paintSnow(Canvas canvas, Size size, double t, List<_Flake> flakes, double strength) {
    for (final flake in flakes) {
      final fall = (flake.phase + flake.loops * t) % 1;
      final x = flake.x * size.width + 8 * sin(2 * pi * fall * 2 + flake.sway);
      _paint.color = Color.fromRGBO(255, 255, 255, flake.alpha * strength);
      canvas.drawCircle(Offset(x, -10 + fall * (size.height + 10)), flake.size, _paint);
    }
  }

  @override
  void back(Canvas canvas, Size size, double t, List<Rect> towers) =>
      _paintSnow(canvas, size, t, _farSnow, dark ? 0.7 : 0.8);

  @override
  void front(Canvas canvas, Size size, double t) => _paintSnow(canvas, size, t, _nearSnow, dark ? 0.8 : 0.9);

  final _windowsLit = TowerWindows(0.38);

  @override
  void afterTowers(Canvas canvas, Size size, double t, List<Rect> towers) {
    final seconds = t * skyLoopSeconds;
    final lit = _windowsLit.of(size, towers);
    for (var i = 0; i < towers.length; i++) {
      final tower = towers[i];
      for (final (at, v) in lit[i]) {
        final twinkle = 0.55 + 0.45 * sin(seconds * (0.4 + v) + v * 50);
        _paint.color = _windows[(v * 7.9).floor() % 3].withValues(alpha: (dark ? 0.8 : 0.6) * twinkle);
        canvas.drawRect(Rect.fromLTWH(tower.left + at.dx, tower.top + at.dy, 1.6, 1.8), _paint);
      }
      // Garland along the roof
      var bulb = 0;
      for (var x = tower.left + 1.5; x < tower.right; x += 3.2, bulb++) {
        final on = ((seconds * 2).floor() + bulb) % 4 != 0;
        final at = Offset(x, tower.top + 0.6 + sin((x - tower.left) / tower.width * pi) * 1.4);
        if (on) drawGlow(canvas, _paint, at, 3.4, _bulbHalos[bulb % 4], dark ? 0.6 : 0.4);
        _paint
          ..shader = null
          ..color = _bulbs[bulb % 4].withValues(alpha: on ? 1 : 0.35);
        canvas.drawCircle(at, 0.75, _paint);
      }
    }
  }

  // Two sleigh passes per loop
  @override
  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {
    final seconds = t * skyLoopSeconds;
    for (final (start, end, rightward, height) in const [(0.06, 0.3, true, 0.2), (0.55, 0.79, false, 0.3)]) {
      final fade = skyWindow(t, start, end);
      if (fade <= 0) continue;
      final progress = (t - start) / (end - start);
      final travel = progress * (size.width + 140);
      canvas.save();
      canvas.translate(
        rightward ? travel - 70 : size.width + 70 - travel,
        size.height * height + 6 * sin(progress * pi * 3) - 8 * progress,
      );
      if (!rightward) canvas.scale(-1, 1);
      final ink = dark ? Color.fromRGBO(225, 232, 242, 0.8 * fade) : Color.fromRGBO(38, 44, 52, 0.85 * fade);
      _paint.color = ink;
      _line.color = ink;
      canvas.drawPath(_sled, _paint);
      canvas.drawPath(_runner, _line);
      canvas.drawCircle(const Offset(-10, -5.6), 1.8, _paint);
      canvas.drawLine(const Offset(-2, -1), const Offset(30, -1), _line);
      for (var i = 0; i < 4; i++) {
        final x = 6.0 + i * 7;
        final leg = sin(seconds * 10 + i) * 1.2;
        canvas.drawOval(Rect.fromCenter(center: Offset(x, -2), width: 5.2, height: 2.4), _paint);
        canvas.drawLine(Offset(x + 2, -2.6), Offset(x + 3.2, -5), _line);
        canvas.drawCircle(Offset(x + 3.6, -5.3), 0.9, _paint);
        canvas.drawLine(Offset(x + 3.2, -6), Offset(x + 2.6, -7.8), _line);
        canvas.drawLine(Offset(x + 3.9, -6), Offset(x + 4.6, -7.8), _line);
        canvas.drawLine(Offset(x - 1.6, -1.2), Offset(x - 1.6 - leg, 1), _line);
        canvas.drawLine(Offset(x + 1.6, -1.2), Offset(x + 1.6 + leg, 1), _line);
      }
      final nose = 0.7 + 0.3 * sin(seconds * 6);
      drawGlow(canvas, _paint, const Offset(31.2, -5.2), 6, _noseHalo, 0.6 * nose * fade);
      _paint
        ..shader = null
        ..color = Color.fromRGBO(255, 70, 60, fade);
      canvas.drawCircle(const Offset(30.8, -5.2), 0.8, _paint);
      // Glitter trail
      for (var i = 1; i < 9; i++) {
        final alpha = (1 - i / 9) * fade * (0.5 + 0.5 * sin(seconds * 8 + i));
        _paint.color = Color.fromRGBO(255, 236, 170, alpha);
        canvas.drawCircle(Offset(-16.0 - i * 4, 0.5 + sin(i + seconds * 3) * 1.5 + i * 0.6), 0.7, _paint);
      }
      canvas.restore();
    }
  }
}
