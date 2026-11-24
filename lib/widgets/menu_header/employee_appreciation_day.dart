import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const employeeAppreciationDaySky = SkyTheme(
  skyLight: [Color(0xFF44505F), Color(0xFF6C7A8C), Color(0xFFA6B2C0), Color(0xFFD2D9E1)],
  skyDark: [Color(0xFF080B12), Color(0xFF111826), Color(0xFF1C2636), Color(0xFF263244)],
  towersLight: [Color(0x598291A5), Color(0xE0546274)],
  towersDark: [Color(0x59324054), Color(0xEB1C2430)],
  beams: null,
  carLights: (Color(0xFFFFECC8), Color(0xFFFF5A4A)),
  steadyCarLights: true,
  plane: true,
  stillTime: 0.3,
  decor: EmployeeAppreciationDayDecor.new,
);

const _officeShare = 0.62;
const _officeLights = [Color(0xFFE1EEFF), Color(0xFFCDE1FA), Color(0xFFFFF4D6)];

typedef _Sheet = ({double x, int loops, double phase, double sway, int spin});

List<_Sheet> _sheets() {
  final random = Random(307);
  return [
    for (var i = 0; i < 10; i++)
      (
        x: random.nextDouble(),
        loops: 1 + random.nextInt(2),
        phase: random.nextDouble(),
        sway: random.nextDouble() * 2 * pi,
        spin: 1 + random.nextInt(3),
      ),
  ];
}

void _carryBriefcase(Canvas canvas, Paint paint, double step) {
  final swing = 0.3 * step;
  canvas.drawLine(const Offset(0, -4.6), Offset(1.6, -3.2 + swing), paint);
  paint.style = PaintingStyle.fill;
  canvas.drawRect(Rect.fromLTWH(0.6, -3.1 + swing, 2.8, 2), paint);
  canvas.drawRect(Rect.fromLTWH(1.5, -3.6 + swing, 1, 0.5), paint);
}

class EmployeeAppreciationDayDecor extends SkyDecor {
  final bool dark;

  EmployeeAppreciationDayDecor(this.dark);

  final _paint = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.9;
  final _offices = TowerWindows(_officeShare);
  final _papers = _sheets();
  final _commuters = skyWalkers(9, 303);
  final _case = RRect.fromRectAndRadius(const Rect.fromLTWH(-4, -2.4, 8, 5.4), const Radius.circular(0.8));
  final _handle = RRect.fromRectAndRadius(const Rect.fromLTWH(-1.6, -4, 3.2, 2), const Radius.circular(0.6));

  @override
  void afterTowers(Canvas canvas, Size size, double t, List<Rect> towers) =>
      _offices.paint(canvas, _paint, size, towers, t, _officeLights, dark ? 0.75 : 0.55);

  @override
  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {
    for (var i = 0; i < _papers.length; i++) {
      final paper = _papers[i];
      final drift = fallingAt(
        size,
        t,
        x: paper.x,
        loops: paper.loops,
        phase: paper.phase,
        sway: paper.sway,
        floor: size.height - skylineHeight,
      );
      final fall = drift.progress;
      final alpha = skyFade(fall, 0.1, 0.15) * (dark ? 0.75 : 0.9);
      canvas.save();
      if (i % 3 == 0) {
        final leather = Color.fromRGBO(150, 96, 52, alpha);
        canvas.translate(drift.at.dx, drift.at.dy);
        canvas.rotate(0.3 * sin(2 * pi * fall * 2 + paper.sway));
        canvas.drawRRect(_case, _paint..color = leather);
        canvas.drawRRect(_handle, _line..color = leather);
        _paint.color = Color.fromRGBO(230, 200, 120, alpha);
        canvas.drawRect(const Rect.fromLTWH(-0.6, -0.4, 1.2, 1), _paint);
      } else {
        canvas.translate(drift.at.dx + 20 * fall, drift.at.dy);
        canvas.rotate(paper.sway + 2 * pi * paper.spin * fall);
        canvas.scale(1, cos(2 * pi * 2 * fall + paper.sway));
        _paint.color = Color.fromRGBO(250, 250, 245, alpha);
        canvas.drawRect(const Rect.fromLTWH(-2, -2.6, 4, 5.2), _paint);
        _paint.color = Color.fromRGBO(120, 130, 150, alpha);
        canvas.drawRect(const Rect.fromLTWH(-1.3, -1.6, 2.6, 0.4), _paint);
        canvas.drawRect(const Rect.fromLTWH(-1.3, -0.4, 2.6, 0.4), _paint);
        canvas.drawRect(const Rect.fromLTWH(-1.3, 0.8, 1.8, 0.4), _paint);
      }
      canvas.restore();
    }
  }

  @override
  void front(Canvas canvas, Size size, double t) =>
      paintWalkers(canvas, size, t, _commuters, _paint, dark: dark, carry: _carryBriefcase);
}
