import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';

const eliminationSky = SkyTheme(
  skyLight: [Color(0xFF3E434C), Color(0xFF646B76), Color(0xFF9EA6B1), Color(0xFFCBD1D8)],
  skyDark: [Color(0xFF07080B), Color(0xFF0F1116), Color(0xFF1A1D24), Color(0xFF242832)],
  towersLight: [Color(0x59828892), Color(0xE0565C66)],
  towersDark: [Color(0x59323842), Color(0xEB1A1E24)],
  beams: null,
  stillTime: 0.5,
  decor: EliminationDecor.new,
);

const _teams = [
  Color(0xFFEF5350),
  Color(0xFFFF9800),
  Color(0xFFFFEB3B),
  Color(0xFF8BC34A),
  Color(0xFF00BCD4),
  Color(0xFF2196F3),
  Color(0xFF7E57C2),
  Color(0xFFEC407A),
  Color(0xFFA1887F),
  Color(0xFFBDBDBD),
  Color(0xFF26A69A),
  Color(0xFFFFFFFF),
];

const _beamHeight = 90.0;

class EliminationDecor extends SkyDecor {
  final bool dark;

  EliminationDecor(this.dark);

  final _paint = Paint();
  final _beam = Path();

  // When each team falls, 11 wins
  final _places = [for (var i = 0; i < _teams.length; i++) i]..shuffle(Random(905));
  final _halos = [for (final color in _teams) glowShader(color)];
  final _beams = [
    for (final color in _teams)
      ui.Gradient.linear(Offset.zero, const Offset(0, -_beamHeight), [color, color.withValues(alpha: 0)]),
  ];

  @override
  void afterTowers(Canvas canvas, Size size, double t, List<Rect> towers) {
    if (towers.length < _teams.length) return;
    final seconds = t * skyLoopSeconds;
    final wake = skyRamp(t, 0, 0.04);
    for (var team = 0; team < _teams.length; team++) {
      final tower = towers[(team * (towers.length - 1) / (_teams.length - 1)).round()];
      final x = tower.center.dx;
      final y = tower.top;
      _paint
        ..shader = null
        ..color = const Color(0xE63C4046);
      canvas.drawRect(Rect.fromLTWH(x - 1.5, y - 2, 3, 2), _paint);

      final place = _places[team];
      final out = 0.08 + place * 0.07;
      var life = wake;
      if (place == _teams.length - 1) {
        life *= (1 + 0.6 * skyRamp(t, 0.78, 0.82) * (0.5 + 0.5 * sin(seconds * 5))) * (1 - skyRamp(t, 0.97, 1));
      } else if (t >= out) {
        life *= max(0.0, 1 - (t - out) / 0.015);
      } else if (t > out - 0.012 && sin(seconds * 40) <= 0) {
        life *= 0.3;
      }
      if (life <= 0.01) continue;
      final strength = min(1.0, life);
      _beam
        ..reset()
        ..moveTo(-1.4, -2)
        ..lineTo(-4 - 2 * life, -_beamHeight)
        ..lineTo(4 + 2 * life, -_beamHeight)
        ..lineTo(1.4, -2)
        ..close();
      canvas.save();
      canvas.translate(x, y);
      _paint
        ..shader = _beams[team]
        ..color = Color.fromRGBO(255, 255, 255, 0.32 * strength);
      canvas.drawPath(_beam, _paint);
      canvas.restore();

      final lamp = Offset(x, y - 2.5);
      drawGlow(canvas, _paint, lamp, 6 + 4 * life, _halos[team], 0.6 * strength);
      _paint
        ..shader = null
        ..color = _teams[team].withValues(alpha: strength);
      canvas.drawCircle(lamp, 1.3, _paint);
    }
  }
}
