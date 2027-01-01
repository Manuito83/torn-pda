import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:torn_chat/chat_engine.dart';
import 'package:torn_pda/main.dart' show selectNotificationStream;
import 'package:torn_pda/models/chat/chat_models.dart';
import 'package:torn_pda/models/chat/chat_share.dart';
import 'package:torn_pda/models/chat/chat_source.dart';
import 'package:torn_pda/models/chat/chat_tap_payload.dart';
import 'package:torn_pda/models/chat/chat_faction_ops.dart';
import 'package:torn_pda/providers/chat/chat_faction_ops.dart';
import 'package:torn_pda/providers/chat/chat_past_chains.dart';
import 'package:torn_pda/providers/chat/chat_prefs_store.dart';
import 'package:torn_pda/providers/chat/hub/hub_link.dart';
import 'package:torn_pda/providers/chat/hub/hub_source.dart';
import 'package:torn_pda/providers/chat/pda_chat_engine_host.dart';
import 'package:torn_pda/providers/chat/pda_chat_hosts.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/utils/background_prefs.dart';
import 'package:torn_pda/utils/chat_notifications.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/torn_web.dart';
import 'package:torn_pda/utils/user_helper.dart';
import 'package:torn_pda/widgets/chat/chat_clock.dart';
import 'package:torn_pda/widgets/chat/chat_feature_slots.dart';
import 'package:torn_pda/widgets/chat/chat_hit_targets.dart';
import 'package:torn_pda/widgets/chat/chat_scope.dart';
import 'package:torn_pda/widgets/chat/chat_session.dart';
import 'package:torn_pda/widgets/chat/chat_share_widgets.dart';
import 'package:torn_pda/widgets/chat/chat_toast.dart';
import 'package:torn_pda/widgets/chat/chat_torn_tab.dart';
import 'package:torn_pda/widgets/chat/pda_chat_feature_slots.dart';
import 'package:torn_pda/widgets/webviews/webview_stackview.dart';

export 'package:torn_pda/widgets/chat/chat_scope.dart';
export 'package:torn_pda/widgets/chat/chat_windows.dart' show ChatBigWindow, ChatMinimized, ChatOnScreen;

NativeChat pdaChat() => Get.isRegistered<ChatRuntime>()
    ? Get.find<ChatRuntime>() as NativeChat
    : registerChatRuntime(NativeChat()) as NativeChat;

class NativeChat extends ChatRuntime {
  NativeChat({
    ChatPrefsStore prefsStore = const PdaChatPrefsStore(),
    super.apiHost = const PdaChatApiHost(),
    super.statsHost = const PdaChatStatsHost(),
    super.platformHost = const PdaChatPlatformHost(),
    super.slots,
  }) : super(prefsStore: prefsStore);

  static NativeChat of(BuildContext context) => ChatScope.of(context) as NativeChat;

  @override
  ChatFeatureSlots createSlots() => buildPdaChatFeatureSlots(this);

  late final hubSource = HubChatSource(
    engine,
    HubLink.restore,
    clearDraft: (id) => prefs.setDraft(id, ''),
  );

  @override
  ChatSource createSource() => hubSource;

  @override
  ChatSession createSession() => ChatSession(
    onStartShareIn: ChatShareIn.start,
    onStarted: () => factionOps.start(),
    onStopped: () {
      hubSource.stopHub();
      factionOps.stop();
    },
    onAccountChanged: () {
      hubSource.stopHub();
      factionOps.dropJoin();
    },
    onAccountWiped: () {
      hubSource.stopHub();
      factionOps.forget();
      pastChains.forget();
    },
  );

  late final ChatEngine engine = ChatEngine(const PdaChatEngineHost());
  late final ChatFactionOps factionOps = ChatFactionOps(
    controller,
    prefs,
    launch: attackCalledTarget,
    offer: _offerAttack,
    known: knownHitTargets,
    clock: (at) => chatAppClock().clock(at),
    previews: previews,
  );

