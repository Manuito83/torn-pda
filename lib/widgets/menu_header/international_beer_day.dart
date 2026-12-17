import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const internationalBeerDaySky = SkyTheme(
  skyLight: [Color(0xFF54462E), Color(0xFF86704A), Color(0xFFC8A564), Color(0xFFEED6A0)],
  skyDark: [Color(0xFF0D0904), Color(0xFF1C140A), Color(0xFF2E2210), Color(0xFF3C2D14)],
  towersLight: [Color(0x52968260), Color(0xDB645438)],
  towersDark: [Color(0x4D503E1E), Color(0xEB281E0E)],
  fog: Color(0xFFFFECBE),
  beams: Color(0xFFFFD68C),
  plane: true,
  stillTime: 0.336,
  decor: InternationalBeerDayDecor.new,
);

const _beer = Color(0xEBFFBA3C);
const _foam = Color(0xFFFFFAF0);
const _head = [(Offset(-2.8, -12), 1.8), (Offset(0, -12.9), 2.2), (Offset(2.8, -12), 1.8), (Offset(-4, -10.8), 1.0)];

// One toast every six seconds
const _toasts = 10;

typedef _Bubble = ({double x, int loops, double phase, double size, double sway});

List<_Bubble> _risingBubbles() {
  final random = Random(808);
  return [
    for (var i = 0; i < 34; i++)
      (
        x: random.nextDouble(),
        loops: 2 + random.nextInt(3),
        phase: random.nextDouble(),
        size: 0.7 + random.nextDouble() * 1.3,
        sway: random.nextDouble() * 2 * pi,
      ),
  ];
}

class InternationalBeerDayDecor extends SkyDecor {
  final bool dark;

  InternationalBeerDayDecor(this.dark);

  final _paint = Paint();
  final _line = Paint()..style = PaintingStyle.stroke;
  final _bubbles = _risingBubbles();
  final _glass = RRect.fromRectAndRadius(const Rect.fromLTWH(-4, -12, 8, 12), const Radius.circular(1.2));
  final _handle = Rect.fromCircle(center: const Offset(4.2, -6.5), radius: 2.6);

  @override
  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {
    _line.strokeWidth = 0.6;
    for (final bubble in _bubbles) {
      final drift = risingAt(size, t, x: bubble.x, loops: bubble.loops, phase: bubble.phase, sway: bubble.sway);
      final alpha = skyFade(drift.progress, 0.1, 0.25) * (dark ? 0.55 : 0.7);
      _line.color = Color.fromRGBO(255, 220, 130, alpha);
      canvas.drawCircle(drift.at, bubble.size, _line);
      _paint.color = Color.fromRGBO(255, 250, 230, alpha * 0.8);
      canvas.drawCircle(drift.at.translate(-bubble.size * 0.35, -bubble.size * 0.35), bubble.size * 0.3, _paint);
    }
  }

  void _paintMug(Canvas canvas, Offset at, double tilt, {required bool flipped}) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    if (flipped) canvas.scale(-1, 1);
    canvas.rotate(tilt);
    _paint.color = _beer;
    canvas.drawRRect(_glass, _paint);
    _line
      ..color = dark ? const Color(0x99FFF0D2) : const Color(0x995A3C14)
      ..strokeWidth = 0.7;
    canvas.drawRRect(_glass, _line);
    _line.strokeWidth = 1.2;
    canvas.drawArc(_handle, -pi / 2, pi, false, _line);
    _paint.color = _foam;
    for (final (center, radius) in _head) {
      canvas.drawCircle(center, radius, _paint);
    }
    canvas.restore();
  }

  @override
  void front(Canvas canvas, Size size, double t) {
    final u = t * _toasts % 1;
    final x = size.width / 2;
    final base = size.height - 1;
    final together = u < 0.35
        ? skyEase(u / 0.35)
        : u < 0.45
        ? 1.0
        : 1 - skyEase((u - 0.45) / 0.55);
    final apart = 4.6 + 7 * (1 - together);
    _paintMug(canvas, Offset(x - apart, base), 0.22 * together, flipped: false);
    _paintMug(canvas, Offset(x + apart, base), 0.22 * together, flipped: true);
    if (u <= 0.34 || u >= 0.62) return;

    // Foam jumps at the clink
    final spread = (u - 0.34) / 0.28;
    _paint.color = Color.fromRGBO(255, 252, 240, 1 - spread);
    for (var i = 0; i < 7; i++) {
      final angle = -pi / 2 + (i - 3) * 0.35;
      canvas.drawCircle(
        Offset(x + cos(angle) * 12 * spread, base - 15 + sin(angle) * 12 * spread + 10 * spread * spread),
        0.9,
        _paint,
      );
    }
  }
}
