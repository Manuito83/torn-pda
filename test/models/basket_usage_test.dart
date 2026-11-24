import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/basket_usage.dart';

void main() {
  test('a profit lands in the band it reaches', () {
    String band(int profit) => basketProfitFeature(profit).split('_').last;
    expect([-1, 0, 499999, 500000, 1999999, 2000000, 9999999, 10000000, 80000000].map(band), [
      'loss',
      '0',
      '0',
      '500k',
      '1m',
      '2m',
      '5m',
      '10m',
      '10m',
    ]);
  });
}