  void _offerAttack(ChatHitJoin join) =>
      chatToast('Attack ${join.name} now', seconds: 10, action: 'Attack', onAction: factionOps.takeOffer);
  late final ChatPastChains pastChains = ChatPastChains(
    fetchList: previews.pastChains,
    fetchReport: previews.pastChainReport,
  );
  late final ChatTornTab tornTab = ChatTornTab(
    shown: windows.shown,
    running: () => session.shouldRun,
    onScreen: () => windows.onScreen,
    live: (tab) => isLive(tab),
    sessionOk: () => sessionOk(),
  );

  @visibleForTesting
  bool Function(TabDetails) isLive = tabAlive;
  @visibleForTesting
  bool Function(TabDetails) isLoading = tabLoading;
  @visibleForTesting
  bool? debugCanShareToFaction;

  /// The open app alerts DMs itself
  static bool get coversDmPush {
    final chat = pdaChat();
    return chat.session.compiled &&
        !chat.tornTab.missing.value &&
        (chat.prefs.inAppEnabled ? chat.prefs.alertNotify : chat.prefs.dmPush) &&
        chat.controller.connection == ChatConnection.connected &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  }

  /// The browser wiped Torn cookies
  static void recheckSession() => Timer(const Duration(seconds: 8), pdaChat().engine.recheck);

  static String pauseKind(WebViewProvider web) {
    final shown = _shownTornTabs(web);
    if (shown.isEmpty) return 'no_tab';
    final tab = shown.first;
    final page = tab.webViewKey?.currentState;
    if (tab.sleepTab) return 'asleep';
    if (tab.needsReloadAfterRendererGone) return 'renderer_gone';
    if (page == null) return 'not_mounted';
    if (page.isParked) return 'parked';
    if (page.initialLoadPending) return 'not_loaded';
    return 'other';
  }

  /// Awake, loaded and not parked
  static bool tabAlive(TabDetails tab) {
    final page = tab.webViewKey?.currentState;
    return !tab.sleepTab &&
        !tab.needsReloadAfterRendererGone &&
        page != null &&
        !page.isParked &&
        !page.initialLoadPending;
  }

  /// Awake and mounted, maybe still loading
  static bool tabLoading(TabDetails tab) {
    final page = tab.webViewKey?.currentState;
    return !tab.sleepTab && !tab.needsReloadAfterRendererGone && page != null && !page.isParked;
  }

  /// Shown tabs only, both split sides
  static List<TabDetails> _shownTornTabs(WebViewProvider web) => [
    for (final i in [
      web.visibleTabIndexForGroup(SplitGroup.main),
      if (web.splitBrowsersActive) web.visibleTabIndexForGroup(SplitGroup.apart),
    ])
      if (i != null && i < web.tabList.length && isTornUrl(web.tabList[i].currentUrl)) web.tabList[i],
  ];

  static bool tornTabOpen(WebViewProvider web, {bool loaded = false}) {
    final chat = pdaChat();
    return _shownTornTabs(
      web,
    ).any((t) => chat.isLive(t) || (!loaded && web.isTabUidOnScreen(t.id) && chat.isLoading(t)));
  }

  static bool get canShareToFaction {
    final chat = pdaChat();
    return chat.debugCanShareToFaction ??
        (chat.session.compiled &&
            chat.controller.connection == ChatConnection.connected &&
            UserHelper.factionId != 0);
  }

  static bool get canShare =>
      pdaChat().session.compiled && pdaChat().controller.connection == ChatConnection.connected;

  /// Leaves [text] in faction composer
  static void shareToFaction(String text) {
    ChatShareIn.offer(ChatFactionOps.roomId, ChatShared(text: text.trim()));
    final windows = pdaChat().windows;
    final navigator = windows.navigatorKey?.currentState;
    if (windows.screenOpen.value && navigator != null) {
      windows.open(navigator, roomId: ChatFactionOps.roomId);
      return;
    }
    windows.openQuickWindow(ChatFactionOps.roomId);
  }

