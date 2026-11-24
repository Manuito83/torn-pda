import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const worldBloodDonorDaySky = SkyTheme(
  skyLight: [Color(0xFF4E3E42), Color(0xFF7A6066), Color(0xFFB8989C), Color(0xFFE2CED0)],
  skyDark: [Color(0xFF0C0709), Color(0xFF1A0E12), Color(0xFF2A161B), Color(0xFF361D22)],
  towersLight: [Color(0x5296787D), Color(0xDB644C52)],
  towersDark: [Color(0x4D502832), Color(0xEB28141A)],
  fog: Color(0xFFFFE1E4),
  beams: null,
  carLights: (Color(0xFFFFECC8), Color(0xFFFF4646)),
  steadyCarLights: true,
  plane: true,
  stillTime: 0.11,
  decor: WorldBloodDonorDayDecor.new,
);

const _heartbeats = 3;
const _traceStep = 1.5;
const _traceHeight = 11.0;

typedef _Drop = ({double x, int loops, double phase, double size, double sway});

List<_Drop> _bloodDrops() {
  final random = Random(614);
  return [
    for (var i = 0; i < 9; i++)
      (
        x: 0.04 + random.nextDouble() * 0.92,
        loops: 2 + random.nextInt(2),
        phase: random.nextDouble(),
        size: 1.8 + random.nextDouble() * 1.4,
        sway: random.nextDouble() * 2 * pi,
      ),
  ];
}

// One heartbeat, peak at -1
double _heartbeat(double u) {
  if (u > 0.1 && u < 0.16) return -0.15 * sin(pi * (u - 0.1) / 0.06);
  if (u >= 0.2 && u < 0.22) return 0.2 * (u - 0.2) / 0.02;
  if (u >= 0.22 && u < 0.25) return 0.2 - 1.2 * (u - 0.22) / 0.03;
  if (u >= 0.25 && u < 0.28) return -1 + 1.3 * (u - 0.25) / 0.03;
  if (u >= 0.28 && u < 0.3) return 0.3 - 0.3 * (u - 0.28) / 0.02;
  if (u > 0.42 && u < 0.56) return -0.3 * sin(pi * (u - 0.42) / 0.14);
  return 0;
}

class WorldBloodDonorDayDecor extends SkyDecor {
  final bool dark;

  WorldBloodDonorDayDecor(this.dark);

  final _paint = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1
    ..strokeCap = StrokeCap.round;
  final _drops = _bloodDrops();
  final _cross = crossPath();
  final _crossHalo = glowShader(const Color(0xFFFF3C46));
  final _traceHalo = glowShader(const Color(0xFFFF7882));

  // Unit drop, scaled when drawn
  final _drop = Path()
    ..moveTo(0, -1.6)
    ..cubicTo(0.5, -0.8, 1, -0.1, 1, 0.35)
    ..arcTo(Rect.fromCircle(center: const Offset(0, 0.35), radius: 1), 0, pi, false)
    ..cubicTo(-1, -0.1, -0.5, -0.8, 0, -1.6)
    ..close();

  // Trace height every step, kept per size
  final _trace = <double>[];
  Size? _size;

  @override
  void afterTowers(Canvas canvas, Size size, double t, List<Rect> towers) {
    final tower = towerNear(towers, size.width * 0.82);
    if (tower == null) return;
    final beat = pow(max(0.0, sin(pi * (t * 60 % 1))), 6).toDouble();
    final at = Offset(tower.center.dx, tower.top - 8);
    drawGlow(canvas, _paint, at, 16, _crossHalo, 0.3 + 0.3 * beat);
    _paint
      ..shader = null
      ..color = const Color(0xFFF4F6F8);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: at, width: 11, height: 11), const Radius.circular(1.5)),
      _paint,
    );
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(4 * (1 + 0.12 * beat));
    _paint.color = const Color(0xFFE53935);
    canvas.drawPath(_cross, _paint);
    canvas.restore();
  }

  @override
  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {
    final width = size.width;
    final baseline = size.height * 0.565;
    if (size != _size) {
      _size = size;
      _trace.clear();
      for (var x = 0.0; x <= width; x += _traceStep) {
        _trace.add(_traceHeight * _heartbeat(x / (width / _heartbeats) % 1));
      }
    }
    // The newest stretch is the brightest
    final head = t * 20 % 1 * width;
    final strength = dark ? 0.55 : 0.65;
    for (var i = 1; i < _trace.length; i++) {
      final x = i * _traceStep;
      final age = (head - x) / width % 1;
      _line.color = Color.fromRGBO(255, 90, 100, (1 - age) * (1 - age) * strength);
      canvas.drawLine(Offset(x - _traceStep, baseline + _trace[i - 1]), Offset(x, baseline + _trace[i]), _line);
    }
    final headAt = Offset(head, baseline + _traceHeight * _heartbeat(head / (width / _heartbeats) % 1));
    drawGlow(canvas, _paint, headAt, 8, _traceHalo, 0.5);
    _paint.shader = null;

    final floor = size.height - skylineHeight;
    for (final drop in _drops) {
      final drift = fallingAt(size, t, x: drop.x, loops: drop.loops, phase: drop.phase, sway: drop.sway, floor: floor);
      final alpha = skyFade(drift.progress, 0.1, 0.1) * (dark ? 0.7 : 0.8);
      canvas.save();
      canvas.translate(drift.at.dx, drift.at.dy);
      canvas.scale(drop.size);
      _paint.color = Color.fromRGBO(214, 40, 57, alpha);
      canvas.drawPath(_drop, _paint);
      _paint.color = Color.fromRGBO(255, 255, 255, alpha * 0.5);
      canvas.drawCircle(const Offset(-0.35, 0.1), 0.25, _paint);
      canvas.restore();
    }
  }
}
