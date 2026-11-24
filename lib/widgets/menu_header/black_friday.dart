import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const blackFridaySky = SkyTheme(
  skyLight: [Color(0xFF3A3A40), Color(0xFF5E5E66), Color(0xFF96969E), Color(0xFFC8C8CE)],
  skyDark: [Color(0xFF050505), Color(0xFF0C0C0E), Color(0xFF151518), Color(0xFF1E1E22)],
  towersLight: [Color(0x59787880), Color(0xE04C4C54)],
  towersDark: [Color(0x592C2C32), Color(0xF0141418)],
  fog: Color(0xFFFFF0DC),
  beams: Color(0xFFFFD640),
  plane: true,
  stillTime: 0.62,
  decor: BlackFridayDecor.new,
);

const _tagColors = [Color(0xFFFFD640), Color(0xFFFF5A5A), Color(0xFFF5F5F5)];
const _shops = 5;
const _shopHeight = 15.0;

typedef _Tag = ({double x, int loops, double phase, double size, double sway, Color color});

List<_Tag> _tags() {
  final random = Random(1127);
  return [
    for (var i = 0; i < 10; i++)
      (
        x: 0.04 + random.nextDouble() * 0.92,
        loops: 1 + random.nextInt(2),
        phase: random.nextDouble(),
        size: 0.9 + random.nextDouble() * 0.4,
        sway: random.nextDouble() * 2 * pi,
        color: _tagColors[random.nextInt(_tagColors.length)],
      ),
  ];
}

class BlackFridayDecor extends SkyDecor {
  final bool dark;

  BlackFridayDecor(this.dark);

  final _paint = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.16
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final _falling = _tags();
  final _tag = Path()
    ..fillType = PathFillType.evenOdd
    ..addPolygon(const [Offset(-7, 0), Offset(-3.5, -3.4), Offset(6, -3.4), Offset(6, 3.4), Offset(-3.5, 3.4)], true)
    ..addOval(Rect.fromCircle(center: const Offset(-4, 0), radius: 0.9));
  // "$1" one unit tall, centered
  final _oneDollar = Path()
    ..moveTo(-0.09, -0.28)
    ..cubicTo(-0.23, -0.46, -0.57, -0.44, -0.57, -0.2)
    ..cubicTo(-0.57, 0.02, -0.09, -0.02, -0.09, 0.2)
    ..cubicTo(-0.09, 0.44, -0.43, 0.46, -0.57, 0.28)
    ..moveTo(-0.33, -0.58)
    ..lineTo(-0.33, 0.58)
    ..moveTo(0.2, -0.3)
    ..lineTo(0.4, -0.5)
    ..lineTo(0.4, 0.5);
  final _signHalo = glowShader(const Color(0xFFFF3C3C));
  Size? _size;
  late ui.Shader _shopLight;

  @override
  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {
    _paint.shader = null;
    for (final tag in _falling) {
      final drift = fallingAt(
        size,
        t,
        x: tag.x,
        loops: tag.loops,
        phase: tag.phase,
        sway: tag.sway,
        floor: size.height - skylineHeight - 8,
      );
      final alpha = skyFade(drift.progress, 0.1, 0.12) * (dark ? 0.9 : 0.95);
      canvas.save();
      canvas.translate(drift.at.dx, drift.at.dy);
      canvas.rotate(0.5 * sin(2 * pi * drift.progress * 2 + tag.sway));
      canvas.scale(tag.size);
      _paint.color = tag.color.withValues(alpha: alpha);
      canvas.drawPath(_tag, _paint);
      canvas.translate(1.4, 0.3);
      canvas.scale(3.6);
      _line.color = Color.fromRGBO(20, 20, 24, alpha);
      canvas.drawPath(_oneDollar, _line);
      canvas.restore();
    }
  }

  @override
  void front(Canvas canvas, Size size, double t) {
    final seconds = t * skyLoopSeconds;
    final top = size.height - _shopHeight;
    if (size != _size) {
      _size = size;
      _shopLight = ui.Gradient.linear(Offset(0, top + 3), Offset(0, size.height), const [
        Color(0xD9FFDC96),
        Color(0x8CFFB45A),
      ]);
    }
    final span = size.width / _shops;
    final width = span - 6;
    for (var i = 0; i < _shops; i++) {
      final left = i * span + 3;
      _paint
        ..shader = null
        ..color = dark ? const Color(0xFF16161A) : const Color(0xFF2B2B31);
      canvas.drawRect(Rect.fromLTWH(left - 1, top - 1, width + 2, _shopHeight + 1), _paint);
      _paint
        ..shader = _shopLight
        ..color = const Color(0xFF000000);
      canvas.drawRect(Rect.fromLTWH(left + 1, top + 4, width - 2, 11), _paint);
      _paint.shader = null;
      // Striped awning
      final stripe = i.isOdd ? const Color(0xFFE53935) : const Color(0xFFFBC02D);
      for (var x = 0.0, band = 0; x < width; x += 4, band++) {
        _paint.color = band.isOdd ? const Color(0xFFF5F5F5) : stripe;
        canvas.drawRect(Rect.fromLTWH(left + x, top, min(4.0, width - x), 3), _paint);
      }
      final lit = sin(seconds * 2.2 + i * 1.7) > -0.3;
      final middle = left + width / 2;
      if (lit) drawGlow(canvas, _paint, Offset(middle, top - 6), 12, _signHalo, 0.4);
      canvas.save();
      canvas.translate(middle, top - 5.5);
      canvas.scale(5);
      _line.color = lit ? const Color(0xFFFF5A52) : const Color(0x4DFF5A52);
      canvas.drawPath(_oneDollar, _line);
      canvas.restore();
    }
    _paint.shader = null;
  }
}
