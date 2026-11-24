import 'dart:math';

typedef StockPoint = ({int at, int quantity});

/// A `stocks-main` document, times in epoch seconds
class StockHistory {
  StockHistory({
    required List<StockPoint> points,
    this.lastEmpty = 0,
    this.lastRestock = 0,
    List<int> restockElapsed = const [],
    List<int> selloutElapsed = const [],
  }) : points = List.unmodifiable(points),
       restockElapsed = List.unmodifiable(restockElapsed),
       selloutElapsed = List.unmodifiable(selloutElapsed);

  final List<StockPoint> points;
  final int lastEmpty;
  final int lastRestock;
  final List<int> restockElapsed;
  final List<int> selloutElapsed;

  int get shelf => points.fold(0, (top, point) => max(top, point.quantity));

  factory StockHistory.fromJson(Map<String, dynamic>? json) {
    int toInt(dynamic value) => value is num ? value.toInt() : 0;
    List<int> toInts(dynamic value) => value is List ? value.whereType<num>().map((e) => e.toInt()).toList() : <int>[];

    final points = <StockPoint>[];
    final map = json?['periodicMap'];
    if (map is Map) {
      map.forEach((key, value) {
        final at = int.tryParse(key.toString());
        if (at != null && value is num) points.add((at: at, quantity: value.toInt()));
      });
      points.sort((a, b) => a.at.compareTo(b.at));
    }

    return StockHistory(
      points: points,
      lastEmpty: toInt(json?['lastEmpty']),
      lastRestock: toInt(json?['lastRestock']),
      restockElapsed: toInts(json?['restockElapsed']),
      selloutElapsed: toInts(json?['selloutElapsed']),
    );
  }
}

int medianOfSorted(List<int> sorted) {
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) ~/ 2;
}
