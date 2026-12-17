import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const tornAnniversarySky = SkyTheme(
  skyLight: [Color(0xFF2E3550), Color(0xFF4D5677), Color(0xFF8E95B4), Color(0xFFC6CAD9)],
  skyDark: [Color(0xFF05060E), Color(0xFF0C0F22), Color(0xFF171B34), Color(0xFF222744)],
  towersLight: [Color(0x528287AA), Color(0xD9545A78)],
  towersDark: [Color(0x4D323764), Color(0xE61A1C34)],
  fog: Color(0xFFF0F0FF),
  beams: Color(0xFFFFDC8C),
  carLights: (Color(0xFFFFC440), Color(0xFF5AC8FA)),
  steadyCarLights: true,
  stillTime: 0.355,
  decor: TornAnniversaryDecor.new,
);

const _balloonColors = [Color(0xFFFF6378), Color(0xFFFFC440), Color(0xFF5AC8FA), Color(0xFFA078FF), Color(0xFF50DCA0)];
const _fireworkColors = [Color(0xFFFFD25A), Color(0xFF78DCFF), Color(0xFFFF6EA0), Color(0xFFAAFFAA), Color(0xFFD2A0FF)];

// 3x5 dot digits, rows top to bottom
const _digits = [
  '111101101101111',
  '010110010010111',
  '111001111100111',
  '111001111001111',
  '101101111001001',
  '111100111001111',
  '111100111101111',
  '111001001001001',
  '111101111101111',
  '111101111001111',
];
const _dotGap = 4.2;

// Seconds between bursts and bursts per loop
const _burstEvery = 2.5;
const _burstsPerLoop = 24;

typedef _Balloon = ({double x, int loops, double phase, double size, int color, double sway});
typedef _Burst = ({double x, double y, int color, int sparks, double reach});

List<_Balloon> _balloons() {
  final random = Random(1115);
  return [
    for (var i = 0; i < 8; i++)
      (
        x: 0.04 + random.nextDouble() * 0.92,
        loops: 2 + random.nextInt(2),
        phase: random.nextDouble(),
        size: 5 + random.nextDouble() * 2.5,
        color: random.nextInt(_balloonColors.length),
        sway: random.nextDouble() * 2 * pi,
      ),
  ];
}

// Two lanes, half a period apart
List<List<_Burst>> _bursts() {
  final random = Random(1122);
  return [
    for (var lane = 0; lane < 2; lane++)
      [
        for (var i = 0; i < _burstsPerLoop; i++)
          (
            x: random.nextBool() ? 0.08 + random.nextDouble() * 0.16 : 0.76 + random.nextDouble() * 0.16,
            y: 0.14 + random.nextDouble() * 0.3,
            color: random.nextInt(_fireworkColors.length),
            sparks: 18 + random.nextInt(8),
            reach: 16 + random.nextDouble() * 10,
          ),
      ],
  ];
}

// Torn opened in November 2004
int _nextAnniversary() {
  final now = DateTime.now().toUtc();
  final year = now.isBefore(DateTime.utc(now.year, 11, 16)) ? now.year : now.year + 1;
  return year - 2004;
}

class TornAnniversaryDecor extends SkyDecor {
  final bool dark;

  TornAnniversaryDecor(this.dark);

  final _paint = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.5;
  final _string = Path();
  final _floating = _balloons();
  final _balloon = Path()
    ..addOval(Rect.fromCenter(center: Offset.zero, width: 2, height: 2.44))
    ..addPolygon(const [Offset(-0.16, 1.3), Offset(0.16, 1.3), Offset(0, 1.15)], true);
  final _balloonShades = [
    for (final color in _balloonColors)
      ui.Gradient.radial(
        Offset.zero,
        1.3,
        [const Color(0xB3FFFFFF), color, Color.lerp(color, const Color(0xFF000000), 0.3)!],
        const [0, 0.3, 1],
        TileMode.clamp,
        null,
        const Offset(-0.35, -0.4),
        0.08,
      ),
  ];
  final _fireworks = _bursts();
  final _sparkHalos = [for (final color in _fireworkColors) glowShader(color)];
  final _number = '${_nextAnniversary()}';
  late final _dots = [
    for (var digit = 0; digit < _number.length; digit++)
      for (var i = 0; i < 15; i++)
        if (_digits[_number.codeUnitAt(digit) - 48][i] == '1') Offset(digit * 4.0 + i % 3, (i ~/ 3).toDouble()),
  ];
  final _numberHalo = glowShader(const Color(0xFFFFD278));
  final _flameHalo = glowShader(const Color(0xFFFFC85A));

  @override
  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {
    final seconds = t * skyLoopSeconds;
    for (final balloon in _floating) {
      final drift = risingAt(
        size,
        t,
        x: balloon.x,
        loops: balloon.loops,
        phase: balloon.phase,
        sway: balloon.sway,
        top: -24,
      );
      final alpha = skyFade(drift.progress, 0.08, 0.2) * (dark ? 0.75 : 0.85);
      final at = drift.at;
      _line.color = dark ? Color.fromRGBO(200, 205, 220, alpha * 0.5) : Color.fromRGBO(70, 76, 84, alpha * 0.6);
      _string
        ..reset()
        ..moveTo(at.dx, at.dy + balloon.size * 1.25)
        ..quadraticBezierTo(
          at.dx + 3 * sin(2 * pi * 10 * t + balloon.sway),
          at.dy + balloon.size * 2.4,
          at.dx,
          at.dy + balloon.size * 3.4,
        );
      canvas.drawPath(_string, _line);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(balloon.size);
      _paint
        ..shader = _balloonShades[balloon.color]
        ..color = Color.fromRGBO(255, 255, 255, alpha);
      canvas.drawPath(_balloon, _paint);
      canvas.restore();
    }
    final numberShown = max(skyWindow(t, 0.3, 0.42, fade: 0.03), skyWindow(t, 0.8, 0.92, fade: 0.03));
    for (var lane = 0; lane < 2; lane++) {
      if (lane == 0 && numberShown > 0) continue;
      final clock = seconds + lane * _burstEvery / 2;
      final progress = clock % _burstEvery / 1.9;
      if (progress >= 1) continue;
      _paintBurst(canvas, size, _fireworks[lane][(clock / _burstEvery).floor() % _burstsPerLoop], progress);
    }
    if (numberShown > 0) _paintNumber(canvas, size, t, numberShown);
    _paint.shader = null;
  }

