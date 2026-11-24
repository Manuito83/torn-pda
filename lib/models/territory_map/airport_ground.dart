import 'dart:math' as math;
import 'dart:ui';

import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/airport_buildings.dart';

const _taxiwayGrey = Color(0xFF5C6065);
const _apronGrey = Color(0xFF7E817E);
const _runwayGrey = Color(0xFF34373B);
const _paintWhite = Color(0xFFEBEBE6);
const _paintYellow = Color(0xFFE2A21A);
const _fenceGrey = Color(0xFFB9C0C7);

// Pixels per map unit
const _linesFrom = 0.3;
const _marksFrom = 0.9;
const _taxiLinesFrom = 0.7;
const _standsFrom = 1.2;
const _fenceFrom = 0.9;
const _postsFrom = 2.5;
const _carsFrom = 1.0;

// Wide enough to hide the base runway
const _shoulder = 2.2;
const _overrun = 14.0;

const _linkWidth = 12.0;
const _taxiLine = 0.6;
const _fenceLine = 0.7;
const _postEvery = 12.0;
const _post = 1.6;
const _carGrow = 2.4;

final class GroundLayer {
  const GroundLayer(this.color, this.fromScale, this.shapes);

  final Color color;
  final double fromScale;

  // Convex, in map units
  final List<List<Offset>> shapes;
}

final class AirportGroundPlan {
  AirportGroundPlan(List<GroundLayer> layers)
    : layers = [
        for (final layer in layers) GroundLayer(layer.color, layer.fromScale, layer.shapes.map(_sameTurn).toList()),
      ],
      bounds = _boundsOf(layers);

  // Paint order, bottom first
  final List<GroundLayer> layers;
  final Rect bounds;
}

// Overlaps of opposite turn would punch holes
List<Offset> _sameTurn(List<Offset> shape) {
  var area = 0.0;
  for (var i = 0; i < shape.length; i++) {
    final a = shape[i], b = shape[(i + 1) % shape.length];
    area += a.dx * b.dy - b.dx * a.dy;
  }
  return area < 0 ? shape.reversed.toList() : shape;
}

Rect _boundsOf(List<GroundLayer> layers) {
  Rect? box;
  for (final layer in layers) {
    for (final shape in layer.shapes) {
      for (final at in shape) {
        final spot = Rect.fromLTWH(at.dx, at.dy, 0, 0);
        box = box?.expandToInclude(spot) ?? spot;
      }
    }
  }
  return box ?? Rect.zero;
}

// Zero for a point
Offset _heading(Offset way) => way.distance == 0 ? Offset.zero : way / way.distance;

List<Offset> _band(Offset a, Offset b, double width, {double cap = 0}) {
  final along = _heading(b - a), side = Offset(-along.dy, along.dx) * (width / 2);
  final from = a - along * cap, to = b + along * cap;
  return [from - side, to - side, to + side, from + side];
}

List<List<Offset>> _bands(List<TaxiSegment> strips) => [
  for (final s in strips) _band(Offset(s.x0, s.z0), Offset(s.x1, s.z1), s.width),
];

// Joined quads along a line
List<List<Offset>> groundRibbon(List<Offset> line, double width) {
  final left = <Offset>[], right = <Offset>[];
  for (var i = 0; i < line.length; i++) {
    final way = line[math.min(i + 1, line.length - 1)] - line[math.max(i - 1, 0)];
    if (way.distance < 1e-6) continue;
    final side = Offset(-way.dy, way.dx) / way.distance * (width / 2);
    left.add(line[i] + side);
    right.add(line[i] - side);
  }
  return [
    for (var i = 1; i < left.length; i++) [left[i - 1], left[i], right[i], right[i - 1]],
  ];
}

// Keeps the side before the limit
List<Offset> clipGroundShape(List<Offset> shape, Offset normal, double limit) {
  double over(Offset at) => at.dx * normal.dx + at.dy * normal.dy - limit;
  if (shape.every((at) => over(at) <= 0)) return shape;
  final out = <Offset>[];
  for (var i = 0; i < shape.length; i++) {
    final a = shape[i], b = shape[(i + 1) % shape.length], da = over(a), db = over(b);
    if (da <= 0) out.add(a);
    if ((da < 0 && db > 0) || (da > 0 && db < 0)) out.add(Offset.lerp(a, b, da / (da - db))!);
  }
  return out.length < 3 ? const [] : out;
}

