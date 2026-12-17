import 'dart:async';

import 'package:torn_chat_core/chat_models.dart';
import 'package:torn_chat_core/chat_notepad.dart';

import 'demo_chat_data.dart';

/// Offline chat with invented players
class DemoChat {
  DemoChat({DateTime Function() clock = DateTime.now, this.incomingEvery = const Duration(seconds: 30)})
    : _now = clock {
    final now = _now();
    _players = {for (final p in demoPlayers(now)) p.id: p};
    _messages = demoMessages(_players.values.toList(), now);
  }

  final DateTime Function() _now;
  final Duration incomingEvery;
  late final Map<int, ChatUser> _players;
  late final Map<String, List<ChatMessage>> _messages;
  final Map<String, int> _unread = {...demoUnread};
  final Set<int> _blocked = {};
  final Set<int> _closedDms = {};
  final List<ChatNote> _notes = [];
  final StreamController<ChatEvent> _events = StreamController<ChatEvent>.broadcast();
  bool _up = false;
  String? _openRoom;
  Timer? _incomingTimer;
  int _incomingSent = 0;
  int _nextId = 0;

  Stream<ChatEvent> get events => _events.stream;

  bool get up => _up;

  List<ChatMessage> messagesIn(String roomId) => List.unmodifiable(_messages[roomId] ?? const []);

  void connect({bool again = false}) {
    _up = true;
    _emit(ChatConnectionEvent(ChatConnection.connected, reconnected: again));
    _emit(const ChatReadyEvent(demoMyId, myName: demoMyName));
    refreshRooms();
    refreshDms();
    refreshUnread();
    _incomingTimer ??= Timer.periodic(incomingEvery, (_) => deliverNext());
  }

  void disconnect({bool quiet = false}) {
    if (!quiet) _emit(const ChatConnectionEvent(ChatConnection.disconnected));
    _up = false;
    _openRoom = null;
    _incomingTimer?.cancel();
    _incomingTimer = null;
  }

  /// Next scripted message from another player
  void deliverNext() {
    if (_incomingSent >= demoIncoming.length) {
      _incomingTimer?.cancel();
      return;
    }
    final (roomId, senderId, content) = demoIncoming[_incomingSent++];
    if (_blocked.contains(senderId)) return;
    final message = _add(roomId, _players[senderId]!, content);
    if (roomId != _openRoom) _unread[roomId] = (_unread[roomId] ?? 0) + 1;
    _emit(ChatMessageEvent(message, unread: _unread[roomId]));
    if (message.roomId.startsWith('dm:') && _closedDms.remove(senderId)) refreshDms();
  }

  void openRoom(String roomId) {
    _openRoom = roomId;
    _emit(ChatHistoryEvent(roomId, messagesIn(roomId), hasOlder: false, isOlderPage: false));
  }

  void closeRoom() => _openRoom = null;

  void loadOlder(String roomId) => _emit(ChatHistoryEvent(roomId, const [], hasOlder: false, isOlderPage: true));

  void refreshRooms() => _emit(ChatRoomsEvent([for (final id in demoRoomNames.keys) _room(id)]));

  void refreshUnread() => _emit(ChatUnreadEvent(Map.of(_unread)));

  void refreshDms() => _emit(ChatDmsEvent(_dms()));

  void loadRecentDms(int offset) =>
      _emit(ChatRecentDmsEvent(offset == 0 ? _dms() : const [], offset: offset, hasMore: false));

  void peek(List<String> roomIds) {
    for (final id in roomIds) {
      _emit(ChatPeekEvent(id, _messages[id]?.lastOrNull));
    }
  }

  void search(String name) {
    final query = name.trim().toLowerCase();
    _emit(
      ChatSearchEvent(name, [
        for (final p in _players.values)
          if (p.id != demoMyId && query.isNotEmpty && p.name.toLowerCase().contains(query)) p,
      ]),
    );
  }

