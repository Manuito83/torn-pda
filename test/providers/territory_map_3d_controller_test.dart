import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/city_buildings.dart';
import 'package:torn_pda/models/territory_map/city_heights.dart';
import 'package:torn_pda/models/territory_map/city_mesh.dart';
import 'package:torn_pda/providers/territory_map_3d_controller.dart';
import 'package:torn_pda/providers/territory_map_controller.dart';

import '../models/territory_map/sample_data.dart';

BuildingFootprint _building(String territory) =>
    (ring: Int32List.fromList([0, 0, 20, 0, 20, 20, 0, 20]), height: 30, territory: territory);

Future<void> _settled(TerritoryMap3dController scene) async {
  while (scene.buildingsLoading) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TerritoryMapController map;
  late TerritoryMap3dController scene;
  late CityMesh mesh;
  var calls = 0;

  setUpAll(() => mesh = buildCityMesh(sectorsOneAndTwo()));

  setUp(() {
    calls = 0;
    map = TerritoryMapController()..cityHeight = CityHeight.city;
    scene = TerritoryMap3dController(map)..mesh = mesh;
  });

  tearDown(() => map.dispose());

  test('one load at a time, no reload once built', () async {
    final gate = Completer<List<BuildingFootprint>>();
    scene.buildingSource = () {
      calls++;
      return gate.future;
    };

    final first = scene.loadBuildings();
    final second = scene.loadBuildings();
    expect(calls, 1);
    expect(scene.buildingsLoading, isTrue);

    gate.complete([_building(mesh.codes.first)]);
    await Future.wait([first, second]);
    expect(scene.buildings?.mesh.length, 1);

    await scene.loadBuildings();
    expect(calls, 1);
  });

  test('a failure waits for the retry', () async {
    var fail = true;
    scene.buildingSource = () async {
      calls++;
      if (fail) throw StateError('no world');
      return [_building(mesh.codes.first)];
    };

    await scene.loadBuildings();
    expect(scene.buildingsFailed, isTrue);
    expect(scene.buildings, isNull);

    await scene.loadBuildings();
    expect(calls, 1);

    fail = false;
    scene.retryBuildings();
    await _settled(scene);
    expect(calls, 2);
    expect(scene.buildingsFailed, isFalse);
    expect(scene.buildings, isNotNull);
  });

  test('leaving City while loading keeps nothing', () async {
    final gate = Completer<List<BuildingFootprint>>();
    scene.buildingSource = () {
      calls++;
      return gate.future;
    };

    final load = scene.loadBuildings();
    map.cityHeight = CityHeight.flat;
    gate.complete([_building(mesh.codes.first)]);
    await load;
    expect(scene.buildings, isNull);
    expect(scene.buildingsLoading, isFalse);

    map.cityHeight = CityHeight.city;
    scene.buildingSource = () async {
      calls++;
      return [_building(mesh.codes.first)];
    };
    await scene.loadBuildings();
    expect(calls, 2);
    expect(scene.buildings, isNotNull);

    map.cityHeight = CityHeight.respect;
    await scene.loadBuildings();
    expect(scene.buildings, isNull);
  });
}
