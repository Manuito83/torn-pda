import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/snow_pile.dart';

// Logo snow, street and plow
class SnowScene extends StatefulWidget {
  final GlobalKey logoKey;
  final bool still;

  const SnowScene({super.key, required this.logoKey, this.still = false});

  @override
  State<SnowScene> createState() => _SnowSceneState();
}

class _SnowSceneState extends State<SnowScene> with SingleTickerProviderStateMixin {
  final _random = Random();
  late final _pile = SnowPile(_random);
  late final _street = SnowStreet(_random);
  final _frame = ValueNotifier<int>(0);
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  double _clock = 0;
  Rect? _logo;

  Rect? _findLogo() {
    final logo = widget.logoKey.currentContext?.findRenderObject();
    final scene = context.findRenderObject();
    if (logo is! RenderBox || scene is! RenderBox || !logo.hasSize || !scene.hasSize) return null;
    if (logo.size.isEmpty || scene.size.isEmpty || !scene.size.isFinite) return null;
    return logo.localToGlobal(Offset.zero, ancestor: scene) & logo.size;
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    if (dt < 0.033) return;
    _last = elapsed;
    _advance(min(dt, 0.05));
    _frame.value++;
  }

  void _advance(double dt) {
    final scene = context.findRenderObject();
    final logo = _logo = _findLogo();
    if (logo == null || scene is! RenderBox) return;
    final side = logo.shortestSide;
    final street = scene.size.height - _streetInset;
    _clock += dt;
    _pile
      ..floor = (street - logo.top) / side
      ..ceiling = -logo.top / side
      ..step(dt);
    for (final clump in _pile.landed) {
      _street.add((logo.left + clump.x * side) / scene.size.width, clump.size * side * 1.2);
    }
    _pile.landed.clear();
    _street.step(dt);
  }

  void _placeAfterLayout() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _logo = _findLogo();
      _frame.value++;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _runOrStop();
    _placeAfterLayout();
  }

  @override
  void didUpdateWidget(SnowScene old) {
    super.didUpdateWidget(old);
    _runOrStop();
    _placeAfterLayout();
  }

  void _runOrStop() {
    final run = !widget.still && !MediaQuery.disableAnimationsOf(context);
    if (run && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (!run && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _knock(TapUpDetails details) {
    final logo = _logo;
    if (logo == null || !_ticker.isActive) return;
    _pile.knock((details.localPosition.dx - logo.left) / logo.shortestSide);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.deferToChild,
    onTapUp: _knock,
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _SnowPainter(
          pile: _pile,
          street: _street,
          logo: () => _logo,
          clock: () => _clock,
          running: () => _ticker.isActive,
          repaint: _frame,
        ),
      ),
    ),
  );
}

class _SnowPainter extends CustomPainter {
  final SnowPile pile;
  final SnowStreet street;
  final Rect? Function() logo;
  final double Function() clock;
  final bool Function() running;
  final _paint = Paint();

