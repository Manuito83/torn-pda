import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/glow.dart';
import 'package:torn_pda/widgets/menu_header/police_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const _baseHeight = 60.0;
const _opaque = Color(0xFF000000);
const _skyStops = [0.0, 0.36, 0.74, 1.0];

// A celebration's extras over the city
abstract class SkyDecor {
  void back(Canvas canvas, Size size, double t, List<Rect> towers) {}

  void afterTowers(Canvas canvas, Size size, double t, List<Rect> towers) {}

  // Towed by the plane, in plane coordinates
  void banner(Canvas canvas, double fade, double t) {}

  void mid(Canvas canvas, Size size, double t, List<Rect> towers) {}

  // Over the skyline and the cars
  void front(Canvas canvas, Size size, double t) {}
}

class SkyTheme {
  // Top to bottom, four stops
  final List<Color> skyLight;
  final List<Color> skyDark;
  final List<Color> towersLight;
  final List<Color> towersDark;
  final Color fog;

  // Null for no searchlights or no cars
  final Color? beams;
  final (Color, Color)? carLights;

  // Glowing instead of flashing
  final bool steadyCarLights;
  final bool police;
  final bool plane;
  final bool snowcap;

  // Frame shown when motion is reduced
  final double stillTime;
  final SkyDecor Function(bool dark)? decor;

  const SkyTheme({
    required this.skyLight,
    required this.skyDark,
    required this.towersLight,
    required this.towersDark,
    this.fog = const Color(0xFFFFFFFF),
    this.beams = const Color(0xFFFFFFFF),
    this.carLights,
    this.steadyCarLights = false,
    this.police = false,
    this.plane = false,
    this.snowcap = false,
    required this.stillTime,
    this.decor,
  });
}

const citySky = SkyTheme(
  skyLight: [Color(0xFF3F454F), Color(0xFF666E7A), Color(0xFF9AA3AE), Color(0xFFC3CAD2)],
  skyDark: [Color(0xFF0B0D11), Color(0xFF14181E), Color(0xFF20262E), Color(0xFF2C333C)],
  towersLight: [Color(0x598C95A0), Color(0xD9646D79)],
  towersDark: [Color(0x593C4450), Color(0xE6242A32)],
  carLights: (policeRed, policeBlue),
  police: true,
  plane: true,
  stillTime: 0.125,
);

// Everything behind the skyline
class SkyBackPainter extends CustomPainter {
  final ValueListenable<double> clock;
  final bool still;
  final SkyTheme theme;
  final SkyDecor? decor;
  final bool dark;
  final bool extraDark;
  final List<SkyTower> towers;

  SkyBackPainter({
    required this.clock,
    required this.still,
    required this.theme,
    required this.decor,
    required this.dark,
    required this.extraDark,
    required this.towers,
  }) : super(repaint: clock);

  late final _ink = skyInk(dark);
  late final _police = PolicePainter(hull: _ink);
  final _paint = Paint();
  final _path = Path();
  final _plane = SkyPlane();
  late final _banner = decor?.banner;
  late final _fog = glowShader(theme.fog);
  final _rects = <Rect>[];
  final _beamPaths = [Path(), Path(), Path()];
  Size? _size;
  double _towerCap = 0;
  late ui.Shader _sky;
  late ui.Shader _towerShade;
  ui.Shader? _beam;

  @override
  void paint(Canvas canvas, Size size) {
    final t = still ? theme.stillTime : clock.value;
    final area = Offset.zero & size;
    canvas.clipRect(area);
    if (size != _size) _fitTo(size);
    _paint
      ..color = _opaque
      ..shader = _sky;
    canvas.drawRect(area, _paint);
    if (extraDark) {
      _paint
        ..shader = null
        ..color = const Color(0x61000000);
      canvas.drawRect(area, _paint);
    }
    _placeTowers(size, t);
    decor?.back(canvas, size, t, _rects);
    _paint
      ..style = PaintingStyle.fill
      ..color = _opaque
      ..shader = _towerShade;
    canvas.drawPath(_path, _paint);
    decor?.afterTowers(canvas, size, t, _rects);
    if (theme.plane && !still) _paintPlane(canvas, size, t);
    _paintFog(canvas, size, t);
    _paintBeams(canvas, size, t);
    if (theme.police) {
      final helicopter = helicopterAt(t);
      Rect? roof;
      if (helicopter != null) {
        final target = size.width * (helicopter.fromLeft ? 0.14 : 0.86);
        for (final rect in _rects) {
          if (roof == null || (rect.center.dx - target).abs() < (roof.center.dx - target).abs()) roof = rect;
        }
      }
      _police.paint(canvas, size, t, size.height - skylineHeight * 0.7, roof);
    }
    decor?.mid(canvas, size, t, _rects);
  }

