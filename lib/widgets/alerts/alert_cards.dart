import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/providers/theme_provider.dart';

export 'package:torn_pda/widgets/chat/chat_alert_row.dart';

enum AlertChipKind { neutral, warning, critical }

class AlertGroupCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final int? on;
  final int? total;
  final List<Widget> children;
  final ThemeProvider theme;

  const AlertGroupCard({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
    required this.theme,
    this.on,
    this.total,
  });

  @override
  Widget build(BuildContext context) {
    final bool light = theme.currentTheme == AppTheme.light;
    final line = theme.mainText.withValues(alpha: light ? 0.10 : 0.09);
    final rows = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      if (i > 0) rows.add(Divider(height: 1, thickness: 1, color: line));
      rows.add(children[i]);
    }

    final Color surface = theme.currentTheme == AppTheme.extraDark
        ? Color.alphaBlend(Colors.white.withValues(alpha: 0.06), theme.cardColor)
        : theme.cardColor;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.mainText.withValues(alpha: light ? 0.12 : 0.14)),
        boxShadow: light
            ? [BoxShadow(color: Colors.black.withValues(alpha: 0.07), blurRadius: 8, offset: const Offset(0, 2))]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Row(
              children: [
                Icon(icon, size: 18, color: Colors.blueGrey[300]),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title.toUpperCase(),
                    style: TextStyle(fontSize: 11, letterSpacing: 1.2, color: theme.mainText.withValues(alpha: 0.7)),
                  ),
                ),
                if (on != null && total != null)
                  Text(
                    "$on / $total",
                    style: TextStyle(
                      fontSize: 11,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: theme.mainText.withValues(alpha: 0.7),
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: line),
          ...rows,
        ],
      ),
    );
  }
}

class AlertSubRows extends StatelessWidget {
  final List<Widget> children;
  final ThemeProvider theme;

  const AlertSubRows({super.key, required this.children, required this.theme});

  @override
  Widget build(BuildContext context) {
    final bool light = theme.currentTheme == AppTheme.light;
    final line = theme.mainText.withValues(alpha: 0.08);
    final rows = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      if (i > 0) rows.add(Divider(height: 1, thickness: 1, color: line, indent: 24));
      rows.add(children[i]);
    }

    return Container(
      color: light ? Colors.black.withValues(alpha: 0.05) : Colors.white.withValues(alpha: 0.05),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
    );
  }
}

class AlertChip extends StatelessWidget {
  final String label;
  final AlertChipKind kind;

  const AlertChip(this.label, {super.key, this.kind = AlertChipKind.neutral});

  @override
  Widget build(BuildContext context) {
    final bool light = (DefaultTextStyle.of(context).style.color?.computeLuminance() ?? 1) < 0.5;
    final Color tone = switch (kind) {
      AlertChipKind.critical => light ? Colors.red[800]! : Colors.red[400]!,
      AlertChipKind.warning => light ? Colors.deepOrange[900]! : Colors.amber[600]!,
      AlertChipKind.neutral => light ? Colors.blueGrey[800]! : Colors.blueGrey[300]!,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: light ? 0.10 : 0.16),
        border: Border.all(color: tone.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, color: tone, fontWeight: kind == AlertChipKind.neutral ? null : FontWeight.w600),
      ),
    );
  }
}
