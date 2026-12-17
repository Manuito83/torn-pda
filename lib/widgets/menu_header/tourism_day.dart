import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const tourismDaySky = SkyTheme(
  skyLight: [Color(0xFF4A5A78), Color(0xFF7088AA), Color(0xFFB0C0D8), Color(0xFFE6D8D0)],
  skyDark: [Color(0xFF070B14), Color(0xFF0E1626), Color(0xFF1A2438), Color(0xFF283248)],
  towersLight: [Color(0x548291AA), Color(0xDB54627C)],
  towersDark: [Color(0x54324060), Color(0xEB1A2234)],
  fog: Color(0xFFEBF0FF),
  beams: null,
  stillTime: 0.07,
  decor: TourismDayDecor.new,
);

typedef _Flight = ({double start, double length, bool rightward, double height, double scale});

const _flights = <_Flight>[
  (start: 0.0, length: 0.22, rightward: true, height: 0.17, scale: 1.0),
  (start: 0.16, length: 0.27, rightward: false, height: 0.38, scale: 0.8),
  (start: 0.42, length: 0.2, rightward: true, height: 0.27, scale: 1.1),
  (start: 0.6, length: 0.25, rightward: false, height: 0.13, scale: 0.9),
  (start: 0.8, length: 0.22, rightward: true, height: 0.44, scale: 0.75),
];

const _white = Color(0xFFFFFFFF);

class TourismDayDecor extends SkyDecor {
  final bool dark;

  TourismDayDecor(this.dark);

  final _paint = Paint();
  final _plane = SkyPlane();
  final _travellers = skyWalkers(8, 926);
  final _suitcase = RRect.fromRectAndRadius(const Rect.fromLTWH(-6.4, -3.2, 3.2, 3), const Radius.circular(0.5));

  // Unit long, stretched to the trail
  final _fading = ui.Gradient.linear(Offset.zero, const Offset(1, 0), [_white, _white.withValues(alpha: 0)]);
  final _trail = Path();

  @override
  void back(Canvas canvas, Size size, double t, List<Rect> towers) {
    final ink = dark ? const Color(0xFFC8D2E1) : skyInk(dark);
    final travel = size.width + 40;
    for (final flight in _flights) {
      final progress = (t - flight.start) % 1 / flight.length;
      if (progress >= 1) continue;
      final fade = skyFade(progress, 0.06, 0.06);
      final x = flight.rightward ? travel * progress - 20 : size.width + 20 - travel * progress;
      final y = size.height * flight.height - 8 * progress;

      final length = min(90.0, travel * progress);
      final from = 6 * flight.scale / length;
      if (from < 1) {
        final half = 0.45 * flight.scale;
        final sink = 8 * length / travel;
        canvas.save();
        canvas.translate(x, y);
        canvas.scale(flight.rightward ? -length : length, 1);
        _paint
          ..shader = _fading
          ..color = Color.fromRGBO(255, 255, 255, 0.32 * fade);
        for (final engine in const [-2.2, 2.2]) {
          final at = engine * flight.scale;
          _trail
            ..reset()
            ..moveTo(from, at - half)
            ..lineTo(1, at + sink - half)
            ..lineTo(1, at + sink + half)
            ..lineTo(from, at + half)
            ..close();
          canvas.drawPath(_trail, _paint);
        }
        canvas.restore();
      }
      _plane.paint(
        canvas,
        _paint,
        Offset(x, y),
        t,
        rightward: flight.rightward,
        fade: fade,
        ink: ink,
        scale: flight.scale,
      );
    }
  }

  void _pullSuitcase(Canvas canvas, Paint paint, double step) {
    canvas.drawLine(const Offset(0, -4.4), const Offset(-3, -3.6), paint);
    canvas.drawLine(const Offset(-3, -3.6), const Offset(-3.4, -2.8), paint);
    paint.style = PaintingStyle.fill;
    canvas.drawRRect(_suitcase, paint);
    canvas.drawCircle(const Offset(-5.6, 0.1), 0.5, paint);
    canvas.drawCircle(const Offset(-3.9, 0.1), 0.5, paint);
  }

  late final _carry = _pullSuitcase;

  @override
  void front(Canvas canvas, Size size, double t) =>
      paintWalkers(canvas, size, t, _travellers, _paint, dark: dark, carry: _carry);
}
