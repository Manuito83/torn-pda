import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/squawk_quality.dart';

void main() {
  test('a choice beats the measurement, auto follows it', () {
    bool low(SquawkQuality choice, String judged) => squawkFlyLow(choice, squawkQualityFrom(judged));

    expect(low(SquawkQuality.auto, ''), isFalse);
    expect(low(SquawkQuality.auto, 'high'), isFalse);
    expect(low(SquawkQuality.auto, 'low'), isTrue);
    expect(low(SquawkQuality.high, 'low'), isFalse);
    expect(low(SquawkQuality.low, 'high'), isTrue);
  });
}
