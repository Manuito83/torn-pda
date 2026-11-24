import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/chat/chat_faction_ops.dart';
import 'package:torn_pda/models/chat/chat_models.dart';
import 'package:torn_pda/providers/chat/chat_controller.dart';
import 'package:torn_pda/providers/chat/chat_faction_ops.dart';
import 'package:torn_pda/providers/chat/chat_prefs.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';

import 'chat_fakes.dart';

void main() {
  useTempPathProvider();

  group('chain over line', () {
    final now = DateTime.fromMillisecondsSinceEpoch(1700011600 * 1000);
    late ChatPrefs prefs;
    late ChatController chat;
    late ChatFactionOps ops;
    var fetched = 0;
    Map<String, dynamic> report = chainReportJson();

    List<ChatMessage> locals() => chat.messagesFor('faction').where((m) => m.isLocal).toList();

    Future<void> settle(int calls) async {
      while (fetched < calls) {
        await Future.delayed(Duration.zero);
      }
      for (var i = 0; i < 5; i++) {
        await Future.delayed(Duration.zero);
      }
    }

    Future<void> chainEnds() async {
      ops.apply(chain: const ChatChain(hits: 120, seconds: 90), now: now);
      ops.apply(chain: const ChatChain(hits: 0, seconds: 0), now: now);
      await settle(fetched + 1);
    }

    setUp(() {
      chatRuntime().previews.resetForTests();
      fetched = 0;
      report = chainReportJson();
      chatRuntime().previews.fetchOwnChainReport = () async {
        fetched++;
        return report;
      };
      prefs = ChatPrefs();
      chat = ChatController(FakeChatSource(), prefs)..restoreUserId(7);
      ops = ChatFactionOps(chat, prefs, reportDelay: Duration.zero);
    });

    tearDown(() {
      chatRuntime().previews.resetForTests();
      chat.dispose();
    });

    test('says how the chain went and where the player stood', () async {
      await chainEnds();
      expect(
        locals().single.content,
        'Chain over: 250 hits, 1,842 respect - You: 29 hits, 285 respect (4th of 32) - only you see this',
      );
    });

    test('one line per chain, even if the same report comes back', () async {
      await chainEnds();
      await chainEnds();
      expect(fetched, 2);
      expect(locals(), hasLength(1));
      expect(prefs.lastChainReport, 20946793);
    });

    test('a report from an older chain is not announced', () async {
      report = chainReportJson(end: 1700011600 - 3600);
      await chainEnds();
      expect(locals(), isEmpty);
    });

    test('a chain that ends in cooldown counts too', () async {
      ops.apply(chain: const ChatChain(hits: 120, seconds: 90), now: now);
      ops.apply(chain: const ChatChain(hits: 0, seconds: 300, cooldown: true), now: now);
      await settle(1);
      expect(locals(), hasLength(1));
    });
  });

  group('war over line', () {
    final now = DateTime.fromMillisecondsSinceEpoch(1700100000 * 1000);
    final war = ChatWar(ours: 3000, theirs: 2900, enemy: 'Umbrella', start: now);
    late ChatPrefs prefs;
    late ChatController chat;
    late ChatFactionOps ops;
    var listed = 0;
    var reports = 0;
    int endedAt = 1700100000 - 120;

    List<ChatMessage> locals() => chat.messagesFor('faction').where((m) => m.isLocal).toList();

    Map<String, dynamic> member(int id, double score, int attacks) => {'id': id, 'score': score, 'attacks': attacks};

    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await Future.delayed(Duration.zero);
      }
    }

    Future<void> warEnds() async {
      ops.watchWar(war, 111, now);
      ops.watchWar(null, 111, now);
      await settle();
    }

    setUp(() {
      chatRuntime().previews.resetForTests();
      listed = 0;
      reports = 0;
      endedAt = 1700100000 - 120;
      chatRuntime().previews.fetchOwnWars = () async {
        listed++;
        return {
          'rankedwars': [
            {'id': 25000, 'start': 1, 'end': 1700000000},
            {'id': 25579, 'start': 2, 'end': endedAt},
          ],
        };
      };
      chatRuntime().previews.fetchWarReport = (id) async {
        reports++;
        return {
          'rankedwarreport': {
            'id': id,
            'winner': 111,
            'factions': [
              {
                'id': 111,
                'score': 3120,
                'members': [member(1, 90, 20), member(2, 60, 14), member(7, 45.4, 12), member(3, 10, 3)],
              },
              {'id': 222, 'score': 2980, 'members': <Map>[]},
            ],
          },
        };
      };
      prefs = ChatPrefs();
      chat = ChatController(FakeChatSource(), prefs)..restoreUserId(7);
      ops = ChatFactionOps(chat, prefs, reportDelay: Duration.zero);
    });

    tearDown(() {
      chatRuntime().previews.resetForTests();
      chat.dispose();
    });

    test('says who won and how the player did, once per war', () async {
      await warEnds();
      expect(
        locals().single.content,
        'War over: won 3,120 to 2,980 - You: 45 score, 12 hits (3rd) - only you see this',
      );
      await warEnds();
      expect(locals(), hasLength(1));
      expect((listed, reports), (2, 1));
      expect(prefs.lastWarReport, 25579);
    });

    test('a war list without a recent end announces nothing', () async {
      endedAt = 1700100000 - 7200;
      await warEnds();
      expect((listed, reports), (1, 0));
      expect(locals(), isEmpty);
    });
  });
}
