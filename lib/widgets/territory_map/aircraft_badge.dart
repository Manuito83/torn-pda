import 'dart:math';

import 'package:material_ui/material_ui.dart';

const _rideRadius = 15.0;
const _redTip = Color(0xFFD8342F);

// Right halves, nose along +x
const _fuselage = [(1.0, 0.0), (0.7, 0.14), (0.2, 0.17), (-0.7, 0.09), (-1.0, 0.07)];
const _wing = [(0.3, 0.1), (0.12, 1.1), (-0.08, 1.1), (-0.05, 0.1)];
const _tail = [(-0.72, 0.08), (-0.88, 0.42), (-1.0, 0.42), (-0.98, 0.08)];
const _tip = [(0.16, 0.88), (0.12, 1.1), (-0.08, 1.1), (-0.07, 0.88)];

Path _mirrored(List<(double, double)> right) {
  final points = [for (final (x, y) in right) Offset(x, -y), for (final (x, y) in right.reversed) Offset(x, y)];
  return Path()..addPolygon(points, true);
}

class AircraftSilhouette {
  late final body = _mirrored(_fuselage)
    ..addPath(_mirrored(_wing), Offset.zero)
    ..addPath(_mirrored(_tail), Offset.zero);
  late final tips = Path()
    ..addPolygon([for (final (x, y) in _tip) Offset(x, y)], true)
    ..addPolygon([for (final (x, y) in _tip) Offset(x, -y)], true);

  final _white = Paint()..color = Colors.white;
  final _red = Paint()..color = _redTip;
  final _shadow = Paint()
    ..color = const Color(0x66000000)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.12);

  // noseAngle is the map angle
  void paint(Canvas canvas, Offset centre, double radius, double noseAngle) {
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..save()
      ..translate(radius * 0.12, radius * 0.18)
      ..rotate(noseAngle)
      ..scale(radius)
      ..drawPath(body, _shadow)
      ..restore()
      ..rotate(noseAngle)
      ..scale(radius)
      ..drawPath(body, _white)
      ..drawPath(tips, _red)
      ..restore();
  }
}

class AircraftBadge extends StatelessWidget {
  const AircraftBadge({super.key, required this.angle, required this.silhouette});

  // Screen angle, 0 up, clockwise
  final double angle;
  final AircraftSilhouette silhouette;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size.square(_rideRadius * 2.6), painter: _BadgePainter(angle - pi / 2, silhouette));
}

class _BadgePainter extends CustomPainter {
  _BadgePainter(this.noseAngle, this.silhouette);

  final double noseAngle;
  final AircraftSilhouette silhouette;

  @override
  void paint(Canvas canvas, Size size) => silhouette.paint(canvas, size.center(Offset.zero), _rideRadius, noseAngle);

  @override
  bool shouldRepaint(_BadgePainter old) => old.noseAngle != noseAngle;
}
