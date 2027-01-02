import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:torn_chat/torn_chat_source.dart';
import 'package:torn_chat_core/chat_models.dart';
import 'package:torn_chat_core/chat_room_calls.dart';

import 'hub_client.dart';

/// The native engine remains the sole owner of Torn rooms, DMs and presence.
/// Hub traffic is only possible after a matching ChatReadyEvent and opt-in.
class HubChatSource extends TornChatSource with WidgetsBindingObserver {
  HubChatSource(super.engine, this.restore, {this.clearDraft}) {
    _events = StreamController<ChatEvent>.broadcast(
      onListen: () {
        WidgetsBinding.instance.addObserver(this);
        _subscription = super.events.listen(_onEvent, onError: _events.addError);
      },
      onCancel: () {
        WidgetsBinding.instance.removeObserver(this);
        _subscription?.cancel();
        stopHub();
      },
    );
  }

  final Future<HubSession?> Function(int player) restore;
  final void Function(String roomId)? clearDraft;
  late final StreamController<ChatEvent> _events;
  StreamSubscription<ChatEvent>? _subscription;
  ChatRoomsEvent? _rooms;
  @override
  late final ChatRoomCalls roomCalls = _RoomCalls(super.roomCalls);
  HubSession? _session;
  HubSnapshot? _snapshot;
  Timer? _timer;
  Timer? _coalesce;
  StreamSubscription<void>? _live;
  bool _dirty = false;
  bool _loading = false;
  bool _foreground = true;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      _stopLive();
      _request++;
      _loading = false;
      _timer?.cancel();
    } else {
      unawaited(refreshHub());
    }
  }

  void _stopLive() {
    _coalesce?.cancel();
    _coalesce = null;
    _dirty = false;
    _live?.cancel();
    _live = null;
  }

  void _changed() {
    if (_loading) {
      _dirty = true;
      return;
    }
    _coalesce ??= Timer(const Duration(milliseconds: 350), () {
      _coalesce = null;
      unawaited(refreshHub());
    });
  }

  void _watch(HubSession session) {
    if (_live != null || session.watch == null || !_foreground) return;
    _live = session.watch!().listen(
      (_) => _changed(),
      onDone: () {
        if (session != _session) return;
        _live = null;
        _schedule();
      },
    );
  }

  int _epoch = 0;
  int _request = 0;
  int? _player;
  String? _open;
  String? _reading;
  String? _read;
  final _loaded = <String, Set<String>>{};
  final _pending = <String, Set<String>>{};
  final status = ValueNotifier<String>('');

  @override
  Stream<ChatEvent> get events => _events.stream;

  void _purge(String id) {
    _events.add(ChatHistoryEvent(id, const [], hasOlder: false, isOlderPage: false));
    for (final req in _pending.remove(id) ?? <String>{}) {
      _events.add(ChatMessageDeletedEvent(id, req));
    }
    // Empty history alone leaves the controller's last-message preview intact.
    for (final message in _loaded.remove(id) ?? <String>{}) {
      _events.add(ChatMessageDeletedEvent(id, message));
    }
    clearDraft?.call(id);
  }

  void _clear() {
    _stopLive();
    _loading = false;
    _request++;
    _timer?.cancel();
    for (final id in _loaded.keys.toList()) {
      _purge(id);
    }
    for (final id in _snapshot?.rooms.keys ?? <String>[]) {
      _events.add(ChatReadEvent(id, 0));
    }
    _snapshot = null;
    _open = _reading = _read = null;
    _emitRooms();
  }

  void stopHub() {
    _epoch++;
    _session = null;
    _clear();
    _player = null;
    _rooms = null;
    status.value = '';
  }

  Future<void> reload() async {
    final epoch = ++_epoch;
    _session = null;
    _clear();
    status.value = '';
    final player = _player;
    if (player == null) return;
    try {
      final session = await restore(player);
      if (epoch != _epoch || session == null || session.player != player) return;
      _session = session;
      await refreshHub();
    } catch (_) {
      if (epoch == _epoch) status.value = 'Could not load TornHub settings';
    }
  }

  void _onEvent(ChatEvent event) {
    if (event is ChatReadyEvent) {
      stopHub();
      _player = event.myUserId;
      unawaited(reload());
    } else if (event is ChatConnectionEvent && event.state == ChatConnection.disconnected) {
      stopHub();
    } else if (event is ChatRoomsEvent) {
      _rooms = event;
      _emitRooms();
      return;
    } else if (event is ChatUnreadEvent) {
      _events.add(
        ChatUnreadEvent({
          ...event.counts,
          for (final c in _snapshot?.rooms.values ?? <HubChannel>[]) c.room.id: c.unread,
        }),
      );
      return;
    }
    _events.add(event);
  }

  void _emitRooms() {
    final rooms = _rooms;
    if (rooms == null) return;
    _events.add(
      ChatRoomsEvent([...rooms.rooms, ...?_snapshot?.rooms.values.map((c) => c.room)], pending: rooms.pending),
    );
  }

  void _schedule() {
    _timer?.cancel();
    if (_session == null || !_foreground) return;
    _timer = Timer(Duration(seconds: _open == null ? 25 : (_live == null ? 4 : 15)), () {
      final state = WidgetsBinding.instance.lifecycleState;
      if (state != null && state != AppLifecycleState.resumed) {
        _schedule();
      } else {
        unawaited(refreshHub());
      }
    });
  }

  Future<void> refreshHub() async {
    final session = _session;
    if (session == null || !_foreground) return;
    _loading = true;
    _timer?.cancel();
    final request = ++_request;
    final active = _snapshot?.rooms[_open];
    try {
      final next = await session.sync(active?.channel);
      if (request != _request) return;
      for (final id in _loaded.keys.toList()) {
        if (!next.rooms.containsKey(id)) _purge(id);
      }
      // Never replay an old Torn count map over a newer native read event.
      for (final id in _snapshot?.rooms.keys ?? <String>[]) {
        if (!next.rooms.containsKey(id)) _events.add(ChatReadEvent(id, 0));
      }
      for (final channel in next.rooms.values) {
        if (_snapshot?.rooms[channel.room.id]?.unread != channel.unread) {
          _events.add(ChatReadEvent(channel.room.id, channel.unread));
        }
      }
      _snapshot = next;
      _watch(session);
      status.value = '${next.rooms.length} text channels connected';
      _emitRooms();

      if (active != null) {
        final id = active.room.id;
        final ids = next.messages.map((m) => m.id).toSet();
        for (final old in _loaded[id]?.difference(ids) ?? <String>{}) {
          _events.add(ChatMessageDeletedEvent(id, old));
        }
        _loaded[id] = ids;
        _events.add(ChatHistoryEvent(id, next.messages, hasOlder: false, isOlderPage: false));
        if (_reading == id && next.active!.unread > 0) unawaited(markRead(id));
      }
    } catch (_) {
      if (request != _request) return;
      _clear();
      status.value = 'Unavailable. Check your Hub sign-in and faction access.';
    } finally {
      if (request == _request) {
        _loading = false;
        if (_dirty) {
          _dirty = false;
          _changed();
        }
      }
      if (session == _session && (request == _request || _snapshot == null)) _schedule();
    }
  }

  @override
  Future<void> refreshRooms() async {
    await Future.wait([super.refreshRooms(), refreshHub()]);
  }

  @override
  Future<void> switchAccount() {
    stopHub();
    return super.switchAccount();
  }

  @override
  Future<void> openRoom(String roomId) async {
    _reading = _read = null;
    if (_open == null && !isHubRoom(roomId)) return super.openRoom(roomId);
    _open = null;
    _request++;
    _loading = false;
    _schedule();
    if (!isHubRoom(roomId)) return super.openRoom(roomId);
    if (_snapshot?.rooms.containsKey(roomId) != true) return;
    _open = _reading = roomId;
    await super.closeRoom();
    if (_open == roomId) await refreshHub();
  }

  @override
  Future<void> closeRoom() async {
    if (_open == null) return super.closeRoom();
    _open = _reading = _read = null;
    _request++;
    _loading = false;
    _schedule();
  }

  @override
  Future<void> send(String roomId, String content, String reqId) async {
    if (!isHubRoom(roomId)) return super.send(roomId, content, reqId);
    _loaded.putIfAbsent(roomId, () => {});
    (_pending[roomId] ??= {}).add(reqId);
    final session = _session;
    final channel = _snapshot?.rooms[roomId];
    final epoch = _epoch;
    if (session != null && channel != null && channel.room.canWrite && !content.trimLeft().startsWith('/')) {
      try {
        final message = await session.send(channel, content, reqId);
        if (epoch != _epoch || _pending[roomId]?.remove(reqId) != true) return;
        _loaded[roomId]!.add(message.id);
        // A poll may have delivered the server copy before this acknowledgement.
        _events.add(ChatMessageDeletedEvent(roomId, reqId));
        _events.add(ChatMessageEvent(message, unread: 0));
        _events.add(ChatSendResultEvent(roomId, reqId, ok: true));
        unawaited(refreshHub());
        return;
      } catch (_) {
        if (epoch != _epoch) return;
        // Do not automatically retry a POST with an unknown outcome.
      }
    }
    _events.add(ChatSendResultEvent(roomId, reqId, ok: false));
  }

  @override
  Future<void> peek(List<String> roomIds) async {
    final native = roomIds.where((id) => !isHubRoom(id)).toList();
    if (native.isNotEmpty) await super.peek(native);
  }

  @override
  Future<void> pause(List<String> roomIds) => super.pause(roomIds.where((id) => !isHubRoom(id)).toList());

  @override
  Future<void> typing(String roomId, bool on) async {
    if (!isHubRoom(roomId)) await super.typing(roomId, on);
  }

  @override
  Future<void> loadOlder(String roomId, DateTime before) async {
    if (!isHubRoom(roomId)) await super.loadOlder(roomId, before);
  }

  @override
  Future<void> markAllRead() async {
    await Future.wait([super.markAllRead(), _readInbox()]);
  }

  // Capture the displayed cursors before awaiting anything. Never open rooms
  // or put their histories into the controller just to clear an inbox badge.
  Future<void> _readInbox([String? roomId]) async {
    final session = _session;
    final snapshot = _snapshot;
    if (session == null || snapshot == null || !_foreground) return;
    final targets = snapshot.rooms.values
        .where((c) => c.unread > 0 && (roomId == null || c.room.id == roomId))
        .toList();
    if (targets.isEmpty) return;
    final epoch = _epoch;
    bool current() => epoch == _epoch && session == _session && _foreground && _snapshot != null;
    for (final channel in targets) {
      if (!current()) return;
      final id = channel.room.id;
      if (_snapshot?.rooms.containsKey(id) != true) continue;
      try {
        var through = channel.lastUnreadId;
        if (through == null) {
          // Original v1 servers only expose message IDs in the room snapshot.
          final page = await session.sync(channel.channel);
          if (!current()) return;
          if (page.active?.unread != channel.unread ||
              page.messages.isEmpty ||
              _snapshot?.rooms.containsKey(id) != true) {
            continue;
          }
          through = int.parse(page.messages.last.id.split(':').last);
        }
        if (through > 0) await session.read(channel, through);
      } catch (_) {
        // Reconcile below, including partial failures. Never retry a POST.
      }
    }
    if (!current()) return;
    await refreshHub();
    if (!current()) return;
    // The controller optimistically cleared the counts. Even an unchanged
    // server count must be replayed after a failed write or a newer arrival.
    for (final target in targets) {
      final room = _snapshot?.rooms[target.room.id];
      if (room != null) _events.add(ChatReadEvent(room.room.id, room.unread));
    }
  }

  @override
  Future<void> markRead(String roomId) async {
    if (!isHubRoom(roomId)) return super.markRead(roomId);
    if (!_foreground) return;
    if (_open != roomId) return _readInbox(roomId);
    _reading = roomId;
    final current = _snapshot;
    final channel = current?.active;
    final last = current?.messages.lastOrNull;
    if (channel == null || channel.room.id != roomId || last == null || last.id == _read) return;
    _read = last.id;
    final epoch = _epoch;
    try {
      await _session!.read(channel, int.parse(last.id.split(':').last));
      if (epoch == _epoch && _read == last.id) {
        _events.add(ChatReadEvent(roomId, 0));
        if (_snapshot?.messages.lastOrNull?.id == last.id) {
          _snapshot?.rooms[roomId] = channel.cleared();
        }
      }
    } catch (_) {
      if (epoch == _epoch && _read == last.id) _read = null;
    }
  }
}

