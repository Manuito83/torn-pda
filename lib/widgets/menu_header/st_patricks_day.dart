import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const stPatricksDaySky = SkyTheme(
  skyLight: [Color(0xFF3B4842), Color(0xFF5C7266), Color(0xFF94AA9C), Color(0xFFC6D4C9)],
  skyDark: [Color(0xFF060E0A), Color(0xFF0D1A13), Color(0xFF17291F), Color(0xFF21362A)],
  towersLight: [Color(0x52789682), Color(0xD950685A)],
  towersDark: [Color(0x4D28503C), Color(0xE616281E)],
  fog: Color(0xFFECFFF0),
  beams: Color(0xFFBEFFCD),
  carLights: (Color(0xFF46D278), Color(0xFFFFD25A)),
  steadyCarLights: true,
  plane: true,
  stillTime: 0.13,
  decor: StPatricksDayDecor.new,
);

const _rainbow = [
  Color(0xFFFF5A5A),
  Color(0xFFFFA546),
  Color(0xFFFFE25A),
  Color(0xFF64D278),
  Color(0xFF5AA0FF),
  Color(0xFFAA78E6),
];
const _greens = [Color(0xFF3DBE6A), Color(0xFF2E9E55), Color(0xFF78D68C)];

// Rainbow centre and radius, by sky size
const _rainbowAcross = 0.7;
const _rainbowReach = 0.62;

typedef _Clover = ({double x, int loops, double phase, double size, double turn, int spin, Color color});

List<_Clover> _clovers() {
  final random = Random(317);
  return [
    for (var i = 0; i < 13; i++)
      (
        x: random.nextDouble(),
        loops: 2 + random.nextInt(3),
        phase: random.nextDouble(),
        size: 3 + random.nextDouble() * 3.4,
        turn: random.nextDouble() * 2 * pi,
        spin: (random.nextBool() ? -1 : 1) * (2 + random.nextInt(3)),
        color: _greens[random.nextInt(3)],
      ),
  ];
}

Path _shamrockLeaves() {
  final leaf = Path()
    ..cubicTo(-0.95, -0.55, -0.5, -1.3, 0, -0.85)
    ..cubicTo(0.5, -1.3, 0.95, -0.55, 0, 0);
  final leaves = Path();
  for (var i = 0; i < 3; i++) {
    leaves.addPath(leaf, Offset.zero, matrix4: Matrix4.rotationZ(i * 2 * pi / 3).storage);
  }
  return leaves;
}

class StPatricksDayDecor extends SkyDecor {
  final bool dark;

  StPatricksDayDecor(this.dark);

  final _paint = Paint();
  final _line = Paint()..style = PaintingStyle.stroke;
  final _falling = _clovers();
  final _goldHalo = glowShader(const Color(0xFFFFCD50));
  final _leaves = _shamrockLeaves();
  final _stem = Path()..quadraticBezierTo(0.25, 0.7, 0.05, 1.25);

  final _bands = <ui.Shader>[];
  Size? _size;

  @override
  void back(Canvas canvas, Size size, double t, List<Rect> towers) {
    final center = Offset(size.width * _rainbowAcross, size.height - skylineHeight + 8);
    final radius = size.height * _rainbowReach;
    if (size != _size) {
      _size = size;
      _bands.clear();
      for (final color in _rainbow) {
        _bands.add(
          ui.Gradient.linear(Offset(0, center.dy - radius), Offset(0, center.dy), [
            color,
            color.withValues(alpha: 0.15),
          ]),
        );
      }
    }
    final breathe = 0.85 + 0.15 * sin(2 * pi * 2 * t);
    _line
      ..strokeWidth = 5.2
      ..color = Color.fromRGBO(255, 255, 255, (dark ? 0.16 : 0.24) * breathe);
    for (var i = 0; i < _bands.length; i++) {
      _line.shader = _bands[i];
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius - i * 5), pi, pi, false, _line);
    }
    _line.shader = null;
  }

  @override
  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {
    final floor = size.height - skylineHeight;
    final gold = Offset(size.width * _rainbowAcross - size.height * _rainbowReach + 12, floor + 2);
    drawGlow(canvas, _paint, gold, 26, _goldHalo, 0.32 + 0.12 * sin(2 * pi * 8 * t));
    _paint.shader = null;
    for (var i = 0; i < 6; i++) {
      final rise = (i / 6 + 4 * t) % 1;
      _paint.color = Color.fromRGBO(255, 222, 120, sin(pi * rise) * 0.9);
      canvas.drawCircle(gold + Offset(9 * sin(i * 2.3 + rise * 4), -rise * 26), 0.9 + 0.5 * (i % 2), _paint);
    }
    _line.strokeWidth = 0.18;
    for (final clover in _falling) {
      final drift = fallingAt(size, t, x: clover.x, loops: clover.loops, phase: clover.phase, floor: floor + 4);
      final fall = drift.progress;
      final color = clover.color.withValues(alpha: skyFade(fall, 0.1, 0.12) * (dark ? 0.75 : 0.7));
      canvas.save();
      canvas.translate(drift.at.dx + 14 * fall, drift.at.dy);
      canvas.rotate(clover.turn + clover.spin * 2 * pi * t);
      canvas.scale(clover.size);
      canvas.drawPath(_leaves, _paint..color = color);
      canvas.drawPath(_stem, _line..color = color);
      canvas.restore();
    }
  }
}
