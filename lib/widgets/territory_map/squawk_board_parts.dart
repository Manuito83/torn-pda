import 'package:material_ui/material_ui.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/providers/squawk_boards_controller.dart';
import 'package:torn_pda/providers/squawk_host_controller.dart';

typedef RaceName = ({String id, String title});

List<RaceName> offeredRaces(SquawkHostController host) => [
  for (final l in racesOffered(host.progress.book, host.progress.level)) (id: l.id, title: l.title),
];

// Null if the racer has no access
RigKind? raceRig(SquawkHostController host, String race) =>
    racesOffered(host.progress.book, host.progress.level).where((l) => l.id == race).firstOrNull?.rig;

class BoardBody<T> extends StatelessWidget {
  const BoardBody({super.key, required this.load, required this.retry, required this.builder});

  final BoardLoad<T> load;
  final VoidCallback retry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) {
    final data = load.data;
    if (data != null) return builder(data);
    if (load.error == BoardError.failed) {
      return Center(
        child: TextButton.icon(
          onPressed: retry,
          icon: const Icon(Icons.refresh),
          label: const Text('Could not load. Retry'),
        ),
      );
    }
    if (load.error == BoardError.missing || load.state == BoardState.empty) {
      return const BoardNothing();
    }
    return const Center(child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2)));
  }
}

class BoardNothing extends StatelessWidget {
  const BoardNothing({super.key, this.text = 'Nothing yet'});

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Text(text, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
  );
}

class BoardMark extends StatelessWidget {
  const BoardMark(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(text, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
  );
}

class BoardRow extends StatelessWidget {
  const BoardRow({
    super.key,
    required this.place,
    required this.name,
    required this.tag,
    required this.value,
    this.detail,
    this.marks = const [],
    this.mine = false,
    this.onTap,
  });

  final String place, name, tag, value;
  final String? detail;
  final List<String> marks;
  final bool mine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final muted = colors.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      child: Container(
        color: mine ? colors.primary.withValues(alpha: 0.14) : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        child: Row(
          children: [
            SizedBox(
              width: 46,
              child: Text(place, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      if (tag.isNotEmpty) Text(tag, style: TextStyle(color: muted, fontSize: 12)),
                      for (final mark in marks) BoardMark(mark),
                    ],
                  ),
                  if (detail != null) Text(detail!, style: TextStyle(color: muted, fontSize: 11)),
                ],
              ),
            ),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class BoardList extends StatefulWidget {
  const BoardList({super.key, required this.rows, this.mine, this.empty = 'Nothing yet'});

  final List<Widget> rows;
  final Widget? mine;
  final String empty;

  @override
  State<BoardList> createState() => _BoardListState();
}

class _BoardListState extends State<BoardList> {
  final _listKey = GlobalKey();
  final _mineKey = GlobalKey();
  bool? _mineSeen;

  // Half a pixel off still counts
  void _look() {
    if (!mounted) return;
    final list = _listKey.currentContext?.findRenderObject() as RenderBox?;
    final row = _mineKey.currentContext?.findRenderObject() as RenderBox?;
    var seen = false;
    if (list != null && row != null && row.attached) {
      final top = row.localToGlobal(Offset.zero, ancestor: list).dy;
      seen = top >= -0.5 && top + row.size.height <= list.size.height + 0.5;
    }
    if (seen != _mineSeen) setState(() => _mineSeen = seen);
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows, mine = widget.mine;
    final at = mine is BoardRow ? rows.indexWhere((r) => r is BoardRow && r.mine) : -1;
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
    return Column(
      children: [
        Expanded(
          child: rows.isEmpty
              ? BoardNothing(text: widget.empty)
              : NotificationListener<Notification>(
                  onNotification: (n) {
                    if (n is ScrollNotification || n is ScrollMetricsNotification) {
                      WidgetsBinding.instance.addPostFrameCallback((_) => _look());
                    }
                    return false;
                  },
                  child: ListView.builder(
                    key: _listKey,
                    itemCount: rows.length,
                    itemBuilder: (_, i) => i == at ? KeyedSubtree(key: _mineKey, child: rows[i]) : rows[i],
                  ),
                ),
        ),
        if (mine != null && (_mineSeen == false || mine is! BoardRow)) ...[const Divider(height: 1), mine],
      ],
    );
  }
}

class BoardChips extends StatelessWidget {
  const BoardChips({super.key, required this.labels, required this.selected, required this.onPick});

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: SizedBox(
      width: double.infinity,
      child: Wrap(
        spacing: 6,
        children: [
          for (var i = 0; i < labels.length; i++)
            ChoiceChip(
              visualDensity: VisualDensity.compact,
              label: Text(labels[i]),
              selected: selected == i,
              onSelected: (_) => onPick(i),
            ),
        ],
      ),
    ),
  );
}
