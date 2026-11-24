import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const fourTwentyDaySky = SkyTheme(
  skyLight: [Color(0xFF3E4A40), Color(0xFF62756A), Color(0xFF9AB0A0), Color(0xFFC9D8CC)],
  skyDark: [Color(0xFF060C08), Color(0xFF0E1A12), Color(0xFF18291C), Color(0xFF223626)],
  towersLight: [Color(0x5278917D), Color(0xDB506456)],
  towersDark: [Color(0x4D2C4C34), Color(0xEB16261C)],
  fog: Color(0xFFBEFFC8),
  beams: null,
  plane: true,
  stillTime: 0.4,
  decor: FourTwentyDayDecor.new,
);

typedef _Puff = ({double x, int loops, double phase, double size});

List<_Puff> _rooftopPuffs() {
  final random = Random(420);
  return [
    for (var i = 0; i < 16; i++)
      (
        x: random.nextDouble(),
        loops: 1 + random.nextInt(2),
        phase: random.nextDouble(),
        size: 10 + random.nextDouble() * 14,
      ),
  ];
}

class FourTwentyDayDecor extends SkyDecor {
  final bool dark;

  FourTwentyDayDecor(this.dark);

  final _paint = Paint();
  final _puffs = _rooftopPuffs();
  final _smokeHalo = glowShader(const Color(0xFF96E6A0));

  @override
  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {
    if (towers.isEmpty) return;
    for (final puff in _puffs) {
      final u = (puff.phase + puff.loops * t) % 1;
      final roof = towerNear(towers, size.width * puff.x)!;
      final at = Offset(
        roof.center.dx + 18 * sin(2 * pi * u + puff.phase * 7) + 30 * u,
        roof.top - u * (roof.top - size.height * 0.05),
      );
      final width = puff.size * (0.6 + u * 1.6);
      final height = puff.size * (0.4 + u * 0.9);
      drawGlow(canvas, _paint, at, width, _smokeHalo, sin(pi * u) * (dark ? 0.22 : 0.3), squash: height / width);
    }
  }
}