/// Management actions in the shared room UI belong exclusively to Torn.
class _RoomCalls extends ChatRoomCalls {
  const _RoomCalls(this.torn);
  final ChatRoomCalls torn;
  ChatRoomCalls _for(String id) => isHubRoom(id) ? const ChatRoomCalls() : torn;

  @override
  bool get available => torn.available;
  @override
  Future<ChatRoomResult<ChatRoomPage<ChatRoom>>> browse({String search = '', int offset = 0}) =>
      torn.browse(search: search, offset: offset);
  @override
  Future<ChatRoomResult<ChatRoomLimits>> limits() => torn.limits();
  @override
  Future<ChatRoomResult<List<List<String>>>> colors() => torn.colors();
  @override
  Future<ChatRoomResult<ChatRoom>> create(ChatRoomDraft draft) => torn.create(draft);
  @override
  Future<ChatRoomResult<ChatRoom>> join(String roomId) => _for(roomId).join(roomId);
  @override
  Future<ChatRoomResult<void>> decline(String roomId) => _for(roomId).decline(roomId);
  @override
  Future<ChatRoomResult<void>> dismiss(String roomId) => _for(roomId).dismiss(roomId);
  @override
  Future<ChatRoomResult<void>> leave(String roomId, {String? confirm}) => _for(roomId).leave(roomId, confirm: confirm);
  @override
  Future<ChatRoomResult<ChatRoom>> update(String roomId, ChatRoomDraft draft) => _for(roomId).update(roomId, draft);
  @override
  Future<ChatRoomResult<void>> delete(String roomId) => _for(roomId).delete(roomId);
  @override
  Future<ChatRoomResult<void>> invite(String roomId, int userId) => _for(roomId).invite(roomId, userId);
  @override
  Future<ChatRoomResult<ChatRoomPage<ChatRoomMember>>> members(String roomId, {int offset = 0}) =>
      _for(roomId).members(roomId, offset: offset);
  @override
  Future<ChatRoomResult<void>> kick(String roomId, int userId) => _for(roomId).kick(roomId, userId);
  @override
  Future<ChatRoomResult<void>> promote(String roomId, int userId) => _for(roomId).promote(roomId, userId);
  @override
  Future<ChatRoomResult<void>> demote(String roomId, int userId, {String? confirm}) =>
      _for(roomId).demote(roomId, userId, confirm: confirm);
}
