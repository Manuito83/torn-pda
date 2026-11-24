import 'package:torn_pda/models/chaining/ranked_wars_model.dart';
import 'package:torn_pda/models/chat/chat_faction_ops.dart';

ChatWar? warOf(RankedWar? war, int factionId, DateTime now) {
  final info = war?.war;
  final factions = war?.factions;
  if (info?.start == null || factions == null || (info!.end ?? 0) != 0) return null;
  final start = DateTime.fromMillisecondsSinceEpoch(info.start! * 1000);
  final ours = factions['$factionId'];
  final other = factions.entries.where((e) => e.key != '$factionId').firstOrNull;
  final enemy = other?.value;
  if (start.isAfter(now) || ours == null || enemy == null) return null;
  return ChatWar(
    ours: ours.score ?? 0,
    theirs: enemy.score ?? 0,
    enemy: enemy.name ?? 'Enemy',
    start: start,
    target: info.target,
    enemyId: int.tryParse(other!.key),
  );
}
