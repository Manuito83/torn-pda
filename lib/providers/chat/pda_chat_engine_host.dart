import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:torn_chat/chat_engine.dart';
import 'package:torn_pda/config/webview_config.dart';
import 'package:torn_pda/main.dart' show navigatorKey;
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/torn-pda-native/auth/native_auth_models.dart';
import 'package:torn_pda/torn-pda-native/auth/native_auth_provider.dart';
import 'package:torn_pda/torn-pda-native/auth/native_user_provider.dart';
import 'package:torn_pda/utils/connectivity/connectivity_handler.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/torn_web.dart';
import 'package:torn_pda/utils/user_helper.dart';
import 'package:torn_pda/widgets/webviews/browser_engine_prewarm.dart';

class PdaChatEngineHost implements ChatEngineHost {
  const PdaChatEngineHost();

  @override
  ({bool nativeLogin, bool refreshToken, bool autoLogin})? get login {
    final context = navigatorKey.currentContext;
    if (context == null) return null;
    final user = context.read<NativeUserProvider>();
    return (
      nativeLogin: user.playerLastLoginMethod != NativeLoginType.none,
      refreshToken: user.playerRefreshToken != null,
      autoLogin: context.read<NativeAuthProvider>().tryAutomaticLogins,
    );
  }

  @override
  Future<bool> hadLogin() async {
    final method = await Prefs().getPlayerLastLoginMethod();
    return method != 'none' && method.isNotEmpty;
  }

  @override
  Future<({String url, String? message})> jwtLoginUrl() async {
    final context = navigatorKey.currentContext;
    if (context == null) return (url: '', message: 'no context');
    final user = context.read<NativeUserProvider>();
    final response = await context.read<NativeAuthProvider>().requestTornRecurrentInitData(
      userProvider: user,
      loginData: GetInitDataModel(playerId: UserHelper.playerId, sToken: user.playerSToken),
      jwtOnly: true,
    );
    return (url: response.success ? response.authUrl : '', message: response.message);
  }

  @override
  ValueListenable<bool> get connection => ConnectivityHandler.instance.hasConnection;

  @override
  Future<bool> offline() async {
    final network = ConnectivityHandler.instance;
    // Never initialized while the check is off
    if (!network.connectivityCheckEnabled) return false;
    await network.initializationFuture.timeout(const Duration(seconds: 2), onTimeout: () {});
    return !network.hasConnection.value;
  }

  @override
  String get userAgent => webviewUserAgentSuffix;

  @override
  Future<void> warmUp() async {
    final settings = navigatorKey.currentContext?.read<SettingsProvider>();
    if (WebviewConfig.userAgentForUser.isEmpty) await WebviewConfig().generateUserAgentForUser();
    // Only Android mounts the prewarm
    if (Platform.isAndroid && (settings?.browserEnginePrewarmRemoteConfigAllowed ?? true)) {
      await BrowserEnginePrewarmController.instance.ensureWarm();
    }
  }
}
