import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/providers/item_price_history_controller.dart';

void main() {
  test('history finishes and asks Torn only once', () async {
    var calls = 0;
    final controller = ItemPriceHistoryController(
      fetch: (_) => Future<dynamic>(() {
        calls++;
        return {
          'itemhistory': [
            {'timestamp': 1797638400, 'price': 834411, 'circulation': 9671498},
            {'timestamp': 1797552000, 'price': 830504, 'circulation': 9684717},
          ],
        };
      }),
    );

    final both = await Future.wait([
      controller.history(206),
      controller.history(206),
    ]).timeout(const Duration(seconds: 2));
    final again = await controller.history(206);

    expect(both.map((p) => p?.length), [2, 2]);
    expect(again?.length, 2);
    expect(calls, 1);
  });
}
