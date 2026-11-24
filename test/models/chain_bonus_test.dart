import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/chaining/chain_bonus.dart';

void main() {
  test('next bonus for the widget chain bar', () {
    expect(nextChainBonus(9), 10);
    expect(nextChainBonus(10), 25);
    expect(nextChainBonus(99999), 100000);
    expect(nextChainBonus(100000), 100000);
    expect(nextChainBonus(150000), 150000);
  });
}
