import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_chat/chat_engine.dart';
import 'package:torn_pda/main.dart' as app show navigatorKey;
import 'package:torn_pda/main.dart' show flutterLocalNotificationsPlugin, selectNotificationStream;
import 'package:torn_pda/models/chat/chat_reminder.dart';
import 'package:torn_pda/providers/chat/chat_platform_host.dart';
import 'package:torn_pda/providers/pip_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/torn-pda-native/auth/native_user_provider.dart';
import 'package:torn_pda/utils/app_icon_menu.dart';
import 'package:torn_pda/utils/background_prefs.dart';
import 'package:torn_pda/utils/chat_notifications.dart';
import 'package:torn_pda/utils/notification.dart';
import 'package:torn_pda/utils/torn_web.dart';
import 'package:torn_pda/widgets/chat/chat_session.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';
import 'package:torn_pda/widgets/webviews/webview_stackview.dart';

class PdaChatPlatformHost extends ChatPlatformHost {
  const PdaChatPlatformHost();

  @override
  String get appName => 'Torn PDA';

  @override
  bool get hasBrowser => true;

  @override
  bool get hasSideMenu => true;

  @override
  bool get sharesToChat => true;

  @override
  String? get loginSettingsPath => 'Settings > Torn Authentication';

  @override
  String? get sideMenuSettingsPath => 'Settings > Drawer sections';

  @override
  String? get highlightSettingsPath => 'Settings > Browser';

  @override
  String get appIconAsset => 'images/icons/pda_icon.png';

  @override
  GlobalKey<NavigatorState> get navigatorKey => app.navigatorKey;

  @override
  bool get engineEnabled => ChatEngine.enabled;

  @override
  bool get engineActive => pdaChat().engine.active;

  @override
  void startEngine() => pdaChat().engine.start();

  @override
  Future<void> stopEngine() => pdaChat().engine.stop();

  @override
  Stream<Map<dynamic, dynamic>> get engineData => pdaChat().engine.data;

  @override
  Future<void> publishShortcuts() => Get.find<AppIconMenuController>().publish();

  @override
  Stream<String?> get notificationTaps => selectNotificationStream.stream;

  @override
  Future<void> showAlertNotification({
    required int id,
    required String message,
    required String payload,
    required String toneCode,
  }) async {
    await showNotification({'tornChat': true, 'message': message, 'nativeChatTap': payload, 'chatTone': toneCode}, id);
  }

  @override
  Future<void> setPushRules(String encodedRules) => BackgroundPrefs().setChatPushRules(encodedRules);

  @override
  Future<void> cancelAllChatNotifications() => cancelChatNotifications();

  @override
  void watchBrowserTab() => pdaChat().tornTab.watchIfReady();

  @override
  void checkBrowserTab() => pdaChat().tornTab.check();

  @override
  void syncBrowserTabFreeze() => pdaChat().tornTab.syncFreeze();

  @override
  Future<void> openUrl(String url, {bool newTab = false, bool longTap = false, bool forceApp = false}) =>
      NativeChat.openUrl(url, tap: longTap ? BrowserTapType.long : BrowserTapType.short, newTab: newTab, app: forceApp);

  @override
  Future<void> openTornHome({bool keepChat = false}) => pdaChat().tornTab.openBrowser(keepChat: keepChat);

  @override
  Future<void> openSharedLink(String url) async {
    final navigator = navigatorKey.currentState;
    if (navigator == null) return;
    await navigator.context.read<WebViewProvider>().openBrowserPreference(
      context: navigator.context,
      url: url,
      browserTapType: BrowserTapType.deeplink,
    );
  }

  @override
  void openAppSettings() => NativeChat.openSettings();

  @override
  ValueListenable<bool> get browserTabMissing => pdaChat().tornTab.missing;

  @override
  ValueListenable<bool> get browserTabExists => pdaChat().tornTab.exists;

  @override
  ChatWebViewConfig webViewConfigOf(BuildContext context) {
    final settings = context.read<SettingsProvider>();
    return (
      hardwareAcceleration: context.read<WebViewProvider>().webViewHardwareLayerActive,
      userAgent: webviewUserAgentSuffix,
      androidScale: settings.androidBrowserScale,
      iosPinch: settings.iosBrowserPinch,
      remoteDebugging: settings.browserRemoteDebugging,
      renderProcessGone: settings.browserRenderProcessGoneRemoteConfigAllowed,
    );
  }

  @override
  ValueListenable<Rect?> splitDividerOf(BuildContext context) => context.read<WebViewProvider>().splitDividerRect;