  static Future<void> openUrl(
    String url, {
    BrowserTapType tap = BrowserTapType.short,
    bool newTab = false,
    bool app = false,
    bool pdaIcon = false,
    int? Function()? reuse,
  }) async {
    final navigator = pdaChat().windows.leaveForBrowser();
    if (navigator == null) return;
    await inBrowser(navigator.context, url, tap, newTab, app: app, pdaIcon: pdaIcon, reuse: reuse);
  }

  static Future<void> inBrowser(
    BuildContext context,
    String url,
    BrowserTapType tap,
    bool newTab, {
    bool app = false,
    bool pdaIcon = false,
    int? Function()? reuse,
  }) async {
    final web = context.read<WebViewProvider>();
    if (newTab && (app || await Prefs().getDefaultBrowser() == 'app')) {
      final cold = web.tabList.isEmpty;
      pdaIcon
          ? web.pdaIconActivation(shortTap: true, context: context, automaticLogin: false)
          : web.browserShowInForeground = true;
      if (cold) await settledTabs(web);
      final found = reuse?.call();
      if (found != null) return showTab(web, found);
      if (web.tabList.isNotEmpty) {
        await web.addTab(url: url, splitApart: web.splitBrowsersActive && web.focusedGroup == SplitGroup.apart);
        web.activateTab(web.tabList.length - 1);
        return;
      }
    }
    if (!context.mounted) return;
    await web.openBrowserPreference(context: context, url: url, browserTapType: tap, focusedPanel: true, forceApp: app);
  }

  // A cold browser restores its tabs first
  static Future<void> settledTabs(WebViewProvider web) async {
    for (var i = 0, still = 0, count = -1; i < 80 && still < 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      still = web.tabList.isNotEmpty && web.tabList.length == count ? still + 1 : 0;
      count = web.tabList.length;
    }
  }

  static void showTab(WebViewProvider web, int index) {
    if (index != web.currentTab) {
      web.activateTab(index);
    } else if (!pdaChat().isLive(web.tabList[index])) {
      web.wakeTab(index);
    }
  }

  /// Where Torn Authentication lives
  static void openSettings() => _openPage(chatSettingsTapPayload);

  static void openAlerts() => _openPage(chatAlertsTapPayload);

  static void openChaining({required bool war}) {
    if (pdaChat().windows.leaveForBrowser(backTo: ChatFactionOps.roomId) == null) return;
    selectNotificationStream.add(chainingTapPayload(war: war));
  }

  static void _openPage(String payload) {
    final windows = pdaChat().windows;
    final navigator = windows.navigatorKey?.currentState;
    if (navigator == null) return;
    windows.hideQuickWindows();
    navigator.popUntil((route) => route.isFirst);
    selectNotificationStream.add(payload);
  }

  static const String shortcutPrefix = 'chat:';

  /// Null when the chat can't open it
  static String? shortcutTitle(String roomId) {
    final chat = pdaChat();
    if (!chat.session.usable || chat.prefs.hiddenRooms.contains(roomId)) return null;
    final known = chat.controller.conversations.where((r) => r.id == roomId).firstOrNull?.name;
    if (known != null) return known;
    if (chat.controller.isUnlisted(roomId)) return null;
    final cached = chat.prefs.shortcutCache.where((e) => e.startsWith('$roomId|')).firstOrNull;
    return cached?.substring(roomId.length + 1);
  }

  /// Remote Config native_chat_reply_enabled
  static Future<void> setReplyEnabled(bool value) async {
    if (value == await BackgroundPrefs().getNativeChatReplyEnabled()) return;
    await BackgroundPrefs().setNativeChatReplyEnabled(value);
    if (Platform.isIOS) await registerTornChatCategories(reply: value);
  }
}
