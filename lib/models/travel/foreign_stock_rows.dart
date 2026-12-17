import 'package:html/dom.dart' as dom;
import 'package:torn_pda/models/travel/foreign_stock_out.dart';

const _maxNameLength = 64;
const _maxTypeLength = 32;

List<ForeignStockOutItem> readStockRows(dom.Document document, List<dom.Element> rows) {
  final headers = document.querySelector('[class*="itemsHeader___"]')?.children ?? const <dom.Element>[];
  final typeColumn = headers.indexWhere((header) => header.text.trim().toUpperCase() == 'TYPE');

  final items = <ForeignStockOutItem>[];
  for (final el in rows) {
    int id = 0;
    int quantity = -1;
    int cost = 0;

    // ID
    final img = el.querySelector("img.torn-item");
    if (img != null) {
      final src = img.attributes['src'] ?? "";
      final match = RegExp(r'/items/(\d+)/').firstMatch(src);
      if (match != null) {
        id = int.tryParse(match.group(1)!) ?? 0;
      }
    }

    // Cost & Stock
    final spans = el.querySelectorAll("span");
    for (final span in spans) {
      final text = span.text.trim();
      // Cost
      if (text.contains('\$') && span.attributes['aria-hidden'] != 'true') {
        cost = _parseCost(text);
      }
      // Stock
      if (text.toLowerCase().contains('stock')) {
        final parent = span.parent;
        if (parent != null) {
          quantity = int.tryParse(parent.text.replaceAll(RegExp(r"[^0-9]"), "")) ?? 0;
        }
      }
    }

    if (quantity == -1) quantity = 0;

    if (id != 0 && cost != 0) {
      final cells = el.children;
      items.add(
        ForeignStockOutItem(
          id: id,
          quantity: quantity,
          cost: cost,
          name: _shortText(el.querySelector('[class*="itemName___"] button')?.text, _maxNameLength),
          type: typeColumn >= 0 && typeColumn < cells.length
              ? _shortText(cells[typeColumn].text, _maxTypeLength)
              : null,
        ),
      );
    }
  }
  return items;
}

int _parseCost(String text) {
  text = text.replaceAll('\$', '').trim().toLowerCase();
  double multiplier = 1;
  if (text.endsWith('m')) {
    multiplier = 1000000;
    text = text.substring(0, text.length - 1);
  } else if (text.endsWith('b')) {
    multiplier = 1000000000;
    text = text.substring(0, text.length - 1);
  } else if (text.endsWith('k')) {
    multiplier = 1000;
    text = text.substring(0, text.length - 1);
  }

  text = text.replaceAll(',', '');
  final value = double.tryParse(text) ?? 0;
  return (value * multiplier).toInt();
}

// Null when the worker would reject it
String? _shortText(String? raw, int maxLength) {
  final text = raw?.replaceAll(RegExp(r'[\s\x00-\x1F\x7F]+'), ' ').trim() ?? '';
  return text.isEmpty || text.length > maxLength ? null : text;
}