  // What only depends on the size
  void _fitTo(Size size) {
    _size = size;
    _sky = ui.Gradient.linear(Offset.zero, Offset(0, size.height), dark ? theme.skyDark : theme.skyLight, _skyStops);
    final grow = ((size.height - _baseHeight) / 260).clamp(0.0, 1.0).toDouble();
    _towerCap = grow < 0.05 ? 0 : min(170.0, size.height * 0.32) * grow;
    _towerShade = ui.Gradient.linear(
      Offset(0, size.height - _towerCap),
      Offset(0, size.height),
      dark ? theme.towersDark : theme.towersLight,
    );
    final beams = theme.beams;
    if (beams == null) return;
    final length = size.height * 1.05;
    final half = length * 0.05 + 5;
    _beam = ui.Gradient.linear(
      Offset.zero,
      Offset(0, -length),
      [beams.withValues(alpha: 0.05 / 0.11), beams, beams.withValues(alpha: 0)],
      const [0, 0.4, 1],
    );
    const spreads = [1.0, 0.62, 0.3];
    for (var i = 0; i < spreads.length; i++) {
      _beamPaths[i]
        ..reset()
        ..moveTo(-3 * spreads[i], 0)
        ..lineTo(-half * spreads[i], -length)
        ..lineTo(half * spreads[i], -length)
        ..lineTo(3 * spreads[i], 0)
        ..close();
    }
  }

  void _placeTowers(Size size, double t) {
    _rects.clear();
    _path.reset();
    if (_towerCap == 0) return;
    const sunk = skylineHeight * 0.5;
    for (final tower in towers) {
      final rect = Rect.fromLTWH(
        tower.x * (size.width + 40) - 20 + 10 * sin(2 * pi * t),
        size.height - sunk - _towerCap * tower.height,
        tower.width * size.width,
        _towerCap * tower.height + sunk,
      );
      _rects.add(rect);
      _path.addRect(rect);
    }
  }

  void _paintPlane(Canvas canvas, Size size, double t) {
    final pass = planePassAt(t);
    if (pass == null) return;
    final travel = size.width + 40;
    final x = pass.rightward ? -20 + travel * pass.progress : size.width + 20 - travel * pass.progress;
    _plane.paint(
      canvas,
      _paint,
      Offset(x, size.height * pass.heightFraction - 10 * pass.progress),
      t,
      rightward: pass.rightward,
      fade: pass.fade,
      ink: _ink,
      banner: _banner,
    );
  }

  // Low fast layer, then wide slow
  void _paintFog(Canvas canvas, Size size, double t) {
    final strength = dark ? 0.38 : 1.0;
    final low = 0.5 - 0.5 * cos(2 * pi * 3 * t + 1);
    final high = 0.5 - 0.5 * cos(2 * pi * 2 * t);
    final lowWidth = size.width * 0.95;
    drawGlow(
      canvas,
      _paint,
      Offset(size.width / 2 - 34 * sin(2 * pi * 3 * t), size.height - skylineHeight - 4),
      lowWidth,
      _fog,
      strength * 0.28 * (0.6 + 0.4 * low),
      squash: min(90.0, size.height * 0.2) / lowWidth,
    );
    final highWidth = size.width * 0.8;
    drawGlow(
      canvas,
      _paint,
      Offset(size.width / 2 + 26 * sin(2 * pi * 2 * t), size.height * 0.62),
      highWidth,
      _fog,
      strength * 0.26 * (0.55 + 0.35 * high),
      squash: size.height * 0.4 / highWidth,
    );
  }

