import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/stock_file.dart';

import 'stock_documents.dart';

const _cannabis = {
  'id': 196,
  'country': 'swi',
  'name': 'Cannabis',
  'cost': 2973,
  'quantity': 412,
  'updated': 1795854358,
  'restock': 1795854358,
  'sellout': 0,
  'source': 'yata',
};

void main() {
  test('file becomes the stock model', () {
    final file = stockFileFromGzip(gzipped(stockFile({'jap-Xanax': xanax, 'swi-Cannabis': _cannabis})));
    final model = stockModel(file.stocks.values);

    expect(basketStocks(model, null, 'swi'), [
      (itemId: 196, codeName: 'swi-Cannabis', cost: 2973, marketValue: null, quantity: 412, quantityAt: 1795854358),
    ]);
    expect(basketStocks(model, null, 'jap').single.codeName, 'jap-Xanax');
    expect(model.countries!['jap']!.update, 1795854363);
  });

  test('broken items are left out, the rest kept', () {
    final file = stockFileFromGzip(
      gzipped(
        stockFile({
          'jap-Xanax': xanax,
          'xxx-Xanax': {...xanax, 'country': 'xxx'},
          'jap-': {...xanax, 'name': ''},
          'swi-Cannabis': {..._cannabis, 'cost': null},
        }),
      ),
    );

    expect(file.stocks.keys, ['jap-Xanax']);
    expect(file.generatedAt, stockFileDate);
  });

  test('another format is refused', () {
    expect(() => stockFileFromGzip(gzipped(stockFile({'jap-Xanax': xanax}, format: 2))), throwsFormatException);
    expect(() => stockFileFromGzip(gzipped('[]')), throwsFormatException);
  });
}
