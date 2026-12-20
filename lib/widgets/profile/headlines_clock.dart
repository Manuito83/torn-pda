import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/chat/chat_faction_headlines.dart';

/// Repaints when a headline starts, ends or its countdown moves
class HeadlinesClock extends StatefulWidget {
  final List<ChatFactionHeadline> headlines;
  final Widget Function(DateTime now) builder;

  const HeadlinesClock({required this.headlines, required this.builder, super.key});

  @override
  State<HeadlinesClock> createState() => _HeadlinesClockState();
}

class _HeadlinesClockState extends State<HeadlinesClock> {
  static const _longestWait = Duration(hours: 1);
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _schedule(DateTime now) {
    _timer?.cancel();
    final live = widget.headlines.where((h) => h.liveAt(now)).toList();
    final waits = [?chatHeadlinesNextChange(widget.headlines, now)?.difference(now), ?chatHeadlinesTick(live, now)];
    if (waits.isEmpty) return;
    final wait = waits.fold(_longestWait, (a, b) => b < a ? b : a);
    _timer = Timer(wait, () {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    _schedule(now);
    return widget.builder(now);
  }
}
