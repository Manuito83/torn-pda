import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/chaining/bars_model.dart';
import 'package:torn_pda/models/travel/foreign_stock_out.dart';
import 'package:torn_pda/models/travel/shop_capacity.dart';

void main() {
  const now = 1764337000;
  const arrived = now - 900;
  const departed = arrived - 1560;
  final landed = Travel(destination: 'Mexico', departed: departed, timestamp: arrived);

  ForeignStockOutModel stock({ShopCarrying? carrying}) => ForeignStockOutModel(
    client: 'Torn PDA',
    version: '4.1.0',
    authorName: 'Manuito',
    authorId: 2225097,
    country: 'mex',
    items: [ForeignStockOutItem(id: 258, quantity: 12, cost: 1200, name: 'Jaguar Plushie', type: 'Plushie')],
    carrying: carrying,
  );

  Map<String, dynamic> visit(Travel? travel, {int statusTime = now - 60, ShopCarrying? carrying}) =>
      stock(carrying: carrying).toVisitJson(travel: travel, statusTime: statusTime, now: now);

  test('YATA body has no names', () {
    expect(
      foreignStockOutModelToJson(stock(carrying: (carried: 3, capacity: 29))),
      '{"client":"Torn PDA","version":"4.1.0","author_name":"Manuito","author_id":2225097,"country":"mex",'
      '"items":[{"id":258,"quantity":12,"cost":1200}]}',
    );
  });

  test('carries names, the stay and what the player holds', () {
    expect(visit(landed, carrying: (carried: 3, capacity: 29)), {
      'format': 2,
      'country': 'mex',
      'items': [
        {'id': 258, 'quantity': 12, 'cost': 1200, 'name': 'Jaguar Plushie', 'type': 'Plushie'},
      ],
      'version': '4.1.0',
      'arrived': arrived,
      'departed': departed,
      'carried': 3,
      'capacity': 29,
    });
  });

  test('drops a stay the worker would reject', () {
    for (final travel in [
      null,
      Travel(destination: 'Canada', departed: departed, timestamp: arrived),
      Travel(destination: 'Mexico', departed: departed, timestamp: now + 60),
      Travel(destination: 'Mexico', departed: arrived - 7 * 3600, timestamp: arrived),
      Travel(destination: 'Mexico', departed: departed - 31 * 86400, timestamp: arrived - 31 * 86400),
    ]) {
      expect(visit(travel).containsKey('arrived'), isFalse);
    }
    expect(visit(landed, carrying: (carried: 30, capacity: 29)).containsKey('carried'), isFalse);
  });

  test('old status may be another trip', () {
    // Business to Mexico: 7 minutes
    expect(visit(landed, statusTime: now - 839).containsKey('arrived'), isTrue);
    expect(visit(landed, statusTime: now - 840).containsKey('arrived'), isFalse);
  });
}
