import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_chat/chat_engine.dart';
import 'package:torn_chat/src/demo_chat.dart';
import 'package:torn_chat/src/demo_chat_data.dart';
import 'package:torn_chat/torn_chat_source.dart';
import 'package:torn_chat_core/chat_models.dart';

class _NoHost implements ChatEngineHost {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('host used: ${invocation.memberName}');
}

class _NoNetwork extends HttpOverrides {
  int attempts = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    attempts++;
    throw const SocketException('network used');
  }
}

void main() {
  late DemoChat chat;
  late List<ChatEvent> events;

  setUp(() {
    chat = DemoChat(incomingEvery: const Duration(days: 1));
    events = [];
    chat.events.listen(events.add);
  });

  tearDown(() => chat.disconnect(quiet: true));

  test('connecting loads rooms and private chats newest first', () async {
    chat.connect();
    await pumpEventQueue();

    expect(events.whereType<ChatReadyEvent>().single.myUserId, demoMyId);
    expect(events.whereType<ChatRoomsEvent>().single.rooms.map((r) => r.id), ['global', 'trade', 'faction']);
    final dms = events.whereType<ChatDmsEvent>().single.dms;
    expect(dms.map((d) => d.peer!.name), ['DemoTraveler', 'DemoTrader', 'DemoMedic']);
    expect(events.whereType<ChatUnreadEvent>().single.counts['faction'], 1);
  });

  test('sending adds the message to the room and settles it', () async {
    chat.connect();
    chat.send('trade', 'Selling a plushie set', 'req-1');
    await pumpEventQueue();

    final last = chat.messagesIn('trade').last;
    expect((last.content, last.reqId, last.sender.id), ('Selling a plushie set', 'req-1', demoMyId));
    expect(events.whereType<ChatMessageEvent>().single.message.id, last.id);
    expect(events.whereType<ChatSendResultEvent>().single.ok, isTrue);
  });

  test('first message to a player opens a private chat on top', () async {
    chat.connect();
    chat.send('dm:9000005', 'Ready for the war', 'req-2');
    await pumpEventQueue();

    expect(events.whereType<ChatDmsEvent>().last.dms.first.id, 'dm:9000005');
  });

  test('sending to a blocked player fails and keeps the chat as it was', () async {
    chat.connect();
    final before = chat.messagesIn('dm:9000002').length;
    expect(chat.setBlocked(9000002, true), isTrue);
    chat.send('dm:9000002', 'Hello?', 'req-3');
    await pumpEventQueue();

    expect(chat.messagesIn('dm:9000002').length, before);
    expect(events.whereType<ChatSendResultEvent>().single.ok, isFalse);
  });

  test('incoming messages count as unread only outside the open room', () async {
    chat.connect();
    chat.openRoom('dm:9000002');
    chat.deliverNext();
    chat.deliverNext();
    await pumpEventQueue();

    final arrived = events.whereType<ChatMessageEvent>().toList();
    expect([for (final e in arrived) (e.message.roomId, e.unread)], [('dm:9000002', null), ('faction', 2)]);
  });

  test('nothing is emitted while disconnected', () async {
    chat.connect();
    chat.disconnect();
    await pumpEventQueue();
    events.clear();

    chat.refreshRooms();
    chat.send('global', 'Anyone?', 'req-4');
    await pumpEventQueue();

    expect(events, isEmpty);
    expect(chat.messagesIn('global').where((m) => m.reqId == 'req-4'), isEmpty);
  });

  test('a whole session through the engine never touches the network or the host', () async {
    final network = _NoNetwork();
    await HttpOverrides.runZoned(() async {
      final engine = ChatEngine(_NoHost());
      final source = TornChatSource(engine);
      final seen = <ChatEvent>[];
      source.events.listen(seen.add);

      engine.start();
      await pumpEventQueue();
      expect(source.available, isTrue);
      await source.openRoom('global');
      await source.send('global', 'Hi all', 'req-5');
      await source.search('demo');
      await source.online([9000002, 9000004]);
      await source.peek(['trade']);
      await source.loadRecentDms();
      final note = await source.createNote('Targets', 'Hit list');
      await source.saveNote(note!.copyWith(text: 'Hit list updated'), Duration.zero);
      expect((await source.notes())!.single.text, 'Hit list updated');
      await engine.stop();
      await pumpEventQueue();

      expect(source.available, isFalse);
      expect(seen.whereType<ChatConnectionEvent>().map((e) => e.state), [
        ChatConnection.connected,
        ChatConnection.disconnected,
      ]);
      expect(seen.whereType<ChatSearchEvent>().single.users, hasLength(4));
    }, createHttpClient: network.createHttpClient);

    expect(network.attempts, 0);
  });
}
