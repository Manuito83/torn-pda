class ItemPricePoint {
  final DateTime date;
  final int price;
  final int circulation;

  const ItemPricePoint({required this.date, required this.price, required this.circulation});
}

enum ItemHistoryRange {
  month('1M', 30),
  quarter('3M', 90),
  year('1Y', 365),
  max('Max', null);

  final String label;
  final int? days;

  const ItemHistoryRange(this.label, this.days);
}

// Oldest first, days without price skipped
List<ItemPricePoint> parseItemPriceHistory(Map<String, dynamic> json) {
  final raw = json['itemhistory'];
  if (raw is! List) return const [];
  final points = <ItemPricePoint>[
    for (final entry in raw)
      if (entry is Map<String, dynamic> &&
          entry['timestamp'] is int &&
          entry['price'] is num &&
          (entry['price'] as num) > 0)
        ItemPricePoint(
          date: DateTime.fromMillisecondsSinceEpoch((entry['timestamp'] as int) * 1000, isUtc: true),
          price: (entry['price'] as num).round(),
          circulation: entry['circulation'] is num ? (entry['circulation'] as num).round() : 0,
        ),
  ];
  points.sort((a, b) => a.date.compareTo(b.date));
  return points;
}

// Counted back from the newest point
List<ItemPricePoint> pointsInRange(List<ItemPricePoint> points, ItemHistoryRange range) {
  final days = range.days;
  if (days == null || points.isEmpty) return points;
  final from = points.last.date.subtract(Duration(days: days));
  return points.where((p) => !p.date.isBefore(from)).toList();
}

// Null without a nearby base price
double? priceChangePercent(List<ItemPricePoint> points, int days) {
  if (points.length < 2) return null;
  final last = points.last;
  final target = last.date.subtract(Duration(days: days));
  final oldest = target.subtract(Duration(days: days));
  final base = points.lastWhere((p) => !p.date.isAfter(target), orElse: () => last);
  if (identical(base, last) || base.date.isBefore(oldest)) return null;
  return (last.price - base.price) / base.price * 100;
}