  /// Browser side with current tab, else app
  @override
  SplitSide? get focusedSplitSide {
    final context = pdaChat().windows.navigatorKey?.currentContext;
    if (context == null) return null;
    final web = context.read<WebViewProvider>();
    if (web.splitRightSlot == null) return null;
    if (web.splitBrowsersActive) return web.slotOfGroup(web.focusedGroup);
    return web.splitAppSide;
  }

  /// Split panel of a tab
  @override
  SplitSide? splitSideOfTab(String tabUid) {
    final context = pdaChat().windows.navigatorKey?.currentContext;
    if (context == null) return null;
    final web = context.read<WebViewProvider>();
    if (web.splitRightSlot == null) return null;
    if (web.splitBrowsersActive) {
      return web.slotOfGroup(web.getTabByUid(tabUid)?.group ?? SplitGroup.main);
    }
    return switch (web.splitAppSide) {
      SplitSide.left => SplitSide.right,
      SplitSide.right => SplitSide.left,
      null => null,
    };
  }

  @override
  ValueListenable<bool>? get inPip =>
      Get.isRegistered<PipController>() ? _RxListenable(Get.find<PipController>().inPip) : null;

  @override
  bool shareOnDownload(BuildContext context) => context.read<SettingsProvider>().downloadActionShare;

  WebViewProvider? get _web {
    final context = pdaChat().windows.navigatorKey?.currentContext;
    if (context == null) return null;
    try {
      return context.read<WebViewProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Listenable? get browserSettingsChanges => _web;

  @override
  List<String> get browserTabUrls => [for (final tab in _web?.tabList ?? const <TabDetails>[]) tab.currentUrl ?? ''];

  @override
  Listenable? get browserTabsChanges => _web;

  SettingsProvider? get _settings {
    final context = pdaChat().windows.navigatorKey?.currentContext;
    if (context == null) return null;
    try {
      return context.read<SettingsProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  ({bool enabled, List<String> words, int color})? get browserHighlight {
    final settings = _settings;
    if (settings == null) return null;
    return (enabled: settings.highlightChat, words: settings.highlightWordList, color: settings.highlightColor);
  }

  @override
  Listenable? get browserHighlightChanges => _settings;

  @override
  void setBrowserHighlightWords(List<String> words) => _settings?.changeHighlightWordList = words;

  @override
  bool? get webChatHidden => _web?.chatRemovalActiveGlobal;

  @override
  Future<void> setWebChatHidden(bool hidden) async => _web?.setChatHiddenEverywhere(hidden);

  @override
  Future<void> scheduleReminder(BuildContext context, ChatReminder reminder) async {
    if (Platform.isAndroid) await assessExactAlarmsPermissionsAndroid(context, context.read<SettingsProvider>());
    await scheduleChatReminder(reminder);
  }

  @override
  Future<void> cancelReminder(int id) => flutterLocalNotificationsPlugin.cancel(id: id);

  @override
  ChatAppTheme themeOf(BuildContext context, {bool listen = true}) {
    return switch (Provider.of<ThemeProvider?>(context, listen: listen)?.currentTheme) {
      AppTheme.light => ChatAppTheme.light,
      AppTheme.dark => ChatAppTheme.dark,
      AppTheme.extraDark => ChatAppTheme.extraDark,
      null => Theme.of(context).brightness == Brightness.light ? ChatAppTheme.light : ChatAppTheme.dark,
    };
  }

  @override
  ({bool tornTime, bool h12}) clockSettingOf(BuildContext context, {bool listen = true}) {
    ({bool tornTime, bool h12}) appTime(SettingsProvider? s) =>
        (tornTime: s?.currentTimeZone == TimeZoneSetting.tornTime, h12: s?.currentTimeFormat == TimeFormatSetting.h12);
    return listen
        ? context.select<SettingsProvider?, ({bool tornTime, bool h12})>(appTime)
        : appTime(context.read<SettingsProvider?>());
  }
}

/// Native login as the chat reads it
class PdaChatLogin implements ValueListenable<ChatLogin> {
  const PdaChatLogin(this._user);

  final NativeUserProvider _user;

  // By name, the enum moves between builds
  @override
  ChatLogin get value => (none: _user.playerLastLoginMethod.name == 'none', playerId: _user.playerId);

  @override
  void addListener(VoidCallback listener) => _user.loginChanges.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _user.loginChanges.removeListener(listener);
}

class _RxListenable implements ValueListenable<bool> {
  _RxListenable(this._rx);

  final RxBool _rx;
  final Map<VoidCallback, StreamSubscription<bool>> _listening = {};

  @override
  bool get value => _rx.value;

  @override
  void addListener(VoidCallback listener) => _listening[listener] = _rx.listen((_) => listener());

  @override
  void removeListener(VoidCallback listener) => _listening.remove(listener)?.cancel();
}
