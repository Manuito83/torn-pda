import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

abstract class ChatEngineHost {
  ({bool nativeLogin, bool refreshToken, bool autoLogin})? get login;

  Future<bool> hadLogin();

  Future<({String url, String? message})> jwtLoginUrl();

  ValueListenable<bool> get connection;

  Future<bool> offline();

  String get userAgent;

  Future<void> warmUp();
}

// Disabled bundle blocker, matches nothing
final ContentBlocker tchatBundleBlocker = ContentBlocker(
  trigger: ContentBlockerTrigger(urlFilter: "^pda-chat-disabled\$"),
  action: ContentBlockerAction(type: ContentBlockerActionType.BLOCK),
);

// No-op guard script
final UserScript tchatGuardScript = UserScript(
  groupName: 'pda_tchatGuard',
  injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
  source: "",
);

// Public builds run an offline demo chat
class ChatEngine {
  ChatEngine(ChatEngineHost host);

  static const bool enabled = true;

  final StreamController<Map> _data = StreamController<Map>.broadcast();
  bool _started = false;

  Stream<Map> get data => _data.stream;

  bool get active => _started;

  static String get pageLoadJS => '';

  static String get pageResumeJS => '';

  void scene({required bool shown, required bool tabLive}) {}

  void touch() {}

  void start() {
    if (_started) return;
    _started = true;
    _data.add(const {'k': 'up'});
  }

  Future<void> stop({bool quiet = false}) async {
    if (!_started) return;
    _started = false;
    _data.add({'k': 'down', 'quiet': quiet});
  }

  Future<void> reconnect() async {
    if (_started) _data.add(const {'k': 'up', 'again': true});
  }

  Future<void> recheck() async {}

  Future<void> switchAccount() => reconnect();

  Future<bool> call(String method, [List<dynamic> args = const []]) async => false;

  Future<dynamic> value(String method, [List<dynamic> args = const []]) async => null;
}
