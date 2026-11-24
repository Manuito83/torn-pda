import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/items/museum_sets.dart';

Map<String, int> _all(List<String> names, int amount) => {for (final name in names) name: amount};

void main() {
  test('exact sets with every item at the same amount', () {
    final result = countMuseumSets(flowerSetItems, inventory: _all(flowerSetItems, 2));
    expect(result.sets, 2);
    expect(result.limiting, isEmpty);
  });

  test('limiting stops at three items', () {
    final inventory = _all(flowerSetItems, 2)
      ..['Peony'] = 1
      ..['Crocus'] = 1
      ..['Heather'] = 1
      ..['Edelweiss'] = 1;
    expect(countMuseumSets(flowerSetItems, inventory: inventory).limiting, ['Peony', 'Edelweiss', 'Crocus']);
  });

  test('amounts by name', () {
    final names = {1: 'Dahlia', 2: 'Orchid', 3: 'Dahlia'};
    expect(amountsByName({1: 2, 2: 5, 3: 1, 99: 7}, (id) => names[id]), {'Dahlia': 3, 'Orchid': 5});
  });

  test('one item at zero blocks every set and is the only limit', () {
    final inventory = _all(flowerSetItems, 5)..['Edelweiss'] = 0;
    final result = countMuseumSets(flowerSetItems, inventory: inventory);
    expect(result.sets, 0);
    expect(result.limiting, ['Edelweiss']);
  });

  test('limiting lists the items with the lowest amount', () {
    final inventory = _all(flowerSetItems, 4)
      ..['Peony'] = 1
      ..['Crocus'] = 1
      ..['Heather'] = 2;
    final result = countMuseumSets(flowerSetItems, inventory: inventory);
    expect(result.sets, 1);
    expect(result.limiting, ['Peony', 'Crocus']);
  });

  test('display items count apart from inventory', () {
    final inventory = _all(flowerSetItems, 3)..['Orchid'] = 1;
    final result = countMuseumSets(flowerSetItems, inventory: inventory, display: {'Orchid': 1, 'Dahlia': 4});
    expect(result.sets, 1);
    expect(result.extraWithDisplay, 1);
    expect(result.limiting, ['Orchid']);

    final otherShort = countMuseumSets(flowerSetItems, inventory: inventory, display: {'Dahlia': 5});
    expect(otherShort.extraWithDisplay, 0);
  });

  test('summary text', () {
    final short = countMuseumSets(
      flowerSetItems,
      inventory: _all(flowerSetItems, 1)..['Crocus'] = 0,
      display: {'Crocus': 1},
    );
    expect(museumSetsText(short), '0 sets (+1 with display) - Short: Crocus');
    expect(museumSetsText(countMuseumSets(flowerSetItems, inventory: _all(flowerSetItems, 2))), '2 sets');
  });
}
