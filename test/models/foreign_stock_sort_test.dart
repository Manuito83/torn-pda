import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/foreign_stock_sort.dart';

ForeignStock _stock(String name, int? owned, {CountryName country = CountryName.UNITED_KINGDOM}) =>
    ForeignStock(name: name)
      ..inventoryQuantity = owned
      ..country = country;

List<String> _sorted(List<ForeignStock> stocks, {required bool fewestFirst}) {
  final list = [...stocks]..sort((a, b) => compareByInventory(a, b, fewestFirst: fewestFirst));
  return list.map((s) => '${s.name} ${s.country!.name}').toList();
}

void main() {
  test('ties keep the same order whatever the input order', () {
    final stocks = [
      for (var i = 0; i < 40; i++) _stock('Item ${i.toString().padLeft(2, '0')}', 0),
      _stock('Xanax', 0, country: CountryName.JAPAN),
      _stock('Xanax', 0, country: CountryName.CANADA),
      _stock('Dahlia', 3),
      _stock('Orchid', null),
    ];

    final forward = _sorted(stocks, fewestFirst: true);
    expect(_sorted(stocks.reversed.toList(), fewestFirst: true), forward);
    expect(forward.first, 'Item 00 UNITED_KINGDOM');
    expect(forward.sublist(40, 44), ['Xanax CANADA', 'Xanax JAPAN', 'Dahlia UNITED_KINGDOM', 'Orchid UNITED_KINGDOM']);
  });

  test('most owned first only breaks ties by name', () {
    final stocks = [_stock('Peony', 2), _stock('Crocus', 5), _stock('Banana Orchid', 2), _stock('Heather', null)];
    expect(_sorted(stocks, fewestFirst: false), [
      'Crocus UNITED_KINGDOM',
      'Banana Orchid UNITED_KINGDOM',
      'Peony UNITED_KINGDOM',
      'Heather UNITED_KINGDOM',
    ]);
  });
}