  // Rocket climbs, then the sparks open
  void _paintBurst(Canvas canvas, Size size, _Burst burst, double progress) {
    final color = _fireworkColors[burst.color];
    final halo = _sparkHalos[burst.color];
    final x = size.width * burst.x;
    final y = size.height * burst.y;
    if (progress < 0.18) {
      final launch = size.height - skylineHeight;
      final rocket = Offset(x, launch + (y - launch) * skyEase(progress / 0.18));
      _paint
        ..shader = null
        ..color = color.withValues(alpha: 0.9);
      canvas.drawCircle(rocket, 0.9, _paint);
      drawGlow(canvas, _paint, rocket.translate(0, 3), 4, halo, 0.4);
      return;
    }
    final open = (progress - 0.18) / 0.82;
    final closing = 1 - open;
    final radius = burst.reach * (1 - closing * closing * closing);
    final alpha = 1 - skyEase(open);
    drawGlow(canvas, _paint, Offset(x, y), burst.reach * 1.2, halo, 0.22 * (1 - open));
    _paint.shader = null;
    for (var i = 0; i < burst.sparks; i++) {
      final angle = i / burst.sparks * 2 * pi + (i % 2) * 0.1;
      final reach = Offset(cos(angle), sin(angle)) * radius;
      _paint.color = color.withValues(alpha: alpha);
      canvas.drawCircle(Offset(x + reach.dx, y + reach.dy + 6 * open * open), 1.05, _paint);
      _paint.color = color.withValues(alpha: alpha * 0.35);
      canvas.drawCircle(Offset(x + reach.dx * 0.82, y + reach.dy * 0.82 + 5 * open * open), 0.7, _paint);
    }
  }

  // Dots gather into the number, then drop
  void _paintNumber(Canvas canvas, Size size, double t, double shown) {
    final progress = (t - (t < 0.6 ? 0.3 : 0.8)) / 0.12;
    final gather = skyEase((progress / 0.3).clamp(0.0, 1.0));
    final drop = ((progress - 0.75) / 0.25).clamp(0.0, 1.0);
    final corner = Offset(size.width * 0.08, size.height * 0.1);
    final center = corner + Offset((_number.length * 4 - 1) * _dotGap / 2, 5 * _dotGap / 2);
    drawGlow(canvas, _paint, center, 34, _numberHalo, 0.22 * shown);
    for (var i = 0; i < _dots.length; i++) {
      final target = corner + _dots[i] * _dotGap;
      final at = center + (target - center) * gather + Offset(0, 10 * drop * drop);
      final twinkle = 0.75 + 0.25 * sin(t * skyLoopSeconds * 9 + i);
      drawGlow(canvas, _paint, at, 4, _numberHalo, 0.5 * shown * twinkle);
      _paint
        ..shader = null
        ..color = Color.fromRGBO(255, 236, 180, shown * twinkle);
      canvas.drawCircle(at, 1.2, _paint);
    }
  }

  // Cake on the pavement
  @override
  void front(Canvas canvas, Size size, double t) {
    final x = size.width * 0.5;
    final y = size.height - 3;
    final icing = dark ? const Color(0xFFE8DFF0) : const Color(0xFFFFF4F7);
    _paint
      ..shader = null
      ..color = dark ? const Color(0xFF3A3550) : const Color(0xFF5A4A5E);
    canvas.drawRRect(RRect.fromLTRBR(x - 9, y - 7, x + 9, y, const Radius.circular(1.5)), _paint);
    _paint.color = icing;
    canvas.drawRRect(RRect.fromLTRBR(x - 9, y - 8, x + 9, y - 5.6, const Radius.circular(1.2)), _paint);
    _paint.color = dark ? const Color(0xFF4A4466) : const Color(0xFF6D5A72);
    canvas.drawRRect(RRect.fromLTRBR(x - 6, y - 13, x + 6, y - 8, const Radius.circular(1.2)), _paint);
    _paint.color = icing;
    canvas.drawRRect(RRect.fromLTRBR(x - 6, y - 13.6, x + 6, y - 11.6, const Radius.circular(1)), _paint);
    for (var i = 0; i < 3; i++) {
      final candle = x - 4 + i * 4;
      final flame = Offset(candle, y - 18.4);
      final flicker = 0.75 + 0.25 * sin(t * skyLoopSeconds * 9 + i * 2);
      _paint.color = const Color(0xFFE8EEF6);
      canvas.drawRect(Rect.fromLTWH(candle - 0.5, y - 17, 1, 3.6), _paint);
      drawGlow(canvas, _paint, flame, 6, _flameHalo, 0.55 * flicker);
      _paint
        ..shader = null
        ..color = Color.fromRGBO(255, 220, 120, flicker);
      canvas.drawOval(Rect.fromCenter(center: flame, width: 1.8, height: 3 * flicker), _paint);
    }
  }
}
