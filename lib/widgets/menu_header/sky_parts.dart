import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';

const skylineHeight = 30.0;

Color skyInk(bool dark) => dark ? const Color(0xFF96A0AC) : const Color(0xFF2E343B);

// Progress and position of a particle
typedef Drift = ({double progress, Offset at});

// Floats up from the skyline to top
Drift risingAt(
  Size size,
  double t, {
  required double x,
  required int loops,
  required double phase,
  double sway = 0,
  double top = -12,
}) {
  final progress = (phase + loops * t) % 1;
  final start = size.height - skylineHeight + 6;
  return (
    progress: progress,
    at: Offset(x * size.width + 6 * sin(2 * pi * progress * 2 + sway), start - progress * (start - top)),
  );
}

// Falls from above the sky to floor
Drift fallingAt(
  Size size,
  double t, {
  required double x,
  required int loops,
  required double phase,
  double sway = 0,
  required double floor,
}) {
  final progress = (phase + loops * t) % 1;
  return (
    progress: progress,
    at: Offset(x * size.width + 8 * sin(2 * pi * progress * 2 + sway), -10 + progress * (floor + 10)),
  );
}

Rect? towerNear(List<Rect> towers, double x) {
  Rect? near;
  for (final tower in towers) {
    if (near == null || (tower.center.dx - x).abs() < (near.center.dx - x).abs()) near = tower;
  }
  return near;
}

// Unit plus sign, scale it
Path crossPath() => Path()
  ..addRect(const Rect.fromLTRB(-0.34, -1, 0.34, 1))
  ..addRect(const Rect.fromLTRB(-1, -0.34, 1, 0.34));

// Which windows are lit, kept per size
class TowerWindows {
  // Lit fraction, 0 to 1
  final double share;

  TowerWindows(this.share);

  final _lit = <List<(Offset, double)>>[];
  Size? _size;

  // Per tower: window offset and seed
  List<List<(Offset, double)>> of(Size size, List<Rect> towers) {
    if (size == _size && _lit.length == towers.length) return _lit;
    _size = size;
    _lit.clear();
    for (var i = 0; i < towers.length; i++) {
      final tower = towers[i];
      final random = Random(i);
      final lit = <(Offset, double)>[];
      for (var y = 4.0; tower.top + y < size.height - skylineHeight; y += 5) {
        for (var x = 2.0; x < tower.width - 2; x += 4) {
          final v = random.nextDouble();
          if (v <= share) lit.add((Offset(x, y), v));
        }
      }
      _lit.add(lit);
    }
    return _lit;
  }

  // Steady windows, a few flicker
  void paint(Canvas canvas, Paint paint, Size size, List<Rect> towers, double t, List<Color> colors, double alpha) {
    final seconds = t * skyLoopSeconds;
    final lit = of(size, towers);
    for (var i = 0; i < towers.length; i++) {
      final tower = towers[i];
      for (final (at, v) in lit[i]) {
        final dimmed = v < share * 0.06 && sin(seconds * 9 + v * 90) <= -0.2;
        paint.color = colors[(v * 97).floor() % colors.length].withValues(alpha: dimmed ? alpha * 0.25 : alpha);
        canvas.drawRect(Rect.fromLTWH(tower.left + at.dx, tower.top + at.dy, 1.6, 1.8), paint);
      }
    }
  }
}

class SkyPlane {
  final _beacon = glowShader(const Color(0xFFFF5A4A));
  final _body = RRect.fromRectAndRadius(
    Rect.fromCenter(center: Offset.zero, width: 15, height: 2.4),
    const Radius.circular(1.2),
  );
  final _wings = [
    for (final side in [-1.0, 1.0])
      Path()
        ..moveTo(2, side * 0.6)
        ..lineTo(-3, side * 6.5)
        ..lineTo(-5, side * 6.5)
        ..lineTo(-3, side * 0.6)
        ..close()
        ..moveTo(-6, side * 0.4)
        ..lineTo(-8, side * 3)
        ..lineTo(-9, side * 3)
        ..lineTo(-8, side * 0.4)
        ..close(),
  ];

  // Banner in plane space, nose +x
  void paint(
    Canvas canvas,
    Paint paint,
    Offset at,
    double t, {
    required bool rightward,
    required double fade,
    required Color ink,
    double scale = 1,
    void Function(Canvas canvas, double fade, double t)? banner,
  }) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(rightward ? scale : -scale, scale);
    banner?.call(canvas, fade, t);
    paint
      ..shader = null
      ..style = PaintingStyle.fill
      ..color = ink.withValues(alpha: 0.78 * fade);
    canvas.drawRRect(_body, paint);
    for (final wing in _wings) {
      canvas.drawPath(wing, paint);
    }
    final lit = t * skyLoopSeconds % 1.4 < 0.2;
    const beacon = Offset(-7.5, 0);
    drawGlow(canvas, paint, beacon, 7, _beacon, (lit ? 0.55 : 0.1) * fade);
    paint
      ..shader = null
      ..color = Color.fromRGBO(255, 90, 74, (lit ? 1 : 0.35) * fade);
    canvas.drawCircle(beacon, 1.1, paint);
    canvas.restore();
  }
}

class SkyWalker {
  final PatrolCar route;
  final double size;

  // Whole strides per loop
  final int steps;

  const SkyWalker({required this.route, required this.size, required this.steps});
}

List<SkyWalker> skyWalkers(int count, int seed) {
  final random = Random(seed);
  return [
    for (var i = 0; i < count; i++)
      SkyWalker(
        route: PatrolCar(
          crossings: 1 + random.nextInt(2),
          rightward: i.isEven,
          phase: random.nextDouble(),
          lane: random.nextDouble(),
        ),
        size: 0.85 + random.nextDouble() * 0.35,
        steps: 80 + random.nextInt(24),
      ),
  ];
}

// Carry draws with feet at 0,0
void paintWalkers(
  Canvas canvas,
  Size size,
  double t,
  List<SkyWalker> walkers,
  Paint paint, {
  required bool dark,
  List<Color>? colors,
  void Function(Canvas canvas, Paint paint, double step)? carry,
}) {
  paint
    ..shader = null
    ..color = dark ? const Color(0xFFCFD5DE) : const Color(0xFF2F353D)
    ..strokeWidth = 0.9
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < walkers.length; i++) {
    final walker = walkers[i];
    final x = patrolCarX(walker.route, t);
    if (x == null) continue;
    final step = sin(2 * pi * walker.steps * t);
    if (colors != null) paint.color = colors[i];
    canvas.save();
    canvas.translate(size.width * x, size.height - 1.5 - 3 * walker.route.lane);
    canvas.scale(walker.route.rightward ? walker.size : -walker.size, walker.size);
    paint.style = PaintingStyle.fill;
    canvas.drawCircle(const Offset(0, -6.4), 1.1, paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-0.9, -5.2, 1.8, 3.4), const Radius.circular(0.8)),
      paint,
    );
    paint.style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(0, -2), Offset(1.3 * step, 0), paint);
    canvas.drawLine(const Offset(0, -2), Offset(-1.3 * step, 0), paint);
    carry?.call(canvas, paint, step);
    canvas.restore();
  }
  paint.style = PaintingStyle.fill;
}