  void online(List<int> userIds) => _emit(
    ChatPresenceEvent({
      for (final id in userIds)
        if (demoPresence[id] != null) id: demoPresence[id]!,
    }),
  );

  void markRead(String roomId) {
    _unread.remove(roomId);
    _emit(ChatReadEvent(roomId, 0));
  }

  void markAllRead() {
    _unread.clear();
    _emit(const ChatReadEvent(null, null));
  }

  void loadBlocked() => _emit(ChatBlockedEvent([for (final id in _blocked) _player(id)]));

  bool setBlocked(int userId, bool blocked) {
    if (userId == demoMyId) return false;
    blocked ? _blocked.add(userId) : _blocked.remove(userId);
    loadBlocked();
    _emit(ChatBlockersEvent(ChatRoom.dmId(userId), blocked ? const [ChatRoom.blockedByMe] : const []));
    return true;
  }

  void closeDm(int userId) {
    _closedDms.add(userId);
    refreshDms();
  }

  void send(String roomId, String content, String reqId) {
    if (!_up) return;
    final peerId = ChatRoom.peerIdOf(roomId);
    if (peerId != null && _blocked.contains(peerId)) {
      _emit(ChatSendResultEvent(roomId, reqId, ok: false));
      return;
    }
    final message = _add(roomId, _player(demoMyId), content, reqId: reqId);
    _emit(ChatMessageEvent(message));
    _emit(ChatSendResultEvent(roomId, reqId, ok: true));
    if (peerId != null) {
      _closedDms.remove(peerId);
      refreshDms();
    }
  }

  List<ChatNote> notes() => List.of(_notes);

  ChatNote createNote(String title, String text) {
    final note = ChatNote(id: 'demo-note-${_nextId++}', title: title, text: text, updatedAt: _now());
    _notes.insert(0, note);
    return note;
  }

  ChatNote? saveNote(ChatNote note) {
    final at = _notes.indexWhere((n) => n.id == note.id);
    if (at < 0) return null;
    return _notes[at] = note.copyWith(updatedAt: _now());
  }

  bool deleteNote(String id) {
    final before = _notes.length;
    _notes.removeWhere((n) => n.id == id);
    return _notes.length < before;
  }

  bool selectNote(String id) {
    if (!_notes.any((n) => n.id == id)) return false;
    for (var i = 0; i < _notes.length; i++) {
      _notes[i] = _notes[i].copyWith(selected: _notes[i].id == id);
    }
    return true;
  }

  ChatMessage _add(String roomId, ChatUser sender, String content, {String? reqId}) {
    final message = ChatMessage(
      id: 'demo-${_nextId++}',
      reqId: reqId,
      roomId: roomId,
      sender: sender,
      content: content,
      createdAt: _now(),
    );
    (_messages[roomId] ??= []).add(message);
    return message;
  }

  ChatUser _player(int id) => _players[id] ?? ChatUser(id: id, name: 'Player $id');

  ChatRoom _room(String id) {
    final last = _messages[id]?.lastOrNull;
    final peerId = ChatRoom.peerIdOf(id);
    if (peerId == null) {
      return ChatRoom(id: id, name: demoRoomNames[id] ?? id, lastMessage: last, reportTyping: id == 'faction');
    }
    final peer = _player(peerId);
    return ChatRoom(
      id: id,
      name: peer.name,
      type: ChatRoomType.dm,
      peer: peer,
      lastMessage: last,
      blockers: [if (_blocked.contains(peerId)) ChatRoom.blockedByMe],
    );
  }

  // Newest first, like Torn's panel
  List<ChatRoom> _dms() {
    final ids = _messages.keys.where((id) {
      final peerId = ChatRoom.peerIdOf(id);
      return peerId != null && !_closedDms.contains(peerId);
    });
    return [for (final id in ids) _room(id)]
      ..sort((a, b) => b.lastMessage!.createdAt.compareTo(a.lastMessage!.createdAt));
  }

  void _emit(ChatEvent event) {
    if (_up) _events.add(event);
  }
}
