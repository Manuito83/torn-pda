import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/city_ground.dart';
import 'package:torn_pda/models/territory_map/city_planes.dart';
import 'package:torn_pda/providers/city_life_controller.dart';
import 'package:torn_pda/providers/territory_map_controller.dart';

import '../models/territory_map/sample_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pausing stops the life timer', () {
    final ground = cityGroundFromGzip(File('assets/territory_map/neutral-v1.json.bin').readAsBytesSync());
    final map = TerritoryMapController();
    final life = CityLifeController(ground, wholeCity(), withWindows: false);
    addTearDown(() {
      life.dispose();
      map.dispose();
    });

    life
      ..follow(map)
      ..show(true);
    expect(life.ticking, isTrue);

    life.pause(true);
    expect(life.ticking, isFalse);

    life.follow(map);
    life.wake();
    expect(life.ticking, isFalse);

    life.pause(false);
    expect(life.ticking, isTrue);
  });

  test('clearing taxiways drops routed planes', () {
    final ground = cityGroundFromGzip(File('assets/territory_map/neutral-v1.json.bin').readAsBytesSync());
    final life = CityLifeController(ground, wholeCity(), withWindows: false);
    addTearDown(life.dispose);

    final ways = (
      inbound: const [
        [Offset.zero, Offset(10, 0)],
      ],
      outbound: const <List<Offset>>[],
    );
    var notices = 0;
    life
      ..addListener(() => notices++)
      ..taxiways = ways;
    expect(notices, 0);

    final flying = departure(life.airport, Random(1));
    final taxiing = arrival(life.airport, Random(2), onFinal: true)..route = ways.inbound.first;
    life.planes.addAll([flying, taxiing]);

    life.taxiways = noTaxiRoutes;
    expect(life.planes, [flying]);
    expect(notices, 1);

    life.taxiways = ways;
    expect(notices, 1);
  });
}
