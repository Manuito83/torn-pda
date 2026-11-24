import 'package:torn_chat_core/chat_models.dart';
import 'package:torn_chat_core/chat_notepad.dart';
import 'package:torn_chat_core/chat_source.dart';

import 'chat_engine.dart';
import 'src/demo_chat.dart';

class TornChatSource implements ChatSource {
  TornChatSource(this._engine) {
    _engine.data.listen((m) {
      if (m['k'] == 'up') _chat.connect(again: m['again'] == true);
      if (m['k'] == 'down') _chat.disconnect(quiet: m['quiet'] == true);
    });
  }

  final ChatEngine _engine;
  final DemoChat _chat = DemoChat();

  @override
  bool get available => _engine.active;

  @override
  Stream<ChatEvent> get events => _chat.events;

  @override
  Future<void> openRoom(String roomId) async => _chat.openRoom(roomId);

  @override
  Future<void> closeRoom() async => _chat.closeRoom();

  @override
  Future<void> loadOlder(String roomId, DateTime before) async => _chat.loadOlder(roomId);

  @override
  Future<void> pause(List<String> roomIds) async {}

  @override
  Future<void> refreshRooms() async => _chat.refreshRooms();

  @override
  Future<void> refreshUnread() async => _chat.refreshUnread();

  @override
  Future<void> refreshDms({bool force = false}) async => _chat.refreshDms();

  @override
  Future<void> loadRecentDms({int offset = 0}) async => _chat.loadRecentDms(offset);

  @override
  Future<void> peek(List<String> roomIds) async => _chat.peek(roomIds);

  @override
  Future<void> search(String name) async => _chat.search(name);

  @override
  Future<void> online(List<int> userIds) async => _chat.online(userIds);

  @override
  Future<void> touch() async {}

  @override
  Future<void> markRead(String roomId) async => _chat.markRead(roomId);

  @override
  Future<void> markAllRead() async => _chat.markAllRead();

  @override
  Future<void> loadBlocked() async => _chat.loadBlocked();

  @override
  Future<bool> block(int userId) async => _chat.setBlocked(userId, true);

  @override
  Future<bool> unblock(int userId) async => _chat.setBlocked(userId, false);

  @override
  Future<void> closeDm(int userId) async => _chat.closeDm(userId);

  @override
  Future<void> typing(String roomId, bool on) async {}

  @override
  Future<void> send(String roomId, String content, String reqId) async => _chat.send(roomId, content, reqId);

  @override
  Future<List<ChatNote>?> notes() async => _chat.notes();

  @override
  Future<ChatNote?> createNote(String title, String text) async => _chat.createNote(title, text);

  @override
  Future<ChatNoteSave> saveNote(ChatNote note, Duration age) async => (note: _chat.saveNote(note), stale: false);

  @override
  Future<bool> deleteNote(String id) async => _chat.deleteNote(id);

  @override
  Future<bool> selectNote(String id) async => _chat.selectNote(id);

  @override
  Future<void> reconnect() => _engine.reconnect();

  @override
  Future<void> switchAccount() => _engine.switchAccount();
}
