import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const caffeineConSky = SkyTheme(
  skyLight: [Color(0xFF463C5A), Color(0xFF6E5E8A), Color(0xFFA898C4), Color(0xFFD8CCE8)],
  skyDark: [Color(0xFF08060F), Color(0xFF140D20), Color(0xFF211533), Color(0xFF2C1C40)],
  towersLight: [Color(0x548C7DAA), Color(0xDB5C5078)],
  towersDark: [Color(0x54402C64), Color(0xEB201634)],
  fog: Color(0xFFEBE1FF),
  beams: null,
  plane: true,
  stillTime: 0.5815,
  decor: CaffeineConDecor.new,
);

const _canColors = [Color(0xFF78DC3C), Color(0xFFFF465A), Color(0xFF50A0FF)];
const _boltColors = [Color(0xFFC8FF8C), Color(0xFFBEA0FF)];

// When it strikes and where, as fractions
const _strikes = [(0.07, 0.14), (0.24, 0.82), (0.41, 0.3), (0.58, 0.7), (0.77, 0.1), (0.9, 0.9)];
const _strikeLength = 0.007;
const _boltPoints = 9;

typedef _Can = ({double x, int loops, double phase, double size, int spins, double tilt, Color color});

List<_Can> _fallingCans() {
  final random = Random(1014);
  return [
    for (var i = 0; i < 10; i++)
      (
        x: random.nextDouble(),
        loops: 2 + random.nextInt(2),
        phase: random.nextDouble(),
        size: 0.9 + random.nextDouble() * 0.5,
        spins: (random.nextBool() ? -1 : 1) * (1 + random.nextInt(3)),
        tilt: random.nextDouble() * 2 * pi,
        color: _canColors[random.nextInt(3)],
      ),
  ];
}

// Sideways jitter of each bolt
List<List<double>> _boltShapes() {
  final random = Random(1021);
  return [
    for (var i = 0; i < _strikes.length; i++) [for (var k = 0; k < _boltPoints; k++) random.nextDouble() - 0.5],
  ];
}

class CaffeineConDecor extends SkyDecor {
  final bool dark;

  CaffeineConDecor(this.dark);

  final _paint = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;
  final _cans = _fallingCans();
  final _shapes = _boltShapes();
  final _halos = [for (final color in _boltColors) glowShader(color)];
  final _bolt = Path();
  final _can = RRect.fromRectAndRadius(const Rect.fromLTWH(-2.2, -3.8, 4.4, 7.6), const Radius.circular(1));
  final _logo = Path()
    ..moveTo(0.4, -2.2)
    ..lineTo(-1, 0.3)
    ..lineTo(0, 0.3)
    ..lineTo(-0.4, 2.2)
    ..lineTo(1, -0.4)
    ..lineTo(0, -0.4)
    ..close();

  @override
  void back(Canvas canvas, Size size, double t, List<Rect> towers) {
    for (var i = 0; i < _strikes.length; i++) {
      final (start, across) = _strikes[i];
      final progress = (t - start) / _strikeLength;
      if (progress <= 0 || progress >= 1) continue;
      final strength = progress < 0.3 || (progress > 0.5 && progress < 0.8) ? 1.0 : 0.2;
      final tower = towerNear(towers, size.width * across);
      final hit = tower?.topCenter ?? Offset(size.width * across, size.height - skylineHeight);
      final color = _boltColors[i % 2];
      _paint
        ..shader = null
        ..color = color.withValues(alpha: 0.06 * strength);
      canvas.drawRect(Offset.zero & size, _paint);

      final shape = _shapes[i];
      _bolt
        ..reset()
        ..moveTo(hit.dx + shape[0] * 30, 0);
      for (var k = 1; k < _boltPoints; k++) {
        final down = k / (_boltPoints - 1);
        _bolt.lineTo(hit.dx + shape[k] * 16 * (1 - down), hit.dy * down);
      }
      _line.color = color.withValues(alpha: 0.85 * strength);
      canvas.drawPath(_bolt, _line);
      drawGlow(canvas, _paint, hit, 18, _halos[i % 2], 0.5 * strength);
    }
  }

  @override
  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {
    _paint.shader = null;
    for (final can in _cans) {
      final drift = fallingAt(
        size,
        t,
        x: can.x,
        loops: can.loops,
        phase: can.phase,
        floor: size.height - skylineHeight,
      );
      final alpha = skyFade(drift.progress, 0.1, 0.1) * (dark ? 0.85 : 0.95);
      canvas.save();
      canvas.translate(drift.at.dx, drift.at.dy);
      canvas.rotate(can.tilt + can.spins * 2 * pi * drift.progress);
      canvas.scale(can.size);
      _paint.color = can.color.withValues(alpha: alpha);
      canvas.drawRRect(_can, _paint);
      _paint.color = Color.fromRGBO(215, 220, 228, alpha);
      canvas.drawRect(const Rect.fromLTWH(-2, -3.8, 4, 0.9), _paint);
      canvas.drawRect(const Rect.fromLTWH(-2, 2.9, 4, 0.9), _paint);
      _paint.color = Color.fromRGBO(255, 255, 255, alpha * 0.9);
      canvas.drawPath(_logo, _paint);
      canvas.restore();
    }
  }
}