  void _paintBeams(Canvas canvas, Size size, double t) {
    if (_beam == null) return;
    final boost = (0.6 + 0.4 * raidStrength(t)) * (dark ? 0.8 : 1);
    _paint
      ..shader = _beam
      ..color = Color.fromRGBO(255, 255, 255, 0.11 * boost);
    for (var i = 0; i < 2; i++) {
      canvas.save();
      canvas.translate(size.width * (i == 0 ? 0.2 : 0.8), size.height - 4);
      canvas.rotate(beamAngle(t, i));
      for (final path in _beamPaths) {
        canvas.drawPath(path, _paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(SkyBackPainter old) =>
      old.still != still || old.theme != theme || old.decor != decor || old.dark != dark || old.extraDark != extraDark;
}

// Cars and whatever goes over the skyline
class SkyFrontPainter extends CustomPainter {
  final ValueListenable<double> clock;
  final bool still;
  final SkyTheme theme;
  final SkyDecor? decor;
  final bool dark;
  final Color background;

  SkyFrontPainter({
    required this.clock,
    required this.still,
    required this.theme,
    required this.decor,
    required this.dark,
    required this.background,
  }) : super(repaint: clock);

  final _paint = Paint();
  late final _lights = [
    if (theme.carLights case (final left, final right)) ...[
      (left, glowShader(left), -1.0),
      (right, glowShader(right), 1.0),
    ],
  ];
  Size? _size;
  late Rect _veilArea;
  late ui.Shader _veil;

  @override
  void paint(Canvas canvas, Size size) {
    final t = still ? theme.stillTime : clock.value;
    canvas.clipRect(Offset.zero & size);
    if (size != _size) {
      _size = size;
      _veilArea = Rect.fromLTRB(0, size.height * 0.5, size.width, size.height);
      _veil = ui.Gradient.linear(
        _veilArea.topLeft,
        _veilArea.bottomLeft,
        [
          background.withValues(alpha: 0),
          background.withValues(alpha: dark ? 0.22 : 0.19),
          background.withValues(alpha: dark ? 0.32 : 0.25),
        ],
        const [0, 0.62, 1],
      );
    }
    const carWidth = 17.0, carHeight = 5.0;
    for (final car in _lights.isEmpty ? const <PatrolCar>[] : patrolCars) {
      final x = patrolCarX(car, t);
      if (x == null) continue;
      final ground = size.height - 2 - 3 * car.lane;
      final beat = policeBeat(t, offset: car.phase * 2 * pi);
      final glowing = 0.55 + 0.25 * sin(2 * pi * (t * 12 + car.phase));
      final center = Offset(size.width * x, ground - carHeight / 2);
      for (final (_, halo, side) in _lights) {
        final strength = theme.steadyCarLights ? glowing : max(0.0, -side * beat);
        drawGlow(canvas, _paint, Offset(center.dx + side * 7, ground), 20, halo, 0.5 * strength, squash: 0.25);
      }
      _paint
        ..shader = null
        ..color = dark ? const Color(0xFF2A3038) : const Color(0xFF3A414A);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: center, width: carWidth, height: carHeight),
          const Radius.circular(2),
        ),
        _paint,
      );
      for (final (color, halo, side) in _lights) {
        final strength = theme.steadyCarLights ? glowing : max(0.0, -side * beat);
        final light = center + Offset(side * 3.4, -carHeight / 2 - 0.4);
        drawGlow(canvas, _paint, light, 26, halo, 0.8 * strength);
        _paint
          ..shader = null
          ..color = color.withValues(alpha: 0.35 + 0.65 * strength);
        canvas.drawCircle(light, 1.7, _paint);
      }
    }
    decor?.front(canvas, size, t);

    // Soft veil into the menu
    _paint
      ..style = PaintingStyle.fill
      ..color = _opaque
      ..shader = _veil;
    canvas.drawRect(_veilArea, _paint);
  }

  @override
  bool shouldRepaint(SkyFrontPainter old) =>
      old.still != still ||
      old.theme != theme ||
      old.decor != decor ||
      old.dark != dark ||
      old.background != background;
}
