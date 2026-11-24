import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart';
import 'package:torn_pda/models/travel/foreign_stock_out.dart';
import 'package:torn_pda/models/travel/foreign_stock_rows.dart';

String row(int id, String name, String type, String cost, String? stock) =>
    '''
<li><div class="row___x1">
  <div><img class="torn-item" src="/images/items/$id/large.png"></div>
  <div class="itemName___x2"><button>$name</button></div>
  <div>$type</div>
  <div><span aria-hidden="true">\$9</span><span>$cost</span></div>
  <div>${stock == null ? '' : '<span>Stock</span> $stock'}</div>
</div></li>''';

List<ForeignStockOutItem> readShop(String rows, {bool header = true}) {
  final document = parse('''
<div class="stockTableWrapper___a">
  ${header ? '<div class="itemsHeader___h"><div></div><div>Name</div><div>Type</div><div>Cost</div><div>Stock</div></div>' : ''}
  <ul>$rows</ul>
</div>''');
  return readStockRows(document, document.querySelectorAll('div[class*="row___"]'));
}

void main() {
  test('reads id, stock, cost, name and type', () {
    final items = readShop(
      row(206, 'Xanax', 'Drug', '\$830k', '1,204') + row(1600, ' Paper\n  Lantern ', 'Other', '\$1.2m', null),
    );
    expect(items.map((i) => [i.id, i.quantity, i.cost, i.name, i.type]), [
      [206, 1204, 830000, 'Xanax', 'Drug'],
      [1600, 0, 1200000, 'Paper Lantern', 'Other'],
    ]);
  });

  test('leaves out what the page does not show clearly', () {
    final items = readShop(row(206, '', 'Drug', '\$830', '5') + row(268, 'x' * 65, 'Plushie', '\$1,000', '5'));
    expect(items.map((i) => i.name), [null, null]);
    expect(readShop(row(206, 'Xanax', 'Drug', '\$830', '5'), header: false).single.type, isNull);
  });

  test('skips rows without id or cost', () {
    expect(readShop(row(0, 'Xanax', 'Drug', '\$830', '5') + row(206, 'Xanax', 'Drug', 'free', '5')), isEmpty);
  });
}
