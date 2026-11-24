import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const slashWednesdaySky = SkyTheme(
  skyLight: [Color(0xFF3E4E52), Color(0xFF62777C), Color(0xFF9CB2B6), Color(0xFFCCDCDE)],
  skyDark: [Color(0xFF050B0C), Color(0xFF0B1618), Color(0xFF132326), Color(0xFF1C2F33)],
  towersLight: [Color(0x54789196), Color(0xDB4E6468)],
  towersDark: [Color(0x5428464C), Color(0xEB142428)],
  fog: Color(0xFFE1FAFA),
  beams: Color(0xFFDCFFFA),
  plane: true,
  stillTime: 0.07,
  decor: SlashWednesdayDecor.new,
);

const _hospitals = [0.12, 0.5, 0.88];
const _ambulances = [
  PatrolCar(crossings: 5, rightward: true, phase: 0.2, lane: 0),
  PatrolCar(crossings: 4, rightward: false, phase: 0.7, lane: 1),
];
const _red = Color(0xFFE53935);
const _white = Color(0xFFFFFFFF);
const _sirenRed = Color(0xFFFF4040);

class SlashWednesdayDecor extends SkyDecor {
  final bool dark;

  SlashWednesdayDecor(this.dark);

  final _paint = Paint();
  final _cross = crossPath();
  final _signHalo = glowShader(const Color(0xFFFF4646));
  final _redHalo = glowShader(const Color(0xFFFF3C3C));
  final _whiteHalo = glowShader(_white);
  final _van = Path()
    ..addRRect(RRect.fromLTRBR(-9, -8, 3, -1, const Radius.circular(1)))
    ..addRRect(RRect.fromLTRBR(2, -5.5, 8, -1, const Radius.circular(1.4)));

  @override
  void afterTowers(Canvas canvas, Size size, double t, List<Rect> towers) {
    for (var i = 0; i < _hospitals.length; i++) {
      final tower = towerNear(towers, size.width * _hospitals[i]);
      if (tower == null) return;
      final at = Offset(tower.center.dx, tower.top - 7);
      final pulse = 0.75 + 0.25 * sin(2 * pi * 14 * t + i * 2);
      drawGlow(canvas, _paint, at, 14, _signHalo, 0.32 * pulse);
      _paint
        ..shader = null
        ..color = _red.withValues(alpha: pulse);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: at, width: 10, height: 10), const Radius.circular(1.6)),
        _paint,
      );
      _paint.color = _white;
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(3.6);
      canvas.drawPath(_cross, _paint);
      canvas.restore();
    }
  }

  @override
  void front(Canvas canvas, Size size, double t) {
    for (final ambulance in _ambulances) {
      final along = patrolCarX(ambulance, t);
      if (along == null) continue;
      final x = size.width * along;
      final ground = size.height - 2 - 3 * ambulance.lane;
      final beat = policeBeat(t * 1.6, offset: ambulance.phase * 2 * pi);
      drawGlow(canvas, _paint, Offset(x - 3, ground - 9), 24, _redHalo, 0.45 * max(0.0, beat));
      drawGlow(canvas, _paint, Offset(x + 3, ground - 9), 24, _whiteHalo, 0.35 * max(0.0, -beat));
      canvas.save();
      canvas.translate(x, ground);
      if (!ambulance.rightward) canvas.scale(-1, 1);
      _paint
        ..shader = null
        ..color = dark ? const Color(0xFFE4E8EC) : const Color(0xFFF4F6F8);
      canvas.drawPath(_van, _paint);
      _paint.color = _red;
      canvas.drawRect(const Rect.fromLTWH(-9, -4.4, 17, 1.1), _paint);
      canvas.save();
      canvas.translate(-3.5, -6);
      canvas.scale(1.6);
      canvas.drawPath(_cross, _paint);
      canvas.restore();
      _paint.color = const Color(0xE63C5064);
      canvas.drawRect(const Rect.fromLTWH(4.2, -5, 2.6, 1.8), _paint);
      _paint.color = const Color(0xFF1B1F26);
      canvas.drawCircle(const Offset(-6, -0.6), 1.5, _paint);
      canvas.drawCircle(const Offset(5, -0.6), 1.5, _paint);
      // Roof lights swap on the beat
      _paint.color = beat > 0 ? _sirenRed : _white;
      canvas.drawRect(const Rect.fromLTWH(-6, -9.4, 2.4, 1.4), _paint);
      _paint.color = beat > 0 ? _white : _sirenRed;
      canvas.drawRect(const Rect.fromLTWH(-2.4, -9.4, 2.4, 1.4), _paint);
      canvas.restore();
    }
  }
}
