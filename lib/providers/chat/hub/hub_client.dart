import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:torn_chat_core/chat_models.dart';

typedef HubRequest = Future<Map<String, dynamic>> Function(String path, Map<String, dynamic>? body);

bool isHubRoom(String id) => id.startsWith('hub:');

bool validHubHost(String host) =>
    host == 'hub.tri.ovh' || RegExp(r'^[a-z0-9][a-z0-9-]{0,61}[a-z0-9]\.tornhub\.app$').hasMatch(host);

class HubSession {
  HubSession(this.player, this.faction, this.request, {String? tenant, this.watch, this.host}) : _tenant = tenant;
  final String? host;
  final int player;
  final int faction;
  final HubRequest request;
  final Stream<void> Function()? watch;
  String? _tenant;
  String get tenant => _tenant!;

  /// Use the selected workspace's WebView sign-in. No Torn cookie, key, refresh
  /// token or persisted copy of the Hub session is needed.
  factory HubSession.web(String host, int player, int faction, bool Function() current, {String? tenant}) {
    if (!validHubHost(host) || player <= 0 || faction <= 0) throw const FormatException('Invalid workspace');
    final origin = 'https://$host';
    final http = Dio(
      BaseOptions(
        baseUrl: origin,
        followRedirects: false,
        maxRedirects: 0,
        connectTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 8),
        sendTimeout: const Duration(seconds: 6),
      ),
    );
    late final HubSession session;
    Future<String> credential() async {
      final cookie = await CookieManager.instance().getCookie(url: WebUri('$origin/'), name: 'tm_session');
      final token = cookie?.value;
      if (!current() || token is! String || token.isEmpty) {
        throw StateError('Sign in to TornHub in PDA');
      }
      return token;
    }

    session = HubSession(
      player,
      faction,
      (path, body) async {
        if (!path.startsWith('$root/')) throw ArgumentError('Invalid Hub route');
        final token = await credential();
        final response = await http.request<Map<String, dynamic>>(
          path,
          data: body,
          options: Options(
            method: body == null ? 'GET' : 'POST',
            headers: {
              'Authorization': 'Bearer $token',
              'X-Player-Id': '$player',
              if (body != null) 'X-Hub-Tenant': session.tenant,
              if (body != null) 'X-Hub-Faction': '$faction',
            },
          ),
        );
        if (!current()) throw StateError('Account changed');
        return response.data!;
      },
      host: host,
      tenant: tenant,
      watch: () => _watch(host, player, credential),
    );
    return session;
  }

  static const root = '/api/chat/integration/v1';

  Future<HubSnapshot> sync([int? active]) async {
    final data = await request('$root/sync${active == null ? '' : '?channel=$active'}', null);
    final workspace = data['tenant'] as String;
    if (data['version'] != 1 ||
        data['player'] != player ||
        data['faction'] != faction ||
        data['active'] != active ||
        (_tenant != null && workspace != _tenant) ||
        !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(workspace)) {
      throw const FormatException('Workspace or player mismatch');
    }
    _tenant = workspace;
    final rooms = <String, HubChannel>{};
    for (final c in data['channels'] as List) {
      final channel = c['id'] as int;
      final id = 'hub:$workspace:$player:$channel';
      final writable = c['writable'] == true;
      rooms[id] = HubChannel(
        channel,
        c['unread'] as int,
        ChatRoom(
          id: id,
          name: "TornHub · ${c['name'] as String}${writable ? '' : ' (read only)'}",
          type: ChatRoomType.custom,
          reportTyping: false,
          blockers: writable ? const [] : const ['read_only'],
        ),
        lastUnreadId: c['last_unread_id'] as int?,
        host: host,
      );
    }
    final room = active == null ? null : rooms.values.firstWhere((r) => r.channel == active);
    return HubSnapshot(rooms, room, [
      if (room != null)
        for (final m in data['messages'] as List) room.message(m),
    ]);
  }

  Future<ChatMessage> send(HubChannel room, String content, String reqId) async {
    final data = await request('$root/channels/${room.channel}/messages', {'content': content});
    return room.message(data, reqId: reqId);
  }

  Future<void> read(HubChannel room, int messageId) async {
    await request('$root/read', {'channel_id': room.channel, 'message_id': messageId});
  }
}

class HubSnapshot {
  const HubSnapshot(this.rooms, this.active, this.messages);
  final Map<String, HubChannel> rooms;
  final HubChannel? active;
  final List<ChatMessage> messages;
}

class HubChannel {
  const HubChannel(this.channel, this.unread, this.room, {this.lastUnreadId, this.host});
  final int? lastUnreadId;
  final String? host;
  final int channel;
  final int unread;
  final ChatRoom room;

  HubChannel cleared() => HubChannel(channel, 0, room, host: host);

  static final _photo = RegExp(r'^\[Photo [a-f0-9]{32}\](?:\n|$)');

  String _content(Map data) {
    var text = data['content'] as String;
    if (_photo.hasMatch(text)) {
      final caption = text.replaceFirst(_photo, '');
      final workspace = host;
      final link = workspace != null && validHubHost(workspace)
          ? '[View photo](https://$workspace/chat?channel=$channel&message=${data['id'] as int})'
          : 'Photo';
      text = caption.isEmpty ? link : '$link\n$caption';
    }
    if (!data.containsKey('quote')) return text;
    final quote = data['quote'];
    if (quote == null) return '↪ Original message unavailable\n$text';
    var preview = quote['content'] as String;
    if (_photo.hasMatch(preview)) {
      final caption = preview.replaceFirst(_photo, '');
      preview = caption.isEmpty ? 'Photo' : 'Photo · $caption';
    }
    return "↪ ${quote['player_name']}: ${preview.replaceAll(RegExp(r'\s+'), ' ')}\n$text";
  }

  ChatMessage message(Map data, {String? reqId}) => ChatMessage(
    id: '${room.id}:${data['id'] as int}',
    reqId: reqId,
    roomId: room.id,
    sender: ChatUser(id: data['player_id'] as int, name: data['player_name'] as String),
    content: _content(data),
    createdAt: DateTime.fromMillisecondsSinceEpoch((data['created_at'] as int) * 1000),
  );
}

bool hubChatChanged(Object? event) =>
    event is Map && const {'message', 'edit', 'delete', 'read_cursor'}.contains(event['type']);

/// The socket is only an invalidation signal. REST remains authoritative for
/// membership, visible rooms, deletions and read cursors.
Stream<void> _watch(String host, int player, Future<String> Function() credential) {
  WebSocket? socket;
  late final StreamController<void> changes;
  Future<void> start() async {
    try {
      final token = await credential();
      if (!changes.hasListener) return;
      final ws = await WebSocket.connect(
        'wss://$host/api/chat/ws?watch=1',
        headers: {'Authorization': 'Bearer $token', 'X-Player-Id': '$player'},
      );
      if (!changes.hasListener) {
        await ws.close();
        return;
      }
      socket = ws;
      ws.pingInterval = const Duration(seconds: 25);
      await for (final frame in ws) {
        if (!changes.hasListener) break;
        if (frame is! String) continue;
        final event = jsonDecode(frame);
        if (hubChatChanged(event)) changes.add(null);
      }
    } catch (_) {
      // The next successful snapshot can reconnect. Do not log request headers.
    } finally {
      await socket?.close();
      await changes.close();
    }
  }

  changes = StreamController<void>(
    onListen: start,
    onCancel: () async {
      await socket?.close();
    },
  );
  return changes.stream;
}
