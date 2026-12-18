import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/menu_header/snow_pile.dart';

void main() {
  test('a heavy mound breaks at its peak and slides to that side', () {
    final pile = SnowPile(Random(3), flakesPerSecond: 0, slideAt: 0.03);
    for (var i = 0; i < pile.heights.length; i++) {
      pile.heights[i] = 0.01 + max(0, 0.05 - 0.005 * (i - 34).abs());
    }
    final peak = pile.heights[34];
    pile.step(0.01);
    expect(pile.heights[34], lessThan(peak * 0.5));
    expect(pile.clumps, isNotEmpty);
    expect(pile.clumps.every((clump) => clump.rightward || clump.front), isTrue);
  });

  test('the plow leaves the street clean behind it', () {
    final street = SnowStreet(Random(1));
    for (var i = 0; i < street.heights.length; i++) {
      street.heights[i] = 3;
    }
    street
      ..plowX = 0.5
      ..plowRightward = true
      ..step(0.01);
    final middle = street.heights.length ~/ 2;
    expect(street.heights.take(middle - 2).every((h) => h < 0.5), isTrue);
    expect(street.heights.last, greaterThan(2));
    expect(street.berm, greaterThan(0));
  });
}
