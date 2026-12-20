import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/player_search/player_search_results.dart';

class PlayerSearchTile extends StatelessWidget {
  const PlayerSearchTile({super.key, required this.player, this.onTap, this.leading, this.trailing});

  final PlayerSearchResult player;
  final VoidCallback? onTap;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final faction = player.faction ?? (player.hasFaction ? 'Faction ${player.factionId}' : null);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            ?leading,
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(Icons.circle, size: 8, color: _onlineColor(player.online)),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${player.name} [${player.id}]',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                  Text(
                    ['Lv ${player.level}', player.online, ?faction].join(' - '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }

  Color _onlineColor(String online) => switch (online) {
    'Online' => Colors.green,
    'Idle' => Colors.orange,
    _ => Colors.grey,
  };
}
