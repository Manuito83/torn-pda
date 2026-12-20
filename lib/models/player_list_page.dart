import 'package:torn_pda/models/api_v2/torn_v2.swagger.dart';

class PlayerListEntry {
  const PlayerListEntry({
    required this.id,
    required this.name,
    required this.level,
    required this.factionId,
    required this.lastAction,
    required this.status,
  });

  final int id;
  final String name;
  final int level;
  final int? factionId;
  final UserLastAction lastAction;
  final UserStatus status;

  static PlayerListEntry? tryParse(Object? row) {
    if (row is! Map<String, dynamic>) return null;
    try {
      return PlayerListEntry(
        id: (row['id'] as num).toInt(),
        name: row['name'] as String,
        level: (row['level'] as num).toInt(),
        factionId: (row['faction_id'] as num?)?.toInt(),
        lastAction: UserLastAction.fromJson(row['last_action'] as Map<String, dynamic>),
        status: UserStatus.fromJson(row['status'] as Map<String, dynamic>),
      );
    } on TypeError {
      return null;
    }
  }
}

class PlayerListPage {
  const PlayerListPage({required this.players, required this.rows, required this.hasNext});

  final List<PlayerListEntry> players;
  final int rows;
  final bool hasNext;

  static PlayerListPage? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final rows = json['playerlists'];
    if (rows is! List) return null;
    final metadata = json['_metadata'];
    final links = metadata is Map<String, dynamic> ? metadata['links'] : null;
    final players = [
      for (final row in rows)
        if (PlayerListEntry.tryParse(row) case final entry?) entry,
    ];
    if (rows.isNotEmpty && players.isEmpty) return null;
    return PlayerListPage(
      players: players,
      rows: rows.length,
      hasNext: links is Map<String, dynamic> && links['next'] != null,
    );
  }
}