List<List<Offset>> _fencePosts(List<Offset> line) {
  final posts = <List<Offset>>[];
  for (var i = 1; i < line.length; i++) {
    final a = line[i - 1], b = line[i], spans = math.max(1, ((b - a).distance / _postEvery).round());
    for (var s = 0; s < spans; s++) {
      final at = Offset.lerp(a, b, s / spans)!;
      posts.add(_band(at - const Offset(_post / 2, 0), at + const Offset(_post / 2, 0), _post));
    }
  }
  return posts;
}

// Across the nose end of a stand
List<Offset> _stopBar(Offset entry, Offset nose, double length) {
  final way = _heading(nose - entry), side = Offset(-way.dy, way.dx) * (length / 2);
  return _band(nose - side, nose + side, _taxiLine);
}

List<Offset> _points(List<double> flat) => [for (var i = 0; i + 1 < flat.length; i += 2) Offset(flat[i], flat[i + 1])];

Color _rgb(List<double> c) => Color.from(alpha: 1, red: c[0], green: c[1], blue: c[2]);

AirportGroundPlan? airportGroundPlan(World world) {
  final ground = airportGround(world);
  return ground == null ? null : groundPlanOf(ground);
}

AirportGroundPlan groundPlanOf(AirportGround ground) {
  final strips = [for (final r in ground.runways) (Offset(r.ax, r.ay), Offset(r.bx, r.by), r.width)];
  final link = [for (final (x, z) in ground.hangarLink) Offset(x, z)], fence = _points(ground.fence);
  final ways = [for (final s in ground.taxiways) (Offset(s.x0, s.z0), Offset(s.x1, s.z1), s.width)];
  final stands = [for (final s in ground.stands) (Offset(s.x0, s.z0), Offset(s.x1, s.z1), s.width)];
  final apron = _points(ground.apron);
  final cars = <Color, List<List<Offset>>>{};
  for (final (i, paint) in ground.carPaints.indexed) {
    (cars[_rgb(paint)] ??= []).add(blockCorners(ground.cars[i], grow: _carGrow));
  }
  return AirportGroundPlan([
    GroundLayer(_taxiwayGrey, 0, [
      for (final (a, b, width) in strips) _band(a, b, width * _shoulder, cap: _overrun),
      for (final pad in ground.pads) _points(pad),
      for (final (a, b, width) in ways) _band(a, b, width, cap: width / 2),
      ...groundRibbon(link, _linkWidth),
    ]),
    GroundLayer(_apronGrey, 0, [apron]),
    GroundLayer(_paintYellow, _taxiLinesFrom, [
      for (final (a, b, _) in ways) _band(a, b, _taxiLine),
      ...groundRibbon(link, _taxiLine),
      if (apron.length > 1) _band(apron[0], apron[1], _taxiLine),
    ]),
    GroundLayer(_paintYellow, _standsFrom, [
      for (final (entry, nose, bar) in stands) ...[_band(entry, nose, _taxiLine), _stopBar(entry, nose, bar)],
    ]),
    GroundLayer(_runwayGrey, 0, [for (final (a, b, width) in strips) _band(a, b, width)]),
    GroundLayer(_paintWhite, _linesFrom, _bands(ground.runwayLines)),
    GroundLayer(_paintWhite, _marksFrom, _bands(ground.runwayMarks)),
    GroundLayer(_fenceGrey, _fenceFrom, groundRibbon(fence, _fenceLine)),
    GroundLayer(_fenceGrey, _postsFrom, _fencePosts(fence)),
    for (final MapEntry(key: paint, value: shapes) in cars.entries) GroundLayer(paint, _carsFrom, shapes),
    if (ground.cabs.isNotEmpty)
      GroundLayer(_rgb(ground.carGlass), _carsFrom, [for (final cab in ground.cabs) blockCorners(cab, grow: _carGrow)]),
  ]);
}
