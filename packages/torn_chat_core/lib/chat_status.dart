import 'travel.dart';

/// 3m 40s, 8m, 2h 5m, 45s
String chatStatusDuration(int seconds) {
  if (seconds <= 0) return '0s';
  final units = [
    (seconds ~/ 86400, 'd'),
    (seconds % 86400 ~/ 3600, 'h'),
    (seconds % 3600 ~/ 60, 'm'),
    (seconds % 60, 's'),
  ];
  final first = units.indexWhere((u) => u.$1 > 0);
  return [
    for (final u in units.skip(first).take(2))
      if (u.$1 > 0) '${u.$1}${u.$2}',
  ].join(' ');
}

class ChatPlayerStatus {
  const ChatPlayerStatus(this.state, {this.description = '', this.until});

  final String state;
  final String description;
  final DateTime? until;

  static const _ranked = ['Okay', 'Hospital', 'Jail', 'Traveling', 'Abroad', 'Federal', 'Fallen'];

  static ChatPlayerStatus? from(String? state, String? description, dynamic until) {
    if (state == null || state.isEmpty) return null;
    final seconds = until is int ? until : int.tryParse('$until') ?? 0;
    return ChatPlayerStatus(
      state,
      description: description ?? '',
      until: seconds > 0 ? DateTime.fromMillisecondsSinceEpoch(seconds * 1000) : null,
    );
  }

  int get rank {
    final at = _ranked.indexOf(state);
    return at < 0 ? _ranked.length : at;
  }

  /// Null once over, before any refresh
  Duration? left(DateTime now) => until != null && until!.isAfter(now) ? until!.difference(now) : null;

  /// "Hospital 12m 30s", "To Japan", "From Japan", "In Japan"
  String label(DateTime now) {
    final trip = state == 'Traveling' ? parseTrip(description) : null;
    if (trip != null) return trip.$2 == TravelDirection.returning ? 'From ${trip.$1}' : 'To ${trip.$1}';
    if (state == 'Abroad' && description.startsWith('In ')) return description;
    final seconds = left(now)?.inSeconds;
    return seconds == null ? state : '$state ${chatStatusDuration(seconds)}';
  }

  /// "Traveling to Mexico", "Traveling from Switzerland"
  static String? trip(String description) => switch (parseTrip(description)) {
    null => null,
    (final country, TravelDirection.returning) => 'Traveling from $country',
    (final country, _) => 'Traveling to $country',
  };

  static int compare(ChatPlayerStatus? a, ChatPlayerStatus? b, DateTime now) {
    final ranks = (a?.rank ?? _ranked.length).compareTo(b?.rank ?? _ranked.length);
    if (ranks != 0) return ranks;
    const far = Duration(days: 3650);
    return (a?.left(now) ?? far).compareTo(b?.left(now) ?? far);
  }
}
