import 'package:torn_chat_core/chat_models.dart';
import 'package:torn_chat_core/chat_notepad.dart';
import 'package:torn_chat_core/chat_source.dart';

import 'chat_engine.dart';

class TornChatSource implements ChatSource {
  TornChatSource(this._engine);

  final ChatEngine _engine;

  @override
  bool get available => false;

  @override
  Stream<ChatEvent> get events => const Stream<ChatEvent>.empty();

  @override
  Future<void> openRoom(String roomId) async {}

  @override
  Future<void> closeRoom() async {}

  @override
  Future<void> loadOlder(String roomId, DateTime before) async {}

  @override
  Future<void> pause(List<String> roomIds) async {}

  @override
  Future<void> refreshRooms() async {}

  @override
  Future<void> refreshUnread() async {}

  @override
  Future<void> refreshDms({bool force = false}) async {}

  @override
  Future<void> loadRecentDms({int offset = 0}) async {}

  @override
  Future<void> peek(List<String> roomIds) async {}

  @override
  Future<void> search(String name) async {}

  @override
  Future<void> online(List<int> userIds) async {}

  @override
  Future<void> touch() async {}

  @override
  Future<void> markRead(String roomId) async {}

  @override
  Future<void> markAllRead() async {}

  @override
  Future<void> loadBlocked() async {}

  @override
  Future<bool> block(int userId) async => false;

  @override
  Future<bool> unblock(int userId) async => false;

  @override
  Future<void> closeDm(int userId) async {}

  @override
  Future<void> typing(String roomId, bool on) async {}

  @override
  Future<void> send(String roomId, String content, String reqId) async {}

  @override
  Future<List<ChatNote>?> notes() async => null;

  @override
  Future<ChatNote?> createNote(String title, String text) async => null;

  @override
  Future<ChatNoteSave> saveNote(ChatNote note, Duration age) async => (note: null, stale: false);

  @override
  Future<bool> deleteNote(String id) async => false;

  @override
  Future<bool> selectNote(String id) async => false;

  @override
  Future<void> reconnect() => _engine.reconnect();

  @override
  Future<void> switchAccount() => _engine.switchAccount();
}
