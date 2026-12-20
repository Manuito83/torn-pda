import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/watched_logo_mood.dart';
import 'package:torn_pda/widgets/menu_header/awareness_week.dart';
import 'package:torn_pda/widgets/menu_header/logo_layer.dart';

// Eyes under the brim, in logo sides
const _eyes = [Offset(0.448, 0.415), Offset(0.552, 0.415)];
const _face = Rect.fromLTRB(0.34, 0.3, 0.58, 0.56);

// Searchlight catches the man in the hat
class WatchedLogo extends StatefulWidget {
  final GlobalKey logoKey;
  final ValueListenable<double> skyClock;
  final bool still;

  const WatchedLogo({super.key, required this.logoKey, required this.skyClock, this.still = false});

  @override
  State<WatchedLogo> createState() => _WatchedLogoState();
}

class _WatchedLogoState extends State<WatchedLogo> with SingleTickerProviderStateMixin, LogoLayer {
  final _mood = WatchedLogoMood(Random());
  Offset? _spot;

  @override
  GlobalKey get logoKey => widget.logoKey;

  @override
  bool get still => widget.still;

  @override
  void advance(double dt) {
    final scene = this.scene;
    final logo = this.logo;
    if (logo == null || scene == null) return;
    final spot = _spot = awarenessSpotlight(scene.size, widget.skyClock.value);
    _mood.step(dt, caught: logo.inflate(logo.shortestSide * 0.05).contains(spot));
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.deferToChild,
    onTap: () {
      if (ticker.isActive) _mood.startle();
    },
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _WatchedPainter(
          mood: _mood,
          logo: () => logo,
          spot: () => _spot,
          running: () => ticker.isActive,
          repaint: frame,
        ),
      ),
    ),
  );
}

class _WatchedPainter extends CustomPainter {
  final WatchedLogoMood mood;
  final Rect? Function() logo;
  final Offset? Function() spot;
  final bool Function() running;
  final _paint = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  _WatchedPainter({required this.mood, required this.logo, required this.spot, required this.running, super.repaint});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = logo();
    if (rect == null) return;
    final side = rect.shortestSide;
    final light = spot();

    if (mood.lit > 0 && light != null) {
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(rect.deflate(side * 0.12), Radius.circular(side * 0.12)));
      _paint.shader = RadialGradient(
        colors: [Color.fromRGBO(255, 250, 225, 0.45 * mood.lit), const Color(0x00FFFAE1)],
      ).createShader(Rect.fromCircle(center: light, radius: side * 0.55));
      canvas.drawCircle(light, side * 0.55, _paint);
      _paint.shader = null;
      canvas.restore();
    }

    for (final eye in _eyes) {
      final at = rect.topLeft + eye * side;
      final width = side * 0.045;
      if (mood.shut > 0.5) {
        _line
          ..strokeWidth = side * 0.008
          ..color = const Color(0xE6FFF6D7);
        canvas.drawLine(at.translate(-width / 2, 0), at.translate(width / 2, 0), _line);
        continue;
      }
      final open = mood.blinking ? 0.1 : 0.55 + 0.45 * mood.wide;
      _paint.color = const Color(0xE6FFF6D7);
      canvas.drawOval(Rect.fromCenter(center: at, width: width, height: width * 0.66 * open), _paint);
      if (mood.blinking) continue;
      final look = light == null ? Offset.zero : Offset.fromDirection((light - at).direction, side * 0.01);
      _paint.color = const Color(0xFF12151A);
      canvas.drawCircle(at + Offset(look.dx, look.dy * 0.5), side * (0.009 - 0.003 * mood.wide), _paint);
    }

    if (mood.alarm > 0) _paintAlarm(canvas, rect.topCenter.translate(side * 0.3, -side * 0.02), side);
  }

  void _paintAlarm(Canvas canvas, Offset at, double side) {
    final pop = Curves.easeOutBack.transform((mood.alarm * 3).clamp(0.0, 1.0));
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(pop);
    _paint.color = const Color(0xFFFFD54F);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-side * 0.018, -side * 0.16, side * 0.036, side * 0.1),
        Radius.circular(side * 0.018),
      ),
      _paint,
    );
    canvas.drawCircle(Offset(0, -side * 0.025), side * 0.02, _paint);
    canvas.restore();
  }

  // Taps only on the face
  @override
  bool hitTest(Offset position) {
    final rect = logo();
    if (rect == null || !running()) return false;
    final side = rect.shortestSide;
    return Rect.fromLTRB(
      rect.left + _face.left * side,
      rect.top + _face.top * side,
      rect.left + _face.right * side,
      rect.top + _face.bottom * side,
    ).contains(position);
  }

  @override
  bool shouldRepaint(_WatchedPainter old) => old.mood != mood;
}
