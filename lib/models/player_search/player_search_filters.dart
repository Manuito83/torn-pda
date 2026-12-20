// Torn accepts only one of these
enum PlayerSearchStatus {
  okay('isOkay'),
  noFaction('notInFaction');

  const PlayerSearchStatus(this.apiValue);
  final String apiValue;
}

enum InactiveSince {
  week('lastActionWeekAgo'),
  month('lastActionMonthAgo'),
  year('lastActionYearAgo');

  const InactiveSince(this.apiValue);
  final String apiValue;
}

enum PlayerSearchSort {
  level('level'),
  lastAction('last_action'),
  age('age');

  const PlayerSearchSort(this.apiValue);
  final String apiValue;
}

class PlayerSearchFilters {
  const PlayerSearchFilters({
    this.minLevel,
    this.maxLevel,
    this.status,
    this.inactiveSince,
    this.minOffences,
    this.maxOffences,
    this.minDaysOld,
    this.maxDaysOld,
    this.sortBy = PlayerSearchSort.level,
    this.descending = false,
  });

  final int? minLevel;
  final int? maxLevel;
  final PlayerSearchStatus? status;
  final InactiveSince? inactiveSince;
  final int? minOffences;
  final int? maxOffences;
  final int? minDaysOld;
  final int? maxDaysOld;
  final PlayerSearchSort sortBy;
  final bool descending;

  Map<String, String> toQuery() {
    final filters = [
      ?status?.apiValue,
      ?inactiveSince?.apiValue,
      ..._range('level', minLevel, maxLevel),
      ..._range('offences', minOffences, maxOffences),
      ..._range('daysOld', minDaysOld, maxDaysOld),
    ];
    return {
      if (filters.isNotEmpty) 'filters': filters.join(','),
      'sortby': sortBy.apiValue,
      'sort': descending ? 'DESC' : 'ASC',
    };
  }

  static List<String> _range(String field, int? min, int? max) {
    if (min != null && max != null && min == max) return ['$field:=:$min'];
    return [if (min != null) '$field:>=:$min', if (max != null) '$field:<=:$max'];
  }
}
