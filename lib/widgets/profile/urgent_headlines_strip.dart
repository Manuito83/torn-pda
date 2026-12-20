import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/chat/chat_faction_headlines.dart';
import 'package:torn_pda/models/chat/chat_player_card.dart';
import 'package:torn_pda/providers/theme_provider.dart';

class UrgentHeadlinesStrip extends StatefulWidget {
  final List<ChatFactionHeadline> headlines;
  final DateTime now;
  final ThemeProvider themeProvider;
  final void Function(String url, bool shortTap) openUrl;
  final void Function(int id) onHide;

  const UrgentHeadlinesStrip({
    required this.headlines,
    required this.now,
    required this.themeProvider,
    required this.openUrl,
    required this.onHide,
    super.key,
  });

  @override
  State<UrgentHeadlinesStrip> createState() => _UrgentHeadlinesStripState();
}

class _UrgentHeadlinesStripState extends State<UrgentHeadlinesStrip> {
  static const _buttonSize = BoxConstraints.tightFor(width: 40, height: 40);
  static const _arrowGap = SizedBox(width: 40);

  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = widget.themeProvider;
    final light = theme.currentTheme == AppTheme.light;
    final background = light
        ? Colors.orange[50]!
        : Color.alphaBlend(Colors.orange.withValues(alpha: 0.16), theme.canvas);
    final pill = light ? Colors.orange[100]! : Color.alphaBlend(Colors.orange.withValues(alpha: 0.3), theme.canvas);
    final line = light ? Colors.orange[200]! : Colors.orange[900]!;
    final text = theme.getTextColor(light ? Colors.deepOrange[900] : Colors.orange[200]);
    final headlines = widget.headlines;

    final Widget content;
    if (headlines.length == 1) {
      content = _row(headlines.first, text);
    } else if (_expanded) {
      content = InkWell(
        onTap: () => setState(() => _expanded = false),
        child: Column(
          children: [
            for (final h in headlines) _row(h, text, end: h == headlines.first ? _collapseButton(text) : _arrowGap),
          ],
        ),
      );
    } else {
      content = InkWell(onTap: () => setState(() => _expanded = true), child: _collapsed(text, pill));
    }

    return Material(
      color: background,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: line)),
        ),
        child: SafeArea(top: false, bottom: false, child: content),
      ),
    );
  }

  Widget _collapsed(Color text, Color pill) {
    final first = widget.headlines.first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
      child: Row(
        children: [
          Icon(Icons.campaign, size: 18, color: text),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              first.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: text),
            ),
          ),
          if (first.countdown) _countdown(first, text),
          Container(
            margin: const EdgeInsets.only(left: 8),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(color: pill, borderRadius: BorderRadius.circular(9)),
            child: Text(
              '+${widget.headlines.length - 1}',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: text),
            ),
          ),
          const SizedBox(width: 4),
          Icon(Icons.expand_more, size: 20, color: text),
        ],
      ),
    );
  }

  Widget _row(ChatFactionHeadline headline, Color text, {Widget? end}) {
    final url = headline.url;
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      child: Row(
        children: [
          Icon(Icons.campaign, size: 18, color: text),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              headline.text,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: text),
            ),
          ),
          if (headline.countdown) _countdown(headline, text),
          if (url != null)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Icon(Icons.open_in_new, size: 16, color: text, semanticLabel: 'Open link'),
            ),
        ],
      ),
    );

    return Row(
      children: [
        Expanded(
          child: url == null
              ? body
              : InkWell(
                  onTap: () => widget.openUrl(url, true),
                  onLongPress: () => widget.openUrl(url, false),
                  child: body,
                ),
        ),
        _button(Icons.close, 16, text, 'Hide this headline', () => widget.onHide(headline.id)),
        ?end,
      ],
    );
  }

  Widget _countdown(ChatFactionHeadline headline, Color text) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Text(
        ChatPlayerCard.span(headline.endAt.difference(widget.now)),
        style: TextStyle(fontSize: 11, color: text),
      ),
    );
  }

  Widget _collapseButton(Color color) =>
      _button(Icons.expand_less, 20, color, 'Show less', () => setState(() => _expanded = false));

  Widget _button(IconData icon, double size, Color color, String tooltip, VoidCallback onPressed) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, size: size, color: color),
      padding: EdgeInsets.zero,
      constraints: _buttonSize,
      onPressed: onPressed,
    );
  }
}
