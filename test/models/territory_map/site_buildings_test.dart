import 'package:flutter_test/flutter_test.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/site_buildings.dart';
import 'package:torn_pda/models/territory_map/parked_rig.dart';

SiteBlock _shed(double x, double z) => SiteBlock(x, z, 0, 16, 9, 0, 9, vault: 3);

double _area(List<Offset> ring) {
  var sum = 0.0;
  for (var i = 0; i < ring.length; i++) {
    final a = ring[i], b = ring[(i + 1) % ring.length];
    sum += a.dx * b.dy - b.dx * a.dy;
  }
  return sum.abs() / 2;
}

void main() {
  group('site buildings', () {
    final site = siteBuildings(
      SitePlan(
        mast: const [
          SiteBlock(0, 300, 0, 11, 11, 0, 9),
          SiteBlock(0, 300, 0, 6, 6, 0, 60),
          SiteBlock(0, 300, 0, 2, 2, 0, 63),
        ],
        terminal: const SiteSlab([0, 200, 0, 260, 20, 260, 20, 220, 60, 220, 60, 200], 0, 12),
        pads: [_shed(180, 0), _shed(900, 0), _shed(100, 0), _shed(20, 0)],
      ),
      const Offset(105, 4),
    );

    test('the shed nearest the spot is lobby 3', () {
      expect(siteLobby3(site)!.centre.dx, 100);
      expect(site.where((b) => b.kind == SiteKind.lobby), hasLength(3));
    });

    test('the terminal covers its outline, not its box', () {
      final terminal = site.singleWhere((b) => b.kind == SiteKind.terminal);
      expect(terminal.centre, const Offset(30, 230));
      expect(terminal.top, closeTo(4, 1e-9));
      expect(terminal.covers(const Offset(10, 250)), isTrue);
      expect(terminal.covers(const Offset(50, 210)), isTrue);
      expect(terminal.covers(const Offset(50, 250)), isFalse);
      expect(terminal.roof, hasLength(12));
    });

    test('terminal walls face out', () {
      final outline = site.singleWhere((b) => b.kind == SiteKind.terminal).outline;
      for (var i = 0; i < outline.length; i++) {
        final a = outline[i], b = outline[(i + 1) % outline.length], mid = (a + b) / 2;
        final out = Offset(b.dy - a.dy, a.dx - b.dx) / (b - a).distance;
        expect(site.first.covers(mid + out), isFalse, reason: 'edge $i');
        expect(site.first.covers(mid - out), isTrue, reason: 'edge $i');
      }
    });

    test('the cup lies on the yard in front of the door', () {
      final cup = boardsCupAt(site, const BoardsLobby([], Offset(20, 0)))!;
      expect(cup, const Offset(20, 25));
      expect(site.any((b) => b.covers(cup)), isFalse);
      expect(boardsCupAt(site, const BoardsLobby([], Offset(500, 500))), isNull);
    });
  });

  test('the hall stands on the terminal roof', () {
    final terminal = siteBuildings(
      const SitePlan(
        mast: [],
        terminal: SiteSlab([0, 200, 0, 260, 60, 260, 60, 200], 0, 12, hall: SiteBlock(30, 230, 0, 20, 8, 0, 18)),
        pads: [],
      ),
      Offset.zero,
    ).single;
    final hall = terminal.blocks.last;
    expect(terminal.floorOf(hall), closeTo(4, 1e-9));
    expect(terminal.top, closeTo(6, 1e-9));
    expect(terminal.outlined(hall), isFalse);
  });

  test('the door glows only in full night, outside works', () {
    expect(lobbyDoorLit(dark: 1, underWorks: false), isTrue);
    expect(lobbyDoorLit(dark: 0.9, underWorks: false), isFalse);
    expect(lobbyDoorLit(dark: 1, underWorks: true), isFalse);
  });

  test('corners follow the block when it is turned', () {
    final ring = blockCorners(const SiteBlock(10, 20, 3.141592653589793 / 2, 5, 2, 0, 3));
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

  group('mast touch', () {
    test('reaches like a marker while small', () {
      expect(mastTouched(toMast: parkedTouchRadius - 1, foot: 11, scale: rigLabelScale), isTrue);
      expect(mastTouched(toMast: parkedTouchRadius + 1, foot: 11, scale: rigLabelScale), isFalse);
    });

    test('covers the whole foot once zoomed in', () {
      expect(mastTouched(toMast: 40, foot: 11, scale: 4), isTrue);
      expect(mastTouched(toMast: 45, foot: 11, scale: 4), isFalse);
    });

    test('is never drawn under its minimum size', () {
      expect(mastGrow(11, 0.4) * 22 * 0.4, closeTo(mastMinSide, 1e-9));
      expect(mastGrow(11, 3), 1);
    });
  });
}
