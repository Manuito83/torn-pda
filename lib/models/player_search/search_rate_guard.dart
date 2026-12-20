// Torn: 20 searches per minute
class SearchRateGuard {
  static const int limit = 20;
  static const Duration window = Duration(minutes: 1);

  final List<DateTime> _recent = [];

  int? secondsToWait(DateTime now) {
    _recent.removeWhere((time) => now.difference(time) >= window);
    if (_recent.length < limit) return null;
    final left = window - now.difference(_recent.first);
    return (left.inMilliseconds / 1000).ceil();
  }

  void record(DateTime now) => _recent.add(now);

  void markExhausted(DateTime now) {
    _recent
      ..clear()
      ..addAll(List.filled(limit, now));
  }
}
