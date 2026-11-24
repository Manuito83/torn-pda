import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:torn_flight/torn_flight.dart' show World, isAirportBuilding;
import 'package:torn_pda/models/territory_map/city_mesh.dart';
import 'package:torn_pda/models/territory_map/city_scene.dart';

const buildingMinPixels = 3.0;

const buildingFullVertices = 250000;
const buildingMovingVertices = 120000;

const _movingDetail = 1.5;

const metresPerMapUnit = 3.0;

const structureColor = 0xFF8A9199;

typedef BuildingFootprint = ({Int32List ring, int height, String territory});
typedef BuildingsInput = ({List<BuildingFootprint> footprints, List<String> codes, Rect bounds});

List<BuildingFootprint> footprintsOf(World world, {bool ownAirport = false}) => [
  for (final b in world.buildings)
    if (!ownAirport || !isAirportBuilding(world, b)) (ring: b.ring, height: b.height, territory: b.territory),
];

class CityBuildings {
  CityBuildings({required this.mesh, required this.heights, required this.side, required this.territory});

  final CityMesh mesh;
  final Float32List heights;

  // Long side of the box, map units
  final Float32List side;

  // Territory index, -1 for none
  final Int32List territory;

  CityCut get cut => (side: side, minPixels: buildingMinPixels);
}

CityBuildings buildCityBuildings(BuildingsInput input) {
  final index = {for (var i = 0; i < input.codes.length; i++) input.codes[i]: i};
  final kept = <BuildingFootprint>[];
  final shapes = <List<List<double>>>[];
  for (final b in input.footprints) {
    var ring = [for (final v in b.ring) v.toDouble()];
    final n = ring.length;
    if (n >= 4 && ring[0] == ring[n - 2] && ring[1] == ring[n - 1]) ring = ring.sublist(0, n - 2);
    if (ring.length < 6) continue;
    final area = ringArea(ring);
    if (area == 0) continue;
    if (area < 0) ring = reverseRing(ring);
    kept.add(b);
    shapes.add([ring]);
  }

  final count = kept.length;
  final centerX = Float32List(count), centerY = Float32List(count), radius = Float32List(count);
  final side = Float32List(count), heights = Float32List(count);
  final territory = Int32List(count);
  for (var t = 0; t < count; t++) {
    final ring = shapes[t][0];
    var minX = double.infinity, minY = double.infinity;
    var maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (var i = 0; i < ring.length; i += 2) {
      minX = math.min(minX, ring[i]);
      maxX = math.max(maxX, ring[i]);
      minY = math.min(minY, ring[i + 1]);
      maxY = math.max(maxY, ring[i + 1]);
    }
    centerX[t] = (minX + maxX) / 2;
    centerY[t] = (minY + maxY) / 2;
    radius[t] = math.sqrt((maxX - minX) * (maxX - minX) + (maxY - minY) * (maxY - minY)) / 2;
    side[t] = math.max(maxX - minX, maxY - minY);
    heights[t] = kept[t].height / metresPerMapUnit;
    territory[t] = index[kept[t].territory] ?? -1;
  }
  return CityBuildings(
    mesh: CityMesh(
      codes: [for (final b in kept) b.territory],
      bounds: input.bounds,
      full: buildCityLevel(shapes, fullDetail),
      moving: buildCityLevel(shapes, _movingDetail),
      centerX: centerX,
      centerY: centerY,
      radius: radius,
      rise: Float32List(count),
    ),
    heights: heights,
    side: side,
    territory: territory,
  );
}

Int32List buildingColors(CityBuildings buildings, Int32List territoryColors) {
  final out = Int32List(buildings.territory.length);
  for (var t = 0; t < out.length; t++) {
    final owner = buildings.territory[t];
    out[t] = owner < 0 || owner >= territoryColors.length ? structureColor : territoryColors[owner];
  }
  return out;
}
