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

// Native chat not configured in public builds
class ChatEngine {
  ChatEngine(ChatEngineHost host);

  static const bool enabled = false;

  Stream<Map> get data => const Stream<Map>.empty();

  bool get active => false;

  static String get pageLoadJS => '';

  static String get pageResumeJS => '';

  void scene({required bool shown, required bool tabLive}) {}

  void touch() {}

  void start() {}

  Future<void> stop({bool quiet = false}) async {}

  Future<void> reconnect() async {}

  Future<void> recheck() async {}

  Future<void> switchAccount() async {}

  Future<bool> call(String method, [List<dynamic> args = const []]) async => false;
}
