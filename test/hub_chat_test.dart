import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torn_chat/chat_engine.dart';
import 'package:torn_chat_core/chat_models.dart';
import 'package:torn_pda/providers/chat/chat_controller.dart';
import 'package:torn_pda/providers/chat/hub/hub_client.dart';
import 'package:torn_pda/providers/chat/hub/hub_source.dart';
import 'package:torn_pda/providers/chat/pda_chat_prefs_store.dart';

class _OfflineHost implements ChatEngineHost {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('Unexpected host call');
}

const id = 'hub:legacy:9000001:7';
const root = HubSession.root;
const scout = {
  'id': 42,
  'player_id': 9000002,
  'player_name': 'Scout',
  'content': 'Hold the next hit.',
  'created_at': 1798761600,
};

Map<String, dynamic> snapshot([int? active]) => {
  'version': 1,
  'tenant': 'legacy',
  'faction': 11559,
  'player': 9000001,
  'active': active,
  'channels': [
    {'id': 7, 'name': 'War', 'unread': 1, 'writable': true},
    {'id': 8, 'name': 'News', 'unread': 0, 'writable': false},
  ],
  'messages': [if (active == 7) scout],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HubChatSource source;
  late ChatController chat;
  late List<ChatEvent> seen;
  late List<String> calls;

  Future<void> start({
    Stream<void> Function()? watch,
    HubRequest? handler,
    int player = 9000001,
    bool enabled = true,
  }) async {
    final engine = ChatEngine(_OfflineHost());
    calls = [];
    source = HubChatSource(
      engine,
      (_) async => !enabled
          ? null
          : HubSession(player, 11559, (path, body) async {
              calls.add(path);
              if (handler != null) return handler(path, body);
              if (path == '$root/read') return {'status': 'ok'};
              if (path == '$root/channels/7/messages') {
                return {...scout, 'id': 43, 'player_id': 9000001, 'content': body!['content']};
              }
              return snapshot(int.tryParse(Uri.parse(path).queryParameters['channel'] ?? ''));
            }, watch: watch),
    );
    chat = ChatController(source);
    seen = [];
    final subscription = source.events.listen(seen.add);
    addTearDown(() async {
      await engine.stop();
      chat.dispose();
      await subscription.cancel();
    });
    engine.start();
    await pumpEventQueue();
  }

  List<String> rooms() => chat.conversations.map((room) => room.id).toList();

  test('PDA opens a Hub room next to Faction and syncs its read cursor', () async {
    await start();
    await source.refreshRooms();
    await pumpEventQueue();
    expect(rooms(), containsAll(['faction', 'global', id]));
    expect(rooms().where((r) => r == id), hasLength(1));
    expect(chat.unreadFor(id), 1);
    chat.openConversation(id);
    await pumpEventQueue();
    expect(chat.messagesFor(id).single.sender.name, 'Scout');
    expect(chat.messagesFor('faction').any((m) => m.roomId == id), isFalse);
    await source.markRead(id);
    expect(calls, contains('$root/read'));
    expect(calls, contains('$root/sync?channel=7'));
  });

  for (final all in [false, true]) {
    test('inbox read (all=$all) uses the displayed cursor without opening a room', () async {
      final reads = <Map<String, dynamic>>[];
      final unread = {7: 42, 8: 55};
      await start(
        handler: (path, body) async {
          if (path == '$root/read') {
            reads.add(body!);
            unread.remove(body['channel_id']);
            return {'status': 'ok'};
          }
          final data = snapshot();
          for (final c in data['channels'] as List) {
            c['last_unread_id'] = unread[c['id']] ?? 0;
            c['unread'] = unread.containsKey(c['id']) ? 1 : 0;
          }
          return data;
        },
      );
      await source.refreshRooms();
      await pumpEventQueue();
      expect(chat.unreadFor(id), 1);
      if (all) {
        chat.markAllRead();
      } else {
        chat.markRead(id);
      }
      await pumpEventQueue();
      expect(reads, [
        {'channel_id': 7, 'message_id': 42},
        if (all) {'channel_id': 8, 'message_id': 55},
      ]);
      expect(chat.unreadFor(id), 0);
      expect(chat.unreadFor('hub:legacy:9000001:8'), all ? 0 : 1);
      expect(chat.messagesFor(id), isEmpty);
      expect(calls.where((path) => path.contains('?channel=')), isEmpty);
    });
  }

  test('an older Hub resolves the inbox cursor privately and a failed write restores unread', () async {
    await start(
      handler: (path, body) async {
        if (path == '$root/read') {
          expect(body, {'channel_id': 7, 'message_id': 42});
          throw StateError('offline');
        }
        return snapshot(path.contains('?') ? 7 : null);
      },
    );
    chat.markRead(id);
    await pumpEventQueue();
    expect(calls, containsAllInOrder(['$root/sync?channel=7', '$root/read']));
    expect(chat.messagesFor(id), isEmpty);
    expect(chat.unreadFor(id), 1);
  });

  test('an inbox read cannot clear a newer arrival with the same unread count', () async {
    var latest = 42;
    await start(
      handler: (path, body) async {
        if (path == '$root/read') {
          latest = 43;
          return {'status': 'ok'};
        }
        final data = snapshot();
        (data['channels'] as List).first['last_unread_id'] = latest;
        return data;
      },
    );
    chat.markRead(id);
    await pumpEventQueue();
    expect(calls.where((path) => path == '$root/read'), hasLength(1));
    expect(latest, 43);
    expect(chat.unreadFor(id), 1);
  });

  test('a read on another device clears the inbox without posting back', () async {
    final live = StreamController<void>.broadcast();
    addTearDown(live.close);
    var unread = 1;
    await start(
      watch: () => live.stream,
      handler: (path, body) async {
        final data = snapshot();
        (data['channels'] as List).first['unread'] = unread;
        return data;
      },
    );
    expect(chat.unreadFor(id), 1);
    unread = 0;
    live.add(null);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(chat.unreadFor(id), 0);
    expect(calls, isNot(contains('$root/read')));
  });

  test('disconnect cancels a pending inbox read before POST', () async {
    final pending = Completer<Map<String, dynamic>>();
    await start(handler: (path, body) async => path.contains('?') ? pending.future : snapshot());
    final read = source.markRead(id);
    expect(calls, contains('$root/sync?channel=7'));
    source.stopHub();
    pending.complete(snapshot(7));
    await read;
    expect(calls, isNot(contains('$root/read')));
  });

  test('only live text updates and read cursors invalidate the inbox', () {
    for (final type in ['read_cursor', 'message', 'edit', 'delete']) {
      expect(hubChatChanged({'type': type}), isTrue);
    }
    for (final type in ['typing', 'presence', 'draft_changed', 'private_read', 'private_update', 'discussion']) {
      expect(hubChatChanged({'type': type}), isFalse);
    }
  });

  test('photo and quote previews keep captions, omit tokens and link to the selected workspace', () async {
    const marker = '[Photo 0123456789abcdef0123456789abcdef]';
    final session = HubSession(
      9000001,
      11559,
      (_, _) async => {
        ...snapshot(7),
        'messages': [
          {
            ...scout,
            'content': '$marker\nPlan',
            'quote': {'player_name': 'Ace', 'content': '$marker\nMap'},
          },
          {...scout, 'id': 43, 'quote': null},
          {...scout, 'id': 44, 'content': 'Plain $marker'},
        ],
      },
      host: 'tm.tornhub.app',
    );
    final lines = (await session.sync(7)).messages;
    expect(
      lines.first.content,
      '↪ Ace: Photo · Map\n[View photo](https://tm.tornhub.app/chat?channel=7&message=42)\nPlan',
    );
    expect(lines[1].content, '↪ Original message unavailable\nHold the next hit.');
    expect(lines.last.content, 'Plain $marker');
  });

  test('opt-out and different PDA accounts never contact the Hub', () async {
    await start(enabled: false);
    expect(calls, isEmpty);
    expect(rooms(), contains('faction'));
    expect(rooms(), isNot(contains(id)));
  });

  test('different account cannot restore a link', () async {
    await start(player: 123);
    await source.refreshHub();
    expect(calls, isEmpty);
  });

  test('routes sends exactly once and never falls back to Torn', () async {
    await start();
    await source.send(id, 'hello', 'allowed');
    await source.send('hub:legacy:9000001:8', 'blocked', 'readonly');
    await source.send('hub:old:9000001:7', 'blocked', 'stale');
    await source.send(id, '/chain', 'command');
    await source.send('global', 'native', 'torn');
    await pumpEventQueue();
    expect(calls.where((path) => path.endsWith('/messages')), ['$root/channels/7/messages']);
    expect(seen.whereType<ChatMessageEvent>().map((e) => e.message.content), ['hello', 'native']);
    expect(seen.whereType<ChatSendResultEvent>().where((e) => !e.ok).map((e) => e.reqId), [
      'readonly',
      'stale',
      'command',
    ]);
  });

  test('access loss purges history even if an old response arrives later', () async {
    final pending = Completer<Map<String, dynamic>>();
    var request = 0;
    await start(
      handler: (path, body) async {
        if (path == '$root/read') return {};
        if (!path.contains('?')) return snapshot();
        if (++request == 1) return snapshot(7);
        if (request == 2) return pending.future;
        throw StateError('Forbidden');
      },
    );
    chat.openConversation(id);
    await pumpEventQueue();
    expect(chat.messagesFor(id), isNotEmpty);
    final stale = source.refreshHub();
    await source.refreshHub();
    pending.complete(snapshot(7));
    await stale;
    await pumpEventQueue();
    expect(rooms(), isNot(contains(id)));
    expect(rooms(), contains('faction'));
    expect(chat.messagesFor(id), isEmpty);
    expect(chat.lastMessageIn(id), isNull);
    expect(chat.unreadFor(id), 0);
  });

  test('disconnect while loading invalidates the response', () async {
    final pending = Completer<Map<String, dynamic>>();
    await start(handler: (_, _) => pending.future);
    source.stopHub();
    pending.complete(snapshot());
    await pumpEventQueue();
    expect(rooms(), isNot(contains(id)));
  });

  test('socket bursts coalesce and backgrounding releases the subscription', () async {
    final live = StreamController<void>.broadcast();
    addTearDown(live.close);
    await start(watch: () => live.stream);
    expect(live.hasListener, isTrue);
    final before = calls.length;
    live
      ..add(null)
      ..add(null);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(calls.length, before + 1);
    source.didChangeAppLifecycleState(AppLifecycleState.paused);
    expect(live.hasListener, isFalse);
    source.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(live.hasListener, isTrue);
  });

  test('hostnames must belong to a Hub workspace', () {
    for (final host in ['hub.tri.ovh', 'tm.tornhub.app']) {
      expect(validHubHost(host), isTrue);
    }
    for (final host in [
      'hub.tri.ovh.example.org',
      'a@tm.tornhub.app',
      'https://tm.tornhub.app',
      'tm.tornhub.app:8443',
      'tm.tornhub.app/path',
    ]) {
      expect(validHubHost(host), isFalse);
    }
  });

  test('wrong tenant, account, faction or version fails closed', () async {
    for (final entry in {'tenant': 'other', 'player': 123, 'faction': 12, 'version': 2, 'active': 9}.entries) {
      final session = HubSession(
        9000001,
        11559,
        (_, _) async => {...snapshot(), entry.key: entry.value},
        tenant: 'legacy',
      );
      await expectLater(session.sync(), throwsFormatException);
    }
  });

  test('only native drafts persist across sessions', () {
    final drafts = jsonEncode({id: 'private draft', 'faction': 'keep'});
    expect(jsonDecode(withoutHubDrafts(drafts)), {'faction': 'keep'});
  });

  test('deleted last message is removed from the native preview', () async {
    var deleted = false;
    await start(
      handler: (path, body) async {
        if (body != null) return {};
        if (!path.contains('?')) return snapshot();
        return {...snapshot(7), if (deleted) 'messages': []};
      },
    );
    chat.openConversation(id);
    await pumpEventQueue();
    expect(chat.lastMessageIn(id)?.sender.name, 'Scout');
    deleted = true;
    await source.refreshHub();
    await pumpEventQueue();
    expect(chat.lastMessageIn(id), isNull);
    expect(chat.messagesFor(id), isEmpty);
  });

  test('inbox storage contains no Hub messages, room names or counts', () {
    final raw = jsonEncode({
      'rooms': [
        {'id': 'faction'},
        {'id': id, 'name': 'private'},
      ],
      'last': {id: 'secret', 'faction': 'keep'},
      'unread': {id: 1},
    });
    expect(jsonDecode(withoutHubInbox(raw)), {
      'rooms': [
        {'id': 'faction'},
      ],
      'last': {'faction': 'keep'},
      'unread': {},
    });
  });

  const fixture = String.fromEnvironment('HUB_CONTRACT');
  if (fixture.isNotEmpty) {
    test('parse the FastAPI contract', () async {
      final session = HubSession(9000001, 11559, (_, _) async => jsonDecode(await File(fixture).readAsString()));
      final result = await session.sync(7);
      expect(result.active!.room.id, id);
      expect(result.messages.single.id, '$id:42');
      expect(result.active!.unread, 1);
    });
  }
}
