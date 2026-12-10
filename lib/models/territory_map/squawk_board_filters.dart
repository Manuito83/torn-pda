enum BoardScope { everyone, myFaction, friends }

// unknown: capped, caller did not say
enum StandingKind { ranked, outsideTop, none, unknown }

abstract interface class BoardPerson {
  int get id;
  String get name;
  int get faction;
  String get tag;
}

typedef BoardStanding<T> = ({StandingKind kind, T? row, int? place});

class BoardFilter {
  const BoardFilter({
    this.scope = BoardScope.everyone,
    this.myId = 0,
    this.myFaction = 0,
    this.friendIds = const {},
    this.query = '',
  });

  final BoardScope scope;
  final int myId, myFaction;
  final Set<int> friendIds;
  final String query;
}

bool matchesBoardQuery(String query, String name, String tag) {
  final q = query.trim().toLowerCase();
  return q.isEmpty || name.toLowerCase().contains(q) || tag.toLowerCase().contains(q);
}

List<T> filterBoard<T extends BoardPerson>(List<T> rows, BoardFilter filter) => rows.where((row) {
  final inScope = switch (filter.scope) {
    BoardScope.everyone => true,
    BoardScope.myFaction => filter.myFaction > 0 && row.faction == filter.myFaction,
    BoardScope.friends => row.id == filter.myId || filter.friendIds.contains(row.id),
  };
  return inScope && matchesBoardQuery(filter.query, row.name, row.tag);
}).toList();

BoardStanding<T> standingOf<T extends BoardPerson>(
  List<T> rows,
  int myId,
  int Function(T row) place, {
  bool capped = false,
  bool? hasEntry,
}) {
  final mine = rows.where((row) => row.id == myId).firstOrNull;
  if (mine != null) return (kind: StandingKind.ranked, row: mine, place: place(mine));
  final kind = switch ((capped, hasEntry)) {
    (false, _) || (_, false) => StandingKind.none,
    (true, true) => StandingKind.outsideTop,
    (true, null) => StandingKind.unknown,
  };
  return (kind: kind, row: null, place: null);
}
