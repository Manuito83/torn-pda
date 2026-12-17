import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/city_buildings.dart';
import 'package:torn_pda/models/territory_map/city_camera.dart';
import 'package:torn_pda/models/territory_map/city_scene.dart';

BuildingFootprint _box(
  double x,
  double y,
  double w,
  double h,
  String territory, {
  bool closed = false,
  bool cw = false,
}) {
  final corners = cw
      ? [(x, y), (x, y + h), (x + w, y + h), (x + w, y)]
      : [(x, y), (x + w, y), (x + w, y + h), (x, y + h)];
  return (
    ring: Int32List.fromList([
      for (final c in corners) ...[c.$1.round(), c.$2.round()],
      if (closed) ...[corners.first.$1.round(), corners.first.$2.round()],
    ]),
    height: 30,
    territory: territory,
  );
}

CityBuildings _build(List<BuildingFootprint> footprints) =>
    buildCityBuildings((footprints: footprints, codes: ['AAA', 'BBB'], bounds: const Rect.fromLTWH(0, 0, 1000, 1000)));

void main() {
  test('winding and a closing point do not matter', () {
    final plain = _build([_box(0, 0, 40, 20, 'AAA')]);
    for (final other in [_box(0, 0, 40, 20, 'AAA', cw: true), _box(0, 0, 40, 20, 'AAA', closed: true)]) {
      final built = _build([other]);
      expect(built.mesh.full.triangles, plain.mesh.full.triangles);
      expect(built.mesh.full.triangles.length, 6);
      expect(built.mesh.full.vertexCount, 4);
      expect(built.side[0], 40);
    }
  });

  test('flat or empty footprints are left out', () {
    final built = _build([
      (ring: Int32List.fromList([0, 0, 10, 0, 20, 0]), height: 10, territory: 'AAA'),
      (ring: Int32List.fromList([0, 0, 10, 0]), height: 10, territory: 'AAA'),
      _box(100, 100, 10, 10, 'BBB'),
    ]);
    expect(built.mesh.length, 1);
    expect(built.territory[0], 1);
  });

  test('heights in map units, unknown territory is -1', () {
    final built = _build([_box(0, 0, 10, 10, 'AAA'), _box(50, 0, 10, 10, 'ZZZ')]);
    expect(built.heights[0], closeTo(10, 1e-6));
    expect(built.territory, [0, -1]);
  });

  test('buildings take their territory color', () {
    final built = _build([_box(0, 0, 10, 10, 'BBB'), _box(50, 0, 10, 10, ''), _box(80, 0, 10, 10, 'AAA')]);
    final colors = buildingColors(built, Int32List.fromList([0xFF112233, 0xFF445566]));
    expect(colors, Int32List.fromList([0xFF445566, structureColor, 0xFF112233]));
  });

  test('buildings under the pixel limit are not drawn', () {
    final built = _build([_box(500, 500, 10, 10, 'AAA'), _box(520, 500, 400, 400, 'AAA')]);
    final order = CityOrder(built.mesh.length);
    final heights = built.heights;

    CityProjection at(double zoom) =>
        CityProjection((yaw: 0.0, pitch: 1.0, zoom: zoom, x: 500.0, y: 500.0), const Size(400, 800));

    sortVisible(built.mesh, at(0.2), heights, order, cut: built.cut);
    expect(order.count, 1);
    expect(order.order[0], 1);

    sortVisible(built.mesh, at(3), heights, order, cut: built.cut);
    expect(order.count, 2);
  });

  test('the vertex cap drops the farthest buildings first', () {
    final built = _build([for (var i = 0; i < 40; i++) _box(500.0 + i * 12, 500, 8, 8, 'AAA')]);
    final p = CityProjection((yaw: 0.0, pitch: 1.0, zoom: 4.0, x: 500.0, y: 500.0), const Size(400, 800));
    final order = CityOrder(built.mesh.length);
    final whole = CityFrame(built.mesh.full), capped = CityFrame(built.mesh.full);
    sortVisible(built.mesh, p, built.heights, order, cut: built.cut);
    final tints = buildingColors(built, Int32List.fromList([0xFF112233, 0xFF445566]));
    fillCityFrame(whole, built.mesh, p, built.heights, order, tints, 0xFF000000);
    final all = whole.vertices;

    fillCityFrame(capped, built.mesh, p, built.heights, order, tints, 0xFF000000, maxVertices: all ~/ 2);
    final kept = capped.vertices;
    expect(kept, inInclusiveRange(1, all ~/ 2));
    expect(
      Float32List.sublistView(capped.positions, 0, kept * 2),
      Float32List.sublistView(whole.positions, (all - kept) * 2, all * 2),
    );
  });
}
