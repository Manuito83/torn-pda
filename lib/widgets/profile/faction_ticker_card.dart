import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/chat/chat_faction_headlines.dart';
import 'package:torn_pda/models/chat/chat_player_card.dart';
import 'package:torn_pda/providers/theme_provider.dart';

class FactionTickerCard extends StatelessWidget {
  final List<ChatFactionHeadline> headlines;
  final DateTime now;
  final ThemeProvider themeProvider;
  final void Function(String url, bool shortTap) openUrl;
  final void Function(int id) onHide;

  const FactionTickerCard({
    required this.headlines,
    required this.now,
    required this.themeProvider,
    required this.openUrl,
    required this.onHide,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final muted = themeProvider.mainText.withValues(alpha: 0.7);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 15, 15, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('FACTION TICKER', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (headlines.isEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 10, bottom: 5),
                child: Text('No active headlines', style: TextStyle(fontSize: 13, color: muted)),
              ),
            for (final headline in headlines) _row(headline, muted),
          ],
        ),
      ),
    );
  }

  Widget _row(ChatFactionHeadline headline, Color muted) {
    final urgentColor = themeProvider.getTextColor(Colors.orange[800]);
    final url = headline.url;

    final row = Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 0, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1, right: 8),
            child: Icon(
              headline.urgent ? Icons.campaign : Icons.chevron_right,
              size: 18,
              color: headline.urgent ? urgentColor : muted,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headline.text,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: headline.urgent ? FontWeight.bold : FontWeight.normal,
                    color: headline.urgent ? urgentColor : null,
                  ),
                ),
                if (headline.countdown)
                  Text(
                    'Ends in ${ChatPlayerCard.span(headline.endAt.difference(now))}',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
              ],
            ),
          ),
          if (url != null) Icon(Icons.open_in_new, size: 16, color: muted),
        ],
      ),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: url == null
              ? row
              : InkWell(onTap: () => openUrl(url, true), onLongPress: () => openUrl(url, false), child: row),
        ),
        IconButton(
          tooltip: 'Hide this headline',
          icon: Icon(Icons.close, size: 16, color: muted),
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          onPressed: () => onHide(headline.id),
        ),
      ],
    );
  }
}
