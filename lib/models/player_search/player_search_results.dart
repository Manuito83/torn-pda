class PlayerSearchResult {
  const PlayerSearchResult({
    required this.id,
    required this.name,
    required this.level,
    required this.online,
    required this.factionId,
    this.faction,
  });

  final int id;
  final String name;
  final int level;
  final String online;
  final int factionId;

  // Faction icon text, "Leader of Night Owls"
  final String? faction;

  bool get hasFaction => factionId != 0;

  factory PlayerSearchResult.fromJson(Map<String, dynamic> json) {
    String? faction;
    for (final icon in (json['icons'] as List?) ?? const []) {
      if (icon is Map && icon['id'] == 9 && icon['description'] is String) {
        faction = icon['description'] as String;
      }
    }
    return PlayerSearchResult(
      id: (json['id'] as num).toInt(),
      name: json['name'] is String ? json['name'] as String : '',
      level: json['level'] is num ? (json['level'] as num).toInt() : 0,
      online: json['online'] is String ? json['online'] as String : '',
      factionId: json['faction_id'] is num ? (json['faction_id'] as num).toInt() : 0,
      faction: faction,
    );
  }
}

class PlayerSearchResults {
  const PlayerSearchResults({required this.players, this.total, this.next});

  final List<PlayerSearchResult> players;
  final int? total;

  // Next link query, offset or cursor
  final Map<String, String>? next;

  factory PlayerSearchResults.fromJson(Map<String, dynamic> json) {
    final metadata = json['_metadata'] as Map<String, dynamic>?;
    final nextUrl = (metadata?['links'] as Map<String, dynamic>?)?['next'] as String?;
    final next = nextUrl == null ? null : (Map.of(Uri.parse(nextUrl).queryParameters)..remove(''));
    return PlayerSearchResults(
      players: [
        for (final player in (json['search'] as List?) ?? const [])
          if (player is Map<String, dynamic> && player['id'] is num) PlayerSearchResult.fromJson(player),
      ],
      total: (metadata?['total'] as num?)?.toInt(),
      next: next == null || next.isEmpty ? null : next,
    );
  }
}

List<PlayerSearchResult> sortByFairFight(List<PlayerSearchResult> players, double? Function(int id) fairFight) {
  final indexed = players.indexed.toList();
  indexed.sort((a, b) {
    final ffA = fairFight(a.$2.id);
    final ffB = fairFight(b.$2.id);
    if (ffA == null && ffB == null) return a.$1.compareTo(b.$1);
    if (ffA == null) return 1;
    if (ffB == null) return -1;
    final byFf = ffB.compareTo(ffA);
    return byFf != 0 ? byFf : a.$1.compareTo(b.$1);
  });
  return [for (final (_, player) in indexed) player];
}
