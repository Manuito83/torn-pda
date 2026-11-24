typedef ShopCarrying = ({int carried, int capacity});

final _carryingPattern = RegExp(r'carrying[ ]*([0-9,]+)[ ]*/[ ]*([0-9,]+)');

/// Foreign shop "carrying X / Y" message
ShopCarrying? shopCarrying(String message) {
  final match = _carryingPattern.firstMatch(message);
  if (match == null) return null;
  final carried = int.tryParse(match.group(1)!.replaceAll(',', ''));
  final capacity = int.tryParse(match.group(2)!.replaceAll(',', ''));
  if (carried == null || capacity == null || capacity <= 0) return null;
  return (carried: carried, capacity: capacity);
}

/// Capacity without the Tourism Day double
int baseShopCapacity(ShopCarrying carrying, DateTime now) =>
    isTourismDay(now) ? carrying.capacity ~/ 2 : carrying.capacity;

/// 26 to 28 September, 10:30 UTC
bool isTourismDay(DateTime now) {
  final utc = now.toUtc();
  final start = DateTime.utc(utc.year, 9, 26, 10, 30);
  final end = DateTime.utc(utc.year, 9, 28, 10, 30);
  return utc.isAfter(start) && utc.isBefore(end);
}