  _SnowPainter({
    required this.pile,
    required this.street,
    required this.logo,
    required this.clock,
    required this.running,
    super.repaint,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final streetY = size.height - _streetInset;
    _paintStreet(canvas, size, streetY);
    final rect = logo();
    if (rect != null) {
      canvas.save();
      canvas.translate(rect.left, rect.top);
      _paintCap(canvas, pile, rect.shortestSide, _paint);
      canvas.restore();
    }
    _paintPlow(canvas, size, streetY);
  }

  void _paintStreet(Canvas canvas, Size size, double y) {
    final heights = street.heights;
    final step = size.width / (heights.length - 1);
    final top = [for (var i = 0; i < heights.length; i++) Offset(i * step, y - heights[i])];
    final path = Path()..moveTo(0, y + 2);
    path.lineTo(top.first.dx, top.first.dy);
    _smoothThrough(path, top);
    path
      ..lineTo(size.width, y + 2)
      ..close();
    _paint
      ..shader = null
      ..color = _snowWhite;
    canvas.drawPath(path, _paint);
  }

  void _paintPlow(Canvas canvas, Size size, double y) {
    final at = street.plowX;
    if (at == null) return;
    canvas.save();
    canvas.translate(at * size.width, y);
    if (!street.plowRightward) canvas.scale(-1, 1);

    // Snow pushed ahead of the blade
    final berm = min(street.berm * 0.08, 6.0);
    _paint.color = _snowWhite;
    canvas.drawOval(Rect.fromLTRB(1, -berm - 1, 4 + berm * 1.6, 1.5), _paint);

    _paint.color = const Color(0xFFE6A23C);
    canvas.drawRRect(RRect.fromLTRBR(-20, -7, -6, -1, const Radius.circular(1.2)), _paint);
    canvas.drawRRect(RRect.fromLTRBR(-11, -12, -5, -6, const Radius.circular(1)), _paint);
    _paint.color = const Color(0xFFB9C3CD);
    canvas.drawPath(
      Path()
        ..moveTo(-4, -7)
        ..lineTo(1, -8)
        ..lineTo(2, 0.5)
        ..lineTo(-4, -1)
        ..close(),
      _paint,
    );
    _paint.color = const Color(0xFF9FC4E8);
    canvas.drawRect(const Rect.fromLTRB(-10, -11, -6, -8), _paint);
    _paint.color = const Color(0xFF15181C);
    canvas.drawCircle(const Offset(-17, -0.5), 2, _paint);
    canvas.drawCircle(const Offset(-9, -0.5), 2, _paint);

    // Beacon on the roof
    final on = sin(clock() * 9) > 0;
    if (on) {
      _paint.color = const Color(0x55FF9A1E);
      canvas.drawCircle(const Offset(-8, -13), 4, _paint);
    }
    _paint.color = Color.fromRGBO(255, 150, 30, on ? 1 : 0.35);
    canvas.drawCircle(const Offset(-8, -13), 1.1, _paint);
    canvas.restore();
  }

  // Taps only on the snow
  @override
  bool hitTest(Offset position) {
    final rect = logo();
    if (rect == null || !running()) return false;
    final side = rect.shortestSide;
    return Rect.fromLTRB(
      rect.left + 0.12 * side,
      rect.top - 0.12 * side,
      rect.left + 0.88 * side,
      rect.top + 0.08 * side,
    ).contains(position);
  }

  @override
  bool shouldRepaint(_SnowPainter old) => old.pile != pile || old.street != street;
}

const _streetInset = 9.0;
const _snowWhite = Color(0xFFF4F8FC);

void _smoothThrough(Path path, List<Offset> points) {
  for (var i = 1; i < points.length; i++) {
    final middle = Offset.lerp(points[i - 1], points[i], 0.5)!;
    path.quadraticBezierTo(points[i - 1].dx, points[i - 1].dy, middle.dx, middle.dy);
  }
  path.lineTo(points.last.dx, points.last.dy);
}

// Cap and falling clumps, in logo coordinates
void _paintCap(Canvas canvas, SnowPile pile, double side, Paint paint) {
  final base = snowSurface * side;
  final top = [
    for (var i = 0; i < pile.heights.length; i++) Offset(pile.xOf(i) * side, (snowSurface - pile.heights[i]) * side),
  ];
  final bottom = [
    for (var i = pile.heights.length - 1; i >= 0; i--) Offset(pile.xOf(i) * side, base + pile.droopOf(i) * side),
  ];
  final round = side * 0.025;
  final cap = Path()..moveTo(top.first.dx, top.first.dy);
  _smoothThrough(cap, top);
  cap.quadraticBezierTo(top.last.dx + round, (top.last.dy + bottom.first.dy) / 2, bottom.first.dx, bottom.first.dy);
  _smoothThrough(cap, bottom);
  cap.quadraticBezierTo(top.first.dx - round, (top.first.dy + bottom.last.dy) / 2, top.first.dx, top.first.dy);
  cap.close();

  paint.shader = null;
  for (final flake in pile.flakes) {
    paint.color = Color.fromRGBO(255, 255, 255, flake.alpha);
    canvas.drawCircle(Offset(pile.flakeX(flake) * side, flake.y * side), flake.size * side, paint);
  }

  paint
    ..shader = null
    ..color = const Color(0x40000000);
  canvas.drawPath(cap.shift(Offset(0, side * 0.012)), paint);
  final highest = (snowSurface - pile.heights.reduce(max)) * side;
  paint
    ..color = const Color(0xFFFFFFFF)
    ..shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFFFFFF), Color(0xFFDDE6F0)],
    ).createShader(Rect.fromLTRB(0, highest, side, base + side * 0.06));
  canvas.drawPath(cap, paint);

  paint
    ..shader = null
    ..color = _snowWhite;
  for (final clump in pile.clumps) {
    canvas.drawCircle(Offset(clump.x * side, clump.y * side), clump.size * side, paint);
  }
}
