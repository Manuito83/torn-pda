import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/chat/chat_faction_headlines.dart';
import 'package:torn_pda/models/faction/faction_headlines.dart';

void main() {
  final now = DateTime(2027, 1, 10, 12);

  ChatFactionHeadline headline(int id, {bool urgent = false, int startMin = -15, int endMin = 15}) =>
      ChatFactionHeadline(
        id: id,
        text: 'x',
        urgent: urgent,
        startAt: now.add(Duration(minutes: startMin)),
        endAt: now.add(Duration(minutes: endMin)),
      );

  List<Object?> split(
    List<ChatFactionHeadline> list, {
    required bool onlyUrgent,
    required bool urgentOnTop,
    Set<int> hidden = const {},
  }) {
    final result = splitHeadlines(list, now, onlyUrgent: onlyUrgent, urgentOnTop: urgentOnTop, hidden: hidden);
    return [result.top.map((h) => h.id).toList(), result.inPlace?.map((h) => h.id).toList()];
  }

  test('urgent on top leaves the rest in place', () {
    final mixed = [headline(1), headline(2, urgent: true), headline(3, urgent: true, endMin: -1)];

    expect(split(mixed, onlyUrgent: false, urgentOnTop: false), [
      <int>[],
      [2, 1],
    ]);
    expect(split(mixed, onlyUrgent: false, urgentOnTop: true), [
      [2],
      [1],
    ]);
    expect(split(mixed, onlyUrgent: true, urgentOnTop: false), [
      <int>[],
      [2],
    ]);
    expect(split(mixed, onlyUrgent: true, urgentOnTop: true), [
      [2],
      null,
    ]);
  });

  test('hidden headlines stay out and a card emptied by hiding goes away', () {
    final list = [headline(1), headline(2, urgent: true), headline(3, urgent: true, startMin: -1)];

    expect(split(list, onlyUrgent: false, urgentOnTop: true, hidden: {3, 1}), [
      [2],
      null,
    ]);
    expect(split(list, onlyUrgent: false, urgentOnTop: false, hidden: {1, 2, 3}), [<int>[], null]);
  });

  test('no headlines in force keeps the ticker with its empty text', () {
    final ended = [headline(1, endMin: -1), headline(2, urgent: true, startMin: 5)];

    expect(split(ended, onlyUrgent: false, urgentOnTop: false), [<int>[], <int>[]]);
    expect(split(ended, onlyUrgent: false, urgentOnTop: true), [<int>[], <int>[]]);
    expect(split(ended, onlyUrgent: true, urgentOnTop: true), [<int>[], null]);
    expect(split([headline(2, urgent: true)], onlyUrgent: false, urgentOnTop: true), [
      [2],
      null,
    ]);
  });
}
