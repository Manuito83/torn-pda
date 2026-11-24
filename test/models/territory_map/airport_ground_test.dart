import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/airport_ground.dart';

const _square = [Offset(0, 0), Offset(10, 0), Offset(10, 10), Offset(0, 10)];

double _turn(List<Offset> shape) {
  var sum = 0.0;
  for (var i = 0; i < shape.length; i++) {
    final a = shape[i], b = shape[(i + 1) % shape.length];
    sum += a.dx * b.dy - b.dx * a.dy;
  }
  return sum;
}

const _cream = [0.75, 0.75, 0.5], _navy = [0.25, 0.25, 0.5];

AirportGroundPlan _plan({List<TaxiSegment> marks = const []}) => groundPlanOf(
  AirportGround(
    runways: const [Runway(name: '11L/29R', ax: 0, ay: 0, bx: 600, by: 0, width: 23, elevation: 0)],
    taxiways: const [TaxiSegment(300, 12, 300, 80)],
    hangarLink: const [(100, -12), (100, -60), (140, -90)],
    apron: const [200, 80, 400, 80, 400, 140, 200, 140],
    pads: const [],
    stands: const [TaxiSegment(300, 80, 300, 130, width: 9)],
    fence: const [150, 150, 450, 150],
    cars: const [
      AirportBlock(250, 100, 0, 0.8, 0.3, 0, 0.3),
      AirportBlock(260, 100, 0, 0.8, 0.3, 0, 0.3),
      AirportBlock(270, 100, 0, 0.8, 0.3, 0, 0.3),
    ],
    carPaints: const [_cream, _navy, _cream],
    runwayMarks: marks,
  ),
);

void main() {
  group('clipping', () {
    test('keeps the side before the limit', () {
      final half = clipGroundShape(_square, const Offset(1, 0), 4);
      expect(half, hasLength(4));
      expect(half.every((at) => at.dx <= 4 + 1e-9), isTrue);
      expect(half.where((at) => (at.dx - 4).abs() < 1e-9), hasLength(2));
    });

    test('a corner cut leaves five points', () {
      expect(clipGroundShape(_square, const Offset(1, 1), 15), hasLength(5));
    });

    test('nothing is left beyond the limit', () {
      expect(clipGroundShape(_square, const Offset(1, 0), -1), isEmpty);
    });

    test('a shape before the limit is not copied', () {
      expect(clipGroundShape(_square, const Offset(1, 0), 20), same(_square));
    });
  });

  test('a ribbon has no gap at a bend', () {
    final quads = groundRibbon(const [Offset(0, 0), Offset(10, 0), Offset(10, 10)], 2);
    expect(quads, hasLength(2));
    expect(quads[0][1], quads[1][0]);
    expect(quads[0][2], quads[1][3]);
  });

  test('overlapping shapes turn the same way', () {
    final plan = AirportGroundPlan([
      GroundLayer(const Color(0xFF000000), 0, [_square, _square.reversed.toList()]),
    ]);
    final turns = plan.layers.single.shapes.map(_turn);
    expect(turns.every((turn) => turn > 0), isTrue);
  });

  group('plan', () {
    test('the bounds take in the fence', () {
      final plan = _plan();
      expect(plan.bounds.contains(const Offset(449, 149)), isTrue);
      expect(plan.bounds.contains(const Offset(100, -59)), isTrue);
    });

    test('cars of one paint share a layer', () {
      final cream = Color.from(alpha: 1, red: _cream[0], green: _cream[1], blue: _cream[2]);
      final navy = Color.from(alpha: 1, red: _navy[0], green: _navy[1], blue: _navy[2]);
      final layers = _plan().layers;
      expect(layers.singleWhere((l) => l.color == cream).shapes, hasLength(2));
      expect(layers.singleWhere((l) => l.color == navy).shapes, hasLength(1));
    });

    test('a mark without length breaks nothing', () {
      final plan = _plan(marks: const [TaxiSegment(40, 3, 40, 3, width: 1)]);
      final points = plan.layers.expand((l) => l.shapes).expand((shape) => shape);
      expect(points.every((at) => at.isFinite), isTrue);
      expect(plan.bounds.isFinite, isTrue);
    });
  });
}
