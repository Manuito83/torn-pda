import 'package:flutter_test/flutter_test.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/airport_buildings.dart';
import 'package:torn_pda/models/territory_map/parked_aircraft.dart';

AirportBlock _shed(double x, double z) => AirportBlock(x, z, 0, 16, 9, 0, 9, vault: 3);

double _area(List<Offset> ring) {
  var sum = 0.0;
  for (var i = 0; i < ring.length; i++) {
    final a = ring[i], b = ring[(i + 1) % ring.length];
    sum += a.dx * b.dy - b.dx * a.dy;
  }
  return sum.abs() / 2;
}

void main() {
  group('airport buildings', () {
    final airport = airportBuildings(
      AirportPlan(
        tower: const [
          AirportBlock(0, 300, 0, 11, 11, 0, 9),
          AirportBlock(0, 300, 0, 6, 6, 0, 60),
          AirportBlock(0, 300, 0, 2, 2, 0, 63),
        ],
        terminal: const AirportSlab([0, 200, 0, 260, 20, 260, 20, 220, 60, 220, 60, 200], 0, 12),
        hangars: [_shed(180, 0), _shed(900, 0), _shed(100, 0), _shed(20, 0)],
      ),
      const Offset(105, 4),
    );

    test('the shed nearest the spot is Hangar 3', () {
      expect(airportHangar3(airport)!.centre.dx, 100);
      expect(airport.where((b) => b.kind == AirportKind.hangar), hasLength(3));
    });

    test('the terminal covers its outline, not its box', () {
      final terminal = airport.singleWhere((b) => b.kind == AirportKind.terminal);
      expect(terminal.centre, const Offset(30, 230));
      expect(terminal.top, closeTo(4, 1e-9));
      expect(terminal.covers(const Offset(10, 250)), isTrue);
      expect(terminal.covers(const Offset(50, 210)), isTrue);
      expect(terminal.covers(const Offset(50, 250)), isFalse);
      expect(terminal.roof, hasLength(12));
    });

    test('terminal walls face out', () {
      final outline = airport.singleWhere((b) => b.kind == AirportKind.terminal).outline;
      for (var i = 0; i < outline.length; i++) {
        final a = outline[i], b = outline[(i + 1) % outline.length], mid = (a + b) / 2;
        final out = Offset(b.dy - a.dy, a.dx - b.dx) / (b - a).distance;
        expect(airport.first.covers(mid + out), isFalse, reason: 'edge $i');
        expect(airport.first.covers(mid - out), isTrue, reason: 'edge $i');
      }
    });

    test('the cup lies on the apron in front of the door', () {
      final cup = boardsCupAt(airport, const BoardsHangar([], Offset(20, 0)))!;
      expect(cup, const Offset(20, 25));
      expect(airport.any((b) => b.covers(cup)), isFalse);
      expect(boardsCupAt(airport, const BoardsHangar([], Offset(500, 500))), isNull);
    });
  });

  test('the hall stands on the terminal roof', () {
    final terminal = airportBuildings(
      const AirportPlan(
        tower: [],
        terminal: AirportSlab([0, 200, 0, 260, 60, 260, 60, 200], 0, 12, hall: AirportBlock(30, 230, 0, 20, 8, 0, 18)),
        hangars: [],
      ),
      Offset.zero,
    ).single;
    final hall = terminal.blocks.last;
    expect(terminal.floorOf(hall), closeTo(4, 1e-9));
    expect(terminal.top, closeTo(6, 1e-9));
    expect(terminal.outlined(hall), isFalse);
  });

  test('the door glows only in full night, outside works', () {
    expect(hangarDoorLit(dark: 1, underWorks: false), isTrue);
    expect(hangarDoorLit(dark: 0.9, underWorks: false), isFalse);
    expect(hangarDoorLit(dark: 1, underWorks: true), isFalse);
  });

  test('corners follow the block when it is turned', () {
    final ring = blockCorners(const AirportBlock(10, 20, 3.141592653589793 / 2, 5, 2, 0, 3));
    expect(ring[0].dx, closeTo(12, 1e-9));
    expect(ring[0].dy, closeTo(15, 1e-9));
    expect(ring[2].dx, closeTo(8, 1e-9));
    expect(ring[2].dy, closeTo(25, 1e-9));
  });

  test('a swept square covers the strip between', () {
    const square = [Offset.zero, Offset(1, 0), Offset(1, 1), Offset(0, 1)];
    final swept = sweptRing(square, const Offset(1, 1));
    expect(swept, hasLength(6));
    expect(_area(swept), closeTo(3, 1e-9));
    expect(_area(sweptRing(square, const Offset(2, 0))), closeTo(3, 1e-9));
  });

  group('tower touch', () {
    test('reaches like a marker while small', () {
      expect(towerTouched(toTower: parkedTouchRadius - 1, foot: 11, scale: aircraftLabelScale), isTrue);
      expect(towerTouched(toTower: parkedTouchRadius + 1, foot: 11, scale: aircraftLabelScale), isFalse);
    });

    test('covers the whole foot once zoomed in', () {
      expect(towerTouched(toTower: 40, foot: 11, scale: 4), isTrue);
      expect(towerTouched(toTower: 45, foot: 11, scale: 4), isFalse);
    });

    test('is never drawn under its minimum size', () {
      expect(towerGrow(11, 0.4) * 22 * 0.4, closeTo(towerMinSide, 1e-9));
      expect(towerGrow(11, 3), 1);
    });
  });
}
