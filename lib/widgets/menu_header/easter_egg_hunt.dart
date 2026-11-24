import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const easterEggHuntSky = SkyTheme(
  skyLight: [Color(0xFF6A79A0), Color(0xFF9DA9CC), Color(0xFFDCD3E6), Color(0xFFF3ECF0)],
  skyDark: [Color(0xFF0D1120), Color(0xFF181E35), Color(0xFF272B47), Color(0xFF343655)],
  towersLight: [Color(0x52AAA0BE), Color(0xCC827D9B)],
  towersDark: [Color(0x4D46466E), Color(0xE624243C)],
  fog: Color(0xFFFFF8FC),
  beams: null,
  plane: true,
  stillTime: 0.33,
  decor: EasterEggHuntDecor.new,
);

const _shells = [Color(0xFFFFB7C5), Color(0xFFAED6F1), Color(0xFFC8E6A0), Color(0xFFFFE08C), Color(0xFFD6BEF5)];
const _stripes = [Color(0xFFFFFFFF), Color(0xFF78A0DC), Color(0xFFFF8CAA)];
const _rabbitRun = PatrolCar(crossings: 3, rightward: true, phase: 0.3, lane: 0);

typedef _Egg = ({double x, int loops, double phase, double size, Color shell, Color stripe, double sway});

List<_Egg> _parachuteEggs() {
  final random = Random(402);
  return [
    for (var i = 0; i < 7; i++)
      (
        x: 0.05 + random.nextDouble() * 0.9,
        loops: 2 + random.nextInt(2),
        phase: random.nextDouble(),
        size: 4.4 + random.nextDouble() * 2.2,
        shell: _shells[random.nextInt(5)],
        stripe: _stripes[random.nextInt(3)],
        sway: random.nextDouble() * 2 * pi,
      ),
  ];
}

class EasterEggHuntDecor extends SkyDecor {
  final bool dark;

  EasterEggHuntDecor(this.dark);

  final _paint = Paint();
  final _line = Paint()..style = PaintingStyle.stroke;
  final _eggs = _parachuteEggs();
  final _hiddenHalo = glowShader(const Color(0xFFFFEC96));

  // Unit egg, scaled when drawn
  final _egg = Path()
    ..moveTo(0, -1)
    ..cubicTo(0.62, -1, 0.78, 0.2, 0.72, 0.35)
    ..cubicTo(0.62, 0.95, -0.62, 0.95, -0.72, 0.35)
    ..cubicTo(-0.78, 0.2, -0.62, -1, 0, -1)
    ..close();
  final _zigzag = Path()
    ..moveTo(-1, 0.15)
    ..lineTo(-2 / 3, -0.15)
    ..lineTo(-1 / 3, 0.15)
    ..lineTo(0, -0.15)
    ..lineTo(1 / 3, 0.15)
    ..lineTo(2 / 3, -0.15)
    ..lineTo(1, 0.15);
  final _canopy = Path()
    ..addArc(Rect.fromCircle(center: const Offset(0, -2.6), radius: 1.5), pi, pi)
    ..close();
  final _strings = Path()
    ..moveTo(-1.5, -2.6)
    ..lineTo(0, -0.9)
    ..lineTo(1.5, -2.6);

  @override
  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {
    _paint.shader = null;
    // A new roof 8 times
    if (towers.isNotEmpty) {
      final shown = t * 8 % 1;
      final tower = towers[((t * 8).floor() * 5 + 3) % towers.length];
      final alpha = sin(pi * shown);
      final at = Offset(tower.center.dx, tower.top - 3.5);
      drawGlow(canvas, _paint, at, 16, _hiddenHalo, 0.45 * alpha);
      _paint
        ..shader = null
        ..color = Color.fromRGBO(255, 214, 120, alpha);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(3.2);
      canvas.drawPath(_egg, _paint);
      canvas.restore();
      _paint.color = Color.fromRGBO(255, 255, 255, alpha * 0.9);
      for (var i = 0; i < 4; i++) {
        final angle = i * pi / 2 + shown * 2;
        canvas.drawCircle(at + Offset(cos(angle) * 7, sin(angle) * 5), 0.8, _paint);
      }
    }
    final floor = size.height - skylineHeight - 2;
    for (final egg in _eggs) {
      final drift = fallingAt(size, t, x: egg.x, loops: egg.loops, phase: egg.phase, sway: egg.sway, floor: floor);
      final u = drift.progress;
      final alpha = skyFade(u, 0.1, 0.1) * (dark ? 0.85 : 0.95);
      canvas.save();
      canvas.translate(drift.at.dx, drift.at.dy);
      canvas.rotate(0.22 * sin(2 * pi * u * 3 + egg.sway));
      canvas.scale(egg.size);
      _paint.color = dark ? Color.fromRGBO(220, 225, 240, 0.5 * alpha) : Color.fromRGBO(255, 255, 255, 0.85 * alpha);
      canvas.drawPath(_canopy, _paint);
      _line
        ..color = dark ? Color.fromRGBO(200, 205, 225, 0.4 * alpha) : Color.fromRGBO(120, 120, 140, 0.45 * alpha)
        ..strokeWidth = 0.5 / egg.size;
      canvas.drawPath(_strings, _line);
      _paint.color = egg.shell.withValues(alpha: alpha);
      canvas.drawPath(_egg, _paint);
      canvas.clipPath(_egg);
      _line
        ..color = egg.stripe.withValues(alpha: alpha * 0.9)
        ..strokeWidth = 0.22;
      canvas.drawPath(_zigzag, _line);
      canvas.restore();
    }
  }

  @override
  void front(Canvas canvas, Size size, double t) {
    final x = patrolCarX(_rabbitRun, t);
    if (x == null) return;
    final hop = sin(2 * pi * t * skyLoopSeconds * 0.9).abs();
    canvas.save();
    canvas.translate(size.width * x, size.height - 4 - hop * 7);
    canvas.rotate(-0.15 * (hop - 0.5));
    _paint
      ..shader = null
      ..color = dark ? const Color(0xFFCFD3E0) : const Color(0xFF3A414A);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 10, height: 7.2), _paint);
    canvas.drawCircle(const Offset(4.6, -2.8), 2.5, _paint);
    for (final (at, tilt, length) in const [(Offset(4.2, -7.4), -0.15, 6.4), (Offset(5.8, -7.2), 0.2, 6.2)]) {
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(tilt);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 1.8, height: length), _paint);
      canvas.restore();
    }
    _paint.color = dark ? const Color(0xFFFFFFFF) : const Color(0xFFE8ECF2);
    canvas.drawCircle(const Offset(-5, -0.6), 1.5, _paint);
    canvas.restore();
  }
}
