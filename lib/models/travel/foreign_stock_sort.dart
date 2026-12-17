import 'package:torn_pda/models/travel/foreign_stock_in.dart';

enum StockSortType {
  country,
  name,
  type,
  quantity,
  price,
  value,
  profit,
  arrivalTime,
  inventoryQuantity,
  inventoryFewest,
  rarity,
}

class StockSort {
  StockSortType? type;
  String? description;

  StockSort({this.type}) {
    switch (type) {
      case StockSortType.country:
        description = 'Sort by country';
      case StockSortType.name:
        description = 'Sort by name';
      case StockSortType.type:
        description = 'Sort by type';
      case StockSortType.quantity:
        description = 'Sort by quantity (abroad)';
      case StockSortType.price:
        description = 'Sort by price';
      case StockSortType.value:
        description = 'Sort by value';
      case StockSortType.profit:
        description = 'Sort by profit';
      case StockSortType.arrivalTime:
        description = 'Sort by arrival time';
      case StockSortType.rarity:
        description = 'Sort by rarity';
      case StockSortType.inventoryQuantity:
        description = 'Sort by quantity (inventory)';
      case StockSortType.inventoryFewest:
        description = 'Sort by quantity (inventory, fewest first)';
      default:
        description = 'Sort by name';
        break;
    }
  }
}

/// No data last, ties by name, country
int compareByInventory(ForeignStock a, ForeignStock b, {required bool fewestFirst}) {
  final int? qa = a.inventoryQuantity;
  final int? qb = b.inventoryQuantity;
  if (qa != qb) {
    if (qa == null) return 1;
    if (qb == null) return -1;
    return fewestFirst ? qa.compareTo(qb) : qb.compareTo(qa);
  }
  final int byName = (a.name ?? '').compareTo(b.name ?? '');
  if (byName != 0) return byName;
  return (a.country?.index ?? -1).compareTo(b.country?.index ?? -1);
}
