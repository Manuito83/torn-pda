import 'package:torn_pda/models/chat/chat_faction_headlines.dart';

const factionHeadlinesUrl = 'https://www.torn.com/factions.php?step=your';

/// Null [inPlace] hides the ticker section
({List<ChatFactionHeadline> top, List<ChatFactionHeadline>? inPlace}) splitHeadlines(
  List<ChatFactionHeadline> headlines,
  DateTime now, {
  required bool onlyUrgent,
  required bool urgentOnTop,
  Set<int> hidden = const {},
}) {
  final shown = chatHeadlinesShown(headlines, now: now, closed: hidden, urgentOnly: onlyUrgent);
  final top = urgentOnTop ? shown.where((h) => h.urgent).toList() : <ChatFactionHeadline>[];
  final rest = urgentOnTop ? shown.where((h) => !h.urgent).toList() : shown;
  if (rest.isNotEmpty) return (top: top, inPlace: rest);
  final noneActive = chatHeadlinesShown(headlines, now: now, urgentOnly: onlyUrgent).isEmpty;
  return (top: top, inPlace: noneActive && !(onlyUrgent && urgentOnTop) ? const [] : null);
}
