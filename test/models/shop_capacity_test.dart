import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/shop_capacity.dart';

void main() {
  test('reads carried and capacity from the Canada shop message', () {
    final carrying = shopCarrying('You are in Canada and have \$4,723,708. You are carrying 0 / 28 items.');
    expect(carrying, (carried: 0, capacity: 28));
    expect(shopCarrying('You are carrying 1,204/2,000 items.'), (carried: 1204, capacity: 2000));
  });

  test('nothing when the shop does not say it', () {
    expect(shopCarrying('You are in Canada and have \$4,723,708.'), isNull);
    expect(shopCarrying('You have purchased 3 / 28 items.'), isNull);
  });

  test('Tourism Day from 26 to 28 September', () {
    expect(isTourismDay(DateTime.utc(2026, 9, 26, 10, 29)), isFalse);
    expect(isTourismDay(DateTime.utc(2026, 9, 27, 3)), isTrue);
    expect(isTourismDay(DateTime.utc(2026, 9, 28, 10, 31)), isFalse);
  });

  test('Tourism Day capacity is saved without the double', () {
    expect(baseShopCapacity((carried: 3, capacity: 58), DateTime.utc(2026, 9, 27, 3)), 29);
    expect(baseShopCapacity((carried: 3, capacity: 29), DateTime.utc(2026, 9, 28, 10, 31)), 29);
  });
}
