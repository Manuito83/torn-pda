// Dart imports:
// ignore_for_file: overridden_fields

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

// Package imports:
import 'package:animations/animations.dart';
import 'package:bot_toast/bot_toast.dart';
import 'package:dio/dio.dart';
//import 'package:bubble_showcase/bubble_showcase.dart';
import 'package:expandable/expandable.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
// Flutter imports:
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:showcaseview/showcaseview.dart';
import 'package:toastification/toastification.dart';
import 'package:torn_chat/chat_engine.dart';
import 'package:torn_pda/main.dart';
import 'package:torn_pda/utils/js_snippets/js_bank_vault.dart';
import 'package:torn_pda/utils/js_snippets/js_faction_fold.dart';
import 'package:torn_pda/utils/js_snippets/js_handlers.dart';
import 'package:torn_pda/models/bounties/bounties_model.dart';
import 'package:torn_pda/models/chaining/bars_model.dart';
import 'package:torn_pda/models/chaining/target_model.dart';
import 'package:torn_pda/providers/player_notes_controller.dart' show PlayerNoteColor;
import 'package:torn_pda/providers/pip_controller.dart';
// Project imports:
import 'package:torn_pda/models/items_model.dart';
import 'package:torn_pda/models/jail/jail_model.dart';
import 'package:torn_pda/models/oc/ts_members_model.dart';
import 'package:torn_pda/models/oc/yata_members_model.dart';
import 'package:torn_pda/models/quick_items_page.dart';
import 'package:torn_pda/models/chat/chat_models.dart';
import 'package:torn_pda/models/chat/chat_profile_icon.dart';
import 'package:torn_pda/models/tabsave_model.dart';
import 'package:torn_pda/models/userscript_model.dart';
import 'package:torn_pda/models/webview/blank_page.dart';
import 'package:torn_pda/models/webview/locked_tab_section.dart';
import 'package:torn_pda/pages/city/city_options.dart';
import 'package:torn_pda/pages/crimes/crimes_options.dart';
import 'package:torn_pda/pages/quick_items/quick_items_options.dart';
import 'package:torn_pda/pages/trades/trades_options.dart';
import 'package:torn_pda/pages/vault/vault_options_page.dart';
import 'package:torn_pda/utils/torn_web.dart';
import 'package:torn_pda/models/profile/basic_profile_model.dart';
import 'package:torn_pda/providers/api/api_v1_calls.dart';
import 'package:torn_pda/providers/api/api_v2_calls.dart';
import 'package:torn_pda/models/travel/oc_travel_check.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';
import 'package:torn_pda/providers/chain_status_controller.dart';
import 'package:torn_pda/providers/city_pda_map_controller.dart';
import 'package:torn_pda/providers/quick_items_faction_provider.dart';
import 'package:torn_pda/providers/quick_items_provider.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/targets_provider.dart';
import 'package:torn_pda/providers/terminal_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/trades_provider.dart';
import 'package:torn_pda/providers/user_controller.dart';
import 'package:torn_pda/providers/userscripts_provider.dart';
import 'package:torn_pda/providers/war_controller.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/torn-pda-native/auth/native_auth_models.dart';
import 'package:torn_pda/torn-pda-native/auth/native_auth_provider.dart';
import 'package:torn_pda/torn-pda-native/auth/native_user_provider.dart';
import 'package:torn_pda/utils/country_check.dart';
import 'package:torn_pda/utils/download_error.dart';
import 'package:torn_pda/utils/html_parser.dart' as pda_parser;
import 'package:torn_pda/utils/js_snippets/js_snippets.dart';
import 'package:torn_pda/widgets/chat/chat_icon_menu.dart';
import 'package:torn_pda/widgets/chat/chat_toast.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';
import 'package:torn_pda/utils/js_snippets/js_blank_probe.dart';
import 'package:torn_pda/utils/js_snippets/js_chain_web.dart';
import 'package:torn_pda/utils/js_snippets/js_chat_profile_icon.dart';
import 'package:torn_pda/utils/js_snippets/city_map_snippets.dart';
import 'package:torn_pda/utils/js_snippets/remote_snippets.dart';
import 'package:torn_pda/utils/notification.dart';
import 'package:torn_pda/utils/number_formatter.dart';
import 'package:torn_pda/utils/firebase_firestore.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/user_helper.dart';
import 'package:torn_pda/utils/webview/webview_handlers.dart';
import 'package:torn_pda/utils/webview/webview_live_update_handlers.dart';
import 'package:torn_pda/utils/webview/webview_notification_handlers.dart';
import 'package:torn_pda/utils/webview/webview_utils.dart';
import 'package:torn_pda/utils/webview_dialog_helper.dart';
import 'package:torn_pda/widgets/bounties/bounties_widget.dart';
import 'package:torn_pda/widgets/chaining/chain_widget.dart';
import 'package:torn_pda/widgets/city/city_map_frame.dart';
import 'package:torn_pda/widgets/city/city_widget.dart';
import 'package:torn_pda/widgets/crimes/crimes_widget.dart';
import 'package:torn_pda/widgets/crimes/faction_crimes_widget.dart';
import 'package:torn_pda/widgets/dotted_border.dart';
import 'package:torn_pda/widgets/gym/steadfast_widget.dart';
import 'package:torn_pda/widgets/jail/jail_widget.dart';
import 'package:torn_pda/widgets/profile_check/profile_check.dart';
import 'package:torn_pda/widgets/quick_items/quick_items_widget.dart';
import "package:torn_pda/widgets/settings/userscripts_add_dialog.dart";
import 'package:torn_pda/widgets/trades/trades_widget.dart';
import 'package:torn_pda/widgets/vault/vault_widget.dart';
import 'package:torn_pda/widgets/webviews/browser_reload_button.dart';
import 'package:torn_pda/widgets/webviews/browser_zoom_live_panel.dart';
import 'package:torn_pda/widgets/webviews/chaining_payload.dart';
import 'package:torn_pda/widgets/webviews/custom_appbar.dart';
import 'package:torn_pda/widgets/webviews/dev_tools/dev_tools_main.dart';
import 'package:torn_pda/widgets/webviews/handlers/travel_handler.dart';
import 'package:torn_pda/widgets/webviews/memory_widget_browser.dart';
import 'package:torn_pda/widgets/webviews/tabs_hide_reminder.dart';
import 'package:torn_pda/widgets/webviews/webview_recovery.dart';
import 'package:torn_pda/widgets/webviews/webview_shortcuts_dialog.dart';
import 'package:torn_pda/widgets/webviews/webview_terminal.dart';
import 'package:torn_pda/widgets/webviews/webview_url_dialog.dart';
import 'package:url_launcher/url_launcher.dart';

class HealingPages {
  String? description;
  String? url;

  HealingPages({this.description}) {
    switch (description) {
      case "Personal":
        url = 'https://www.torn.com/item.php#medical-items';
      case "Faction":
        url = 'https://www.torn.com/factions.php?step=your#/tab=armoury&start=0&sub=medical';
    }
  }
}

class VaultsOptions {
  String? description;

  VaultsOptions({this.description}) {
    switch (description) {
      case "Personal vault":
        break;
      case "Faction vault":
        break;
      case "Company vault":
        break;
      case "Personal vault (new tab)":
        break;
      case "Faction vault (new tab)":
        break;
      case "Company vault (new tab)":
        break;
    }
  }
}

final chainingAidPopupChoices = <HealingPages>[
  HealingPages(description: "Personal"),
  HealingPages(description: "Faction"),
];

class WebViewFull extends StatefulWidget {
  final String tabUid;
  final int? windowId;
  final String customTitle;
  final String? customUrl;
  //final bool dialog;
  final bool useTabs;
  final bool chatRemovalActive;
  final bool allowDownloads;
  final bool loadWhenHidden;

  @override
  final GlobalKey<WebViewFullState>? key;

  // Chaining
  final bool isChainingBrowser;
  final ChainingPayload? chainingPayload;

  // Scroll to restore after the first load (used when rebuilding a tab whose renderer died)
  final int? restoreScrollX;
  final int? restoreScrollY;

  // Set when the tab is rebuilt after a failure: placeholder plus main frame retries (Android only)
  final String? recoveryReason;

  const WebViewFull({
    required this.tabUid,
    this.windowId,
    this.customUrl = 'https://www.torn.com',
    this.customTitle = '',
    //this.dialog = false,
    this.useTabs = false,
    this.chatRemovalActive = false,
    this.allowDownloads = true,
    this.loadWhenHidden = false,
    this.key,
    this.restoreScrollX,
    this.restoreScrollY,
    this.recoveryReason,

    // Chaining
    this.isChainingBrowser = false,
    this.chainingPayload,
  }) : super(key: key);

  @override
  WebViewFullState createState() => WebViewFullState();
}

class WebViewFullState extends State<WebViewFull>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin, TickerProviderStateMixin {
  // DEBUG SCRIPT INJECTION (logs)
  final bool _debugScriptsInjection = false;

  InAppWebViewController? webViewController;
  ForeignStocksWebviewHandler? _travelHandler;
  var _initialWebViewSettings = InAppWebViewSettings();

  // #2843 telemetry
  Timer? _webViewCreatedWatchdog;
  bool _webViewCreatedFired = false;

  //int _loadTimeMill = 0;

  CookieManager cm = CookieManager.instance();

  bool _firstLoadRevertBackground = true;
  bool _firstLoadRestoreDownloads = true;

  // Allow navigation once even with a full locked page
  bool _forceAllowWhenLocked = false;
  bool _firstLoadCompleted = false;
  DateTime? _lastFullLockBackgroundTabOpen;

  URLRequest? _initialUrl;
  int? _windowId;
  String? _pageTitle = "";
  String _currentUrl = '';
  String _lastReportedUrl = '';
  // From onLoadStart and onUpdateVisitedHistory
  WebUri? _latestUrl;
  bool _visitedOtherSite = false;
  bool _pullRefreshing = false;
  Timer? _showCaseTimer;
  late final String _tabUid;

  bool _heightExtendInjected = false;
  // Bumped on each load start
  int _loadGen = 0;

  // Serializes concurrent _addUserScriptsAvoidDuplicates calls so remove+add cant' cause issues
  Future<void> _scriptLock = Future.value();

  // Userscript groups this tab may have registered
  final Set<String> _registeredScriptGroups = {};
  // Source string of each registered userscript group
  final Map<String, String> _registeredSources = {};

  // The handler bundle is constant for the life
  // of the webview, so we register it once and never remove or re-add it
  // to avoid collisions and ensure that they are active
  bool _handlersInjected = false;
  bool _browserUnderChat = false;
  DateTime? _loadStartedAt;
  OverlayEntry? _zoomPanel;

  // Scripts registered at webview construction (before the first load), computed once
  UnmodifiableListView<UserScript>? _initialUserScriptsCache;
  List<String> _initialScriptGroups = const [];
  bool _initialUserScriptsComputed = false;

  bool _backButtonPopsContext = true;

  var _travelAbroad = false;
  var _travelHomeIconTriggered = false;

  var _crimesActive = false;
  final _crimesController = ExpandableController();

  Widget _gymExpandable = const SizedBox.shrink();

  var _tradesFullActive = false;
  var _tradesIconActive = false;
  Widget _tradesExpandable = const SizedBox.shrink();
  bool _tradesPreferencesLoaded = false;
  bool _tradeCalculatorEnabled = false;
  DateTime? _tradesOnResourceTriggerTime; // Null check afterwards (avoid false positives)

  DateTime _lastTradeCall = DateTime.now().subtract(const Duration(minutes: 1));
  // Sometimes the first call to trades will not detect that we are in, hence
  // travel icon won't show and [_decideIfCallTrades] won't trigger again. This
  // way we allow it to trigger again.
  bool _lastTradeCallWasIn = false;

  bool _vaultEnabled = false;
  bool _vaultPreferencesLoaded = false;
  bool _vaultIconActive = false;
  bool _vaultDetected = false;
  Widget _vaultExpandable = const SizedBox.shrink();
  DateTime _vaultTriggeredTime = DateTime.now().subtract(const Duration(minutes: 1));
  DateTime? _vaultOnResourceTriggerTime; // Null check afterwards (avoid false positives)

  DateTime? _assessGymAndHuntingEnergyWarningTriggerTime;
  DateTime? _assessTravelAgencyEnergyNerveLifeWarningTriggerTime;

  var _cityEnabled = false;
  var _cityIconActive = false;
  bool _cityPreferencesLoaded = false;
  Widget _cityExpandable = const SizedBox.shrink();
  final _cityPdaMapButton = GlobalKey();
  late final CityPdaMapController _cityPdaMap = CityPdaMapController(
    web: () => webViewController,
    pushFrame: (page, hole, pick, {required arrival}) => pushCityMapFrame(
      context,
      page: page,
      hole: hole,
      pick: pick,
      webArea: _webViewAreaKey,
      button: _cityPdaMapButton,
      arrival: arrival,
      prices: _cityPdaMap.prices,
    ),
    mayAutoOpen: () =>
        mounted &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
        _webViewProvider.isTabUidOnScreen(_tabUid),
    toast: (text) => BotToast.showText(text: text, contentColor: Colors.grey[700]!),
    debugToast: (text) => logToUser(text, duration: 8),
    fetchItems: _fetchCityItems,
  );

  var _bazaarActiveOwn = false;
  var _bazaarFillActive = false;

  var _localChatRemovalActive = false;
  bool _chatReloadPending = false;
  var _localChatRemoveActiveBeforeFullScreen = false;

  var _quickItemsActive = false;
  var _quickItemsFactionActive = false;
  final _quickItemsController = ExpandableController();
  final _quickItemsFactionController = ExpandableController();
  DateTime? _quickItemsFactionOnResourceTriggerTime; // Null check afterwards (avoid false positives)

  // NNB is called from onPageVisit and onLoadStart, so API fetch and script activation have several checks
  DateTime? _nnbTriggeredTime;
  late DateTime _yataTriggeredTime;
  late DateTime _tsTriggeredTime;
  final _ocNnbController = ExpandableController();
  String _ocSource = "";

  Widget _jailExpandable = const SizedBox.shrink();
  DateTime? _jailOnResourceTriggerTime; // Null check afterwards (avoid false positives)
  JailModel? _jailModel;

  Widget _bountiesExpandable = const SizedBox.shrink();
  DateTime? _bountiesOnResourceTriggerTime; // Null check afterwards (avoid false positives)
  BountiesModel? _bountiesModel;

  DateTime? _urlTriggerTime;
  DateTime? _lastReportTabLoadUrlTime; // Track when reportTabLoadUrl was last called

  // Allow onProgressChanged to call several sections, for better responsiveness,
  // while making sure that we don't call the API each time
  bool _crimesTriggered = false;
  bool _gymTriggered = false;
  bool _quickItemsTriggered = false;
  bool _quickItemsFactionTriggered = false; // Only in onLoadResource
  bool _cityTriggered = false;
  bool _tradesTriggered = false;
  bool _vaultTriggered = false;
  bool _ocNnbTriggered = false;

  Widget _profileAttackWidget = const SizedBox.shrink();
  var _lastProfileVisited = "";
  var _profileTriggered = false;
  var _attackTriggered = false;

  final List<String> _lastAttackedTargets = <String>[];
  final List<String> _lastAttackedMembers = <String>[];

  final UserController _u = Get.find<UserController>();
  late TerminalProvider _terminalProvider;

  late WebViewProvider _webViewProvider;

  final _popupOptionsChoices = <VaultsOptions>[
    VaultsOptions(description: "Personal vault"),
    VaultsOptions(description: "Faction vault"),
    VaultsOptions(description: "Company vault"),
    VaultsOptions(description: "Personal vault (new tab)"),
    VaultsOptions(description: "Faction vault (new tab)"),
    VaultsOptions(description: "Company vault (new tab)"),
  ];

  bool _scrollAfterLoad = false;
  bool _reloadInProgress = false;
  bool _reloadRequestActive = false;
  Timer? _reloadWatchdog;
  static const Duration _reloadProbeTimeout = Duration(seconds: 3);
  static const Duration _longAway = Duration(seconds: 45);
  DateTime? _hiddenAt;
  int? _scrollY = 0;
  int? _scrollX = 0;

  // Parked: background tab sent to about:blank while the app is minimized (Android)
  static const String _blankUrl = "about:blank";

  Timer? _blankTabCheckTimer;
  bool? _publishedOnScreen;
  bool _isParked = false;
  bool _wakingFromPark = false;
  String? _parkedUrl;

  // Android's initial load overwrites earlier loads
  bool _initialLoadStarted = false;
  String? _urlBeforeInitialLoad;
  Timer? _initialLoadTimer;
  bool get initialLoadPending => Platform.isAndroid && _windowId == null && !_initialLoadStarted;

  bool _markInitialLoadStarted() {
    if (_initialLoadStarted) return false;
    _initialLoadStarted = true;
    _initialLoadTimer?.cancel();
    final String? pendingUrl = _urlBeforeInitialLoad;
    _urlBeforeInitialLoad = null;
    if (pendingUrl == null) return false;
    _loadUrl(pendingUrl);
    return true;
  }

  void discardUrlBeforeInitialLoad() => _urlBeforeInitialLoad = null;

  String? get urlBeforeInitialLoad => _urlBeforeInitialLoad;

  // Downloads never report the initial load
  void _watchInitialLoad() {
    if (_initialLoadTimer != null || _urlBeforeInitialLoad == null || !initialLoadPending) return;
    if (!_webViewProvider.browserShowInForeground || !_webViewProvider.isTabUidVisible(_tabUid)) return;
    var shownTicks = 0;
    _initialLoadTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      final bool shown =
          mounted && _webViewProvider.browserShowInForeground && _webViewProvider.isTabUidVisible(_tabUid);
      if (!shown || !initialLoadPending) {
        timer.cancel();
        _initialLoadTimer = null;
        return;
      }
      if (++shownTicks >= 2) _markInitialLoadStarted();
    });
  }

  bool get isParked => _isParked;

  /// The blank page must never reach the tab state (URL, title, history, scroll)
  bool _isParkingBlank(Uri? uri) => _parkedUrl != null && uri?.toString() == _blankUrl;

  // Rebuild recovery (Android): placeholder over the new webview plus main frame retries
  WebviewRecovery? _recovery;
  bool _restoreScrollAfterRebuild = false;
  bool _backgroundSnapshotRequested = false;

  bool _foundDisposedRotation = false;
  int _disposedScrollX = 0;
  int _disposedScrollY = 0;

  double _progress = 0;

  final GlobalKey _webViewAreaKey = GlobalKey();
  DateTime? _loadStopTime;
  static const MethodChannel _nativeChannel = MethodChannel('tornpda.channel');

  // Animation variables for smooth progress bar
  late AnimationController _progressController;
  late Animation<double> _progressAnimation;
  final ValueNotifier<double> _animatedProgress = ValueNotifier(0);

  late SettingsProvider _settingsProvider;
  late UserScriptsProvider _userScriptsProvider;
  late ThemeProvider _themeProvider;

  PullToRefreshController? _pullToRefreshController;

  bool _findInPageActive = false;
  bool _wasFullScreenActiveWhenFindActivated = false;
  UiMode? _previousUiMode;
  final _findController = TextEditingController();
  final _findFocus = FocusNode();
  var _findFirstSubmitted = false;
  var _findPreviousText = "";
  final _findInteractionController = Platform.isWindows ? null : FindInteractionController();

  bool _omitTabHistory = false;

  // This is only temporary by design - warning should not pop up only once, but it also doesn't need to be shown
  // every time the user reloads the page.
  bool _bugReportsWarningPrompted = false;

  // Chaining configuration
  bool _isChainingBrowser = false;
  ChainingPayload? _chainingPayload;

  final _chainWidgetController = ExpandableController();
  final _chainWidgetKey = GlobalKey();
  ChainStatusController _chainStatusProvider = Get.find<ChainStatusController>();
  late TargetsProvider _targetsProvider;
  WarController? _w;
  int _attackNumber = 0;
  String? _factionName = "";
  int? _lastOnline = 0;
  bool _nextButtonPressed = false;
  // Chaining configuration ends

  // Native Auth management
  late NativeUserProvider _nativeUser;
  late NativeAuthProvider _nativeAuth;

  // Time triggers for login error
  DateTime? _loginErrorToastTimer;

  // Showcases
  final GlobalKey _showCaseTitleBar = GlobalKey();
  final GlobalKey _showCaseCloseButton = GlobalKey();
  final GlobalKey _showCasePlayPauseChain = GlobalKey();
  final GlobalKey _showCaseTradeOptions = GlobalKey();

  final _scrollControllerBugsReport = ScrollController();

  bool _showMemoryWidget = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();

    _tabUid = widget.tabUid;

    WidgetsBinding.instance.addObserver(this);
    pdaChat().windows.screenOpen.addListener(_onChatScreen);

    _webViewProvider = Provider.of<WebViewProvider>(context, listen: false);
    _settingsProvider = Provider.of<SettingsProvider>(context, listen: false);

    _startWebViewCreatedWatchdog();

    // Reuse windowId only before first load
    final String? savedUrl = _webViewProvider.getTabByUid(_tabUid)?.currentUrl;
    _windowId = _isBlankUrl(savedUrl) ? widget.windowId : null;
    final String? rebuiltWindowUrl = widget.windowId != null && _windowId == null ? savedUrl : null;

    // Check rotation! Webview will dispose itself
    // If we find a matching disposed tab, sharing the SAME KEY, it means that it was disposed (most probably due to rotation)
    // so we need to restore its state manually here (we'll also scroll in onLoadStop)
    // Note: we are not limiting this check to when rotation is allowed, as iPadOS can rotate even if the app doesn't allow it
    for (var disposedTab in _webViewProvider.rotatedTabDetails) {
      if (disposedTab.key == widget.key) {
        _foundDisposedRotation = true;
        final String? disposedUrl = disposedTab.currentUrl;
        _initialUrl = URLRequest(url: WebUri(_isBlankUrl(disposedUrl) ? widget.customUrl! : disposedUrl!));
        _disposedScrollX = disposedTab.scrollX ?? 0;
        _disposedScrollY = disposedTab.scrollY ?? 0;
        log(
          "Found rotated webview ${widget.key}, url ${disposedTab.currentUrl}, scrollY $_disposedScrollY, scrollX $_disposedScrollX",
          name: "ROTATED WEBVIEW",
        );

        // Give it a second to that all disposed/reinitiated webviews load, then clear the list
        Future.delayed(const Duration(milliseconds: 1000), () {
          _webViewProvider.rotatedTabDetails.clear();
        });
      }
    }

    if (!_foundDisposedRotation) {
      // This is not a initialised tab after a rotation/disposed, so we use the standard URL
      _initialUrl = URLRequest(url: WebUri(rebuiltWindowUrl ?? widget.customUrl!));

      // We keep the list of rotated tabs tidy (not strictly necessary)
      _webViewProvider.rotatedTabDetails.clear();
    }

    // Rebuilt after a renderer death (a rotation restores its own position, just above)
    if (!_foundDisposedRotation && (widget.restoreScrollX != null || widget.restoreScrollY != null)) {
      _scrollX = widget.restoreScrollX ?? 0;
      _scrollY = widget.restoreScrollY ?? 0;
      _scrollAfterLoad = true;
      _restoreScrollAfterRebuild = widget.recoveryReason != null;
    }

    if (Platform.isAndroid && widget.recoveryReason != null) {
      // Taken here even with the kill switch off, so no capture outlives the tab that owns it
      final Uint8List? shot = _webViewProvider.getTabByUid(_tabUid)?.rendererGoneSnapshot;
      _webViewProvider.clearTabSnapshot(_tabUid);

      if (_settingsProvider.browserRecoveryOverlayActive) {
        _recovery = WebviewRecovery(
          reason: widget.recoveryReason!,
          snapshot: shot,
          urlToReload: () => (widget.customUrl?.isNotEmpty ?? false) ? widget.customUrl! : _currentUrl,
          tabCount: () => _webViewProvider.tabList.length,
          onReload: _reloadForRecovery,
          onChanged: () {
            if (mounted) setState(() {});
          },
          onLog: _logRecovery,
        );
      }
    }

    // We will later changed this for a listenable one in build()
    _themeProvider = Provider.of<ThemeProvider>(context, listen: false);

    PlatformInAppWebViewController.debugLoggingSettings.enabled = false;

    _localChatRemovalActive = widget.chatRemovalActive;

    _userScriptsProvider = Provider.of<UserScriptsProvider>(context, listen: false);

    _nativeUser = context.read<NativeUserProvider>();
    _nativeAuth = context.read<NativeAuthProvider>();

    _isChainingBrowser = widget.isChainingBrowser;
    if (_isChainingBrowser && widget.chainingPayload == null) {
      // Defensive: a chaining tab rebuilt without its payload would crash below; degrade to a normal tab
      _isChainingBrowser = false;
      if (!Platform.isWindows) {
        FirebaseCrashlytics.instance.recordError(
          "Chaining tab rebuilt without payload (degraded to normal tab)",
          null,
          fatal: false,
        );
      }
    }
    if (_isChainingBrowser) {
      _chainingPayload = widget.chainingPayload;
      _w = Get.find<WarController>();
      String? title = _chainingPayload!.attackNameList[0];
      _pageTitle = title;
      // Decide if voluntarily skipping first target (always when it's a panic target)
      _assessFirstTargetsOnLaunch();
      if (_chainStatusProvider.watcherActive) {
        _chainWidgetController.expanded = true;
      }
      _targetsProvider = Provider.of<TargetsProvider>(context, listen: false);
      if (_chainingPayload!.war) {
        _lastAttackedMembers.clear();
        _lastAttackedMembers.add(_chainingPayload!.attackIdList[0]);
      } else {
        _lastAttackedTargets.clear();
        _lastAttackedTargets.add(_chainingPayload!.attackIdList[0]);
      }
    } else {
      _pageTitle = widget.customTitle;
    }

    _findController.addListener(onFindInputTextChange);

    final uaSuffix = webviewUserAgentSuffix;

    _initialWebViewSettings = InAppWebViewSettings(
      cacheEnabled: _settingsProvider.webviewCacheEnabledRemoteConfig == "user"
          ? _settingsProvider.webviewCacheEnabled
          : _settingsProvider.webviewCacheEnabledRemoteConfig == "on"
          ? true
          : false,
      transparentBackground: true,
      hardwareAcceleration: _webViewProvider.webViewHardwareLayerActive,
      useOnLoadResource: true,
      useShouldOverrideUrlLoading: true,
      // Android: handle renderer-process death when OOM / crashed WebView
      useOnRenderProcessGone: _settingsProvider.browserRenderProcessGoneRemoteConfigAllowed,
      loadWhenHidden: widget.loadWhenHidden,
      javaScriptCanOpenWindowsAutomatically: true,
      applicationNameForUserAgent: uaSuffix.isEmpty ? null : uaSuffix,
      isInspectable: kDebugMode || _settingsProvider.browserRemoteDebugging,

      /// [useShouldInterceptAjaxRequest] This is deactivated sometimes as it interferes with
      /// hospital timer, company applications, etc. There is a bug on iOS if we activate it
      /// and deactivate it dynamically, where onLoadResource stops triggering!
      //useShouldInterceptAjaxRequest: false,
      mixedContentMode: MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
      cacheMode: _settingsProvider.webviewCacheEnabledRemoteConfig == "user"
          ? _settingsProvider.webviewCacheEnabled
                ? CacheMode.LOAD_DEFAULT
                : CacheMode.LOAD_NO_CACHE
          : _settingsProvider.webviewCacheEnabledRemoteConfig == "on"
          ? CacheMode.LOAD_DEFAULT
          : CacheMode.LOAD_NO_CACHE,
      safeBrowsingEnabled: false,
      // [supportMultipleWindows]:
      // If enabled on iOS, it will trigger onCreateWindow but also browse
      // in the current tab. Android will only trigger onCreateWindow.
      supportMultipleWindows: Platform.isAndroid,
      initialScale: _settingsProvider.androidBrowserScale,
      useWideViewPort: false,
      allowsLinkPreview: _settingsProvider.iosAllowLinkPreview,
      disableLongPressContextMenuOnLinks: true,
      ignoresViewportScaleLimits: _settingsProvider.iosBrowserPinch,
      disallowOverScroll: _settingsProvider.iosDisallowOverscroll,
      overScrollMode: OverScrollMode.NEVER,
      // These two allow video playing for crimes
      mediaPlaybackRequiresUserGesture: false,
      allowsInlineMediaPlayback: true,
      //
      useOnDownloadStart: widget.allowDownloads,
      // Fixed accessibility (Android default). Proportional sizing is handled by textZoom.
      minimumFontSize: Platform.isAndroid ? 8 : 0,
      // Pin textZoom to 100 on Android so the webview ignores the system font scale
      // From inappwebview 6.2.0-beta.3 textZoom defaults to null and the system scale leaks in
      textZoom: Platform.isAndroid ? _settingsProvider.androidBrowserTextZoom : null,
      contentBlockers: [
        if (pdaChat().session.compiled && _webViewProvider.chatHidden(widget.chatRemovalActive))
          tchatBundleBlocker,
      ],
    );

    _pullToRefreshController = Platform.isWindows
        ? null
        : PullToRefreshController(
            settings: PullToRefreshSettings(
              color: Colors.orange[800],
              size: PullToRefreshSize.DEFAULT,
              backgroundColor: _themeProvider.secondBackground,
              enabled: _settingsProvider.browserRefreshMethod != BrowserRefreshSetting.icon || false,
              slingshotDistance: 300,
              distanceToTriggerSync: 300,
            ),
            onRefresh: () async {
              _pullRefreshing = true;
              await _reload();
            },
          );

    // Initialize progress animation controller
    _progressController = AnimationController(duration: const Duration(milliseconds: 300), vsync: this);

    _progressAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _progressController, curve: Curves.easeInOut));

    _progressAnimation.addListener(_onProgressAnimationUpdate);
  }

  @override
  void didChangeMetrics() async {
    super.didChangeMetrics();

    // Update the scrolls with the latest width available
    // (in case we need to regenerate the webview after rotating the screen)
    // If null, it's probably because the webview is not yet initialized (so we don't log)
    // Parked (blank) pages and pending restores would report a position we must not save
    if (_isParked || _scrollAfterLoad) return;

    try {
      final scrollX = await webViewController?.getScrollX();
      if (scrollX != null) {
        _scrollX = scrollX;
      }

      final scrollY = await webViewController?.getScrollY();
      if (scrollY != null) {
        _scrollY = scrollY;
      }
    } catch (e) {
      // Webview might be disposed
    }
  }

  @override
  void dispose() async {
    try {
      // Before anything that can throw, so the snapshot never stays in the image cache
      _recovery?.dispose();
      _hideZoomPanel();

      _webViewCreatedWatchdog?.cancel();
      _reloadWatchdog?.cancel();
      _initialLoadTimer?.cancel();
      _blankTabCheckTimer?.cancel();
      _showCaseTimer?.cancel();

      final Key? key = widget.key;
      final TerminalProvider terminal = _terminalProvider;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _webViewProvider.releaseTabConsole(terminal, tabUid: _tabUid, disposedKey: key),
      );

      // Send details to provider in case we are rotating
      _webViewProvider.rotatedTabDetails.add(
        RotatedDisposedTabDetails(key: widget.key, currentUrl: _currentUrl, scrollY: _scrollY, scrollX: _scrollX),
      );

      WidgetsBinding.instance.removeObserver(this);
      pdaChat().windows.screenOpen.removeListener(_onChatScreen);
      _findController.removeListener(onFindInputTextChange);
      _findController.dispose();
      _findFocus.dispose();

      _chainWidgetController.dispose();
      _crimesController.dispose();
      _quickItemsController.dispose();
      _quickItemsFactionController.dispose();
      _ocNnbController.dispose();

      _scrollControllerBugsReport.dispose();

      // Dispose progress animation controller
      _progressAnimation.removeListener(_onProgressAnimationUpdate);
      _progressController.dispose();
      _animatedProgress.dispose();

      _cityPdaMap.dispose();
      webViewController?.dispose();
    } catch (e, t) {
      if (!Platform.isWindows) FirebaseCrashlytics.instance.log("PDA Crash at WebviewFull dispose");
      if (!Platform.isWindows) FirebaseCrashlytics.instance.recordError("PDA Error: $e", t);
      logToUser("PDA Crash at WebviewFull dispose: $e, $t");
    } finally {
      super.dispose();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (Platform.isWindows) return;

    if (state == AppLifecycleState.hidden) {
      _hiddenAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final DateTime? hiddenAt = _hiddenAt;
      _hiddenAt = null;
      if (hiddenAt != null && DateTime.now().difference(hiddenAt) >= _longAway) _refreshTornPage();
    }

    if (Platform.isAndroid) {
      if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
        if (!_backgroundSnapshotRequested) {
          _backgroundSnapshotRequested = true;
          _captureTabSnapshot();
        }
        if (_webViewProvider.browserDoNotPauseWebview) return;
        webViewController?.pauseTimers();
      } else {
        webViewController?.resumeTimers();
        // A renderer killed while we were in background
        if (state == AppLifecycleState.resumed) {
          _backgroundSnapshotRequested = false;
          final bool willRebuild = _webViewProvider.getTabByUid(_tabUid)?.needsReloadAfterRendererGone ?? false;
          _webViewProvider.reloadActiveTabIfRendererGone();
          if (!willRebuild) _webViewProvider.clearTabSnapshot(_tabUid);
          _webViewProvider.scheduleBlankCheck();
        }
      }
    }
  }

  void _refreshTornPage() {
    final String source = ChatEngine.pageResumeJS;
    if (source.isEmpty || !_webViewProvider.tornPageRefreshRC || !isTornHost(Uri.tryParse(_currentUrl)?.host)) {
      return;
    }
    webViewController?.evaluateJavascript(source: source).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    _terminalProvider = Provider.of<TerminalProvider>(context, listen: false);
    _themeProvider = Provider.of<ThemeProvider>(context);
    _settingsProvider = Provider.of<SettingsProvider>(context);

    return ShowCaseWidget(
      builder: (ctx) {
        if (_webViewProvider.browserShowInForeground) {
          launchShowCases(ctx);
        }
        return buildScaffold(context);
      },
    );
  }

  // ! Ensure that any showcases here are also taken into account in the showcases in [webview_stackview.dart],
  // ! as the ones here need to fire first. Then only the others are allowed to fire.
  void launchShowCases(BuildContext ctx) {
    if (!_webViewProvider.browserShowInForeground) return;
    if (_showCaseTimer?.isActive ?? false) return;
    final List<String> seen = _settingsProvider.showCases;
    final bool barSeen = seen.contains(
      _webViewProvider.bottomBarStyleEnabled ? "webview_closeButton" : "webview_titleBar",
    );
    final bool chainSeen =
        !(widget.isChainingBrowser && _webViewProvider.currentTab == 0) || seen.contains("webview_playPauseChain");
    if (barSeen && chainSeen && seen.contains("webview_tradesOptions")) return;

    _showCaseTimer = Timer(const Duration(seconds: 1), () async {
      final List showCases = <GlobalKey<State<StatefulWidget>>>[];

      if (_webViewProvider.bottomBarStyleEnabled) {
        if (!_settingsProvider.showCases.contains("webview_closeButton")) {
          _settingsProvider.addShowCase = "webview_closeButton";
          showCases.add(_showCaseCloseButton);
        }
      } else {
        if (!_settingsProvider.showCases.contains("webview_titleBar")) {
          _settingsProvider.addShowCase = "webview_titleBar";
          showCases.add(_showCaseTitleBar);
        }
      }

      if (widget.isChainingBrowser &&
          _webViewProvider.currentTab == 0 &&
          !_settingsProvider.showCases.contains("webview_playPauseChain")) {
        _settingsProvider.addShowCase = "webview_playPauseChain";
        showCases.add(_showCasePlayPauseChain);
      }

      if (!_settingsProvider.showCases.contains("webview_tradesOptions")) {
        _settingsProvider.addShowCase = "webview_tradesOptions";
        showCases.add(_showCaseTradeOptions);
      }

      if (showCases.isNotEmpty) {
        ShowCaseWidget.of(ctx).startShowCase(showCases as List<GlobalKey<State<StatefulWidget>>>);
      }
    });
  }

  Widget buildScaffold(BuildContext context) {
    final bool dialog = _webViewProvider.bottomBarStyleEnabled && _webViewProvider.bottomBarStyleType == 2;

    return Container(
      color: _themeProvider.currentTheme == AppTheme.light
          ? MediaQueryData.fromView(View.of(context)).orientation == Orientation.portrait
                ? Colors.blueGrey
                : Colors.grey[900]
          : _themeProvider.currentTheme == AppTheme.dark
          ? Colors.grey[900]
          : Colors.black,
      child: SafeArea(
        top: !dialog && !(_settingsProvider.fullScreenOverNotch && _webViewProvider.currentUiMode == UiMode.fullScreen),
        bottom:
            !dialog && !(_settingsProvider.fullScreenOverBottom && _webViewProvider.currentUiMode == UiMode.fullScreen),
        left: assessSafeAreaSide(dialog, "left"),
        right: assessSafeAreaSide(dialog, "right"),
        child: Consumer<WebViewProvider>(
          builder: (context, wv, child) {
            // Execute exit fullscreen script when entering fullscreen mode
            if (_previousUiMode != wv.currentUiMode && wv.currentUiMode == UiMode.fullScreen) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _assessExitFullScreenScript();
              });
            }
            _previousUiMode = wv.currentUiMode;

            return Scaffold(
              resizeToAvoidBottomInset:
                  // Dialog displaces the webview up by default
                  _settingsProvider.androidFastKeyboard
                  ? false
                  : !(_webViewProvider.bottomBarStyleEnabled && _webViewProvider.bottomBarStyleType == 2),
              backgroundColor: _themeProvider.canvas,
              appBar: _webViewProvider.bottomBarStyleEnabled || wv.currentUiMode == UiMode.fullScreen
                  // Show appBar only if we are not showing the webView in a dialog style
                  ? null
                  : _settingsProvider.appBarTop
                  ? buildCustomAppBar()
                  : null,
              bottomNavigationBar: _webViewProvider.bottomBarStyleEnabled
                  ? null
                  :
                    // With appbar bottom, add appbar and some space for tabs
                    !_settingsProvider.appBarTop && _webViewProvider.currentUiMode == UiMode.window
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(height: AppBar().preferredSize.height, child: buildCustomAppBar()),
                        SizedBox(height: _webViewProvider.hideTabs || !_settingsProvider.useTabsFullBrowser ? 0 : 40),
                      ],
                    )
                  :
                    // With appbar top, still add some space below for tabs
                    SizedBox(height: _webViewProvider.hideTabs || !_settingsProvider.useTabsFullBrowser ? 0 : 40),
              body: Container(
                // Background color for all browser widgets
                color: _themeProvider.currentTheme == AppTheme.extraDark ? Colors.black : Colors.grey[900],
                child: Column(
                  children: [
                    Expanded(child: mainWebViewColumn()),
                    if (_webViewProvider.currentUiMode == UiMode.window &&
                        _webViewProvider.bottomBarStyleEnabled &&
                        _webViewProvider.browserBottomBarStylePlaceTabsAtBottom)
                      _bottomBarStyleBottomBar(),
                    SizedBox(
                      height: !_webViewProvider.bottomBarStyleEnabled
                          ? 0
                          : _webViewProvider.hideTabs || !_settingsProvider.useTabsFullBrowser
                          ? 0
                          : 40,
                    ),
                    if (_webViewProvider.currentUiMode == UiMode.window &&
                        _webViewProvider.bottomBarStyleEnabled &&
                        !_webViewProvider.browserBottomBarStylePlaceTabsAtBottom)
                      _bottomBarStyleBottomBar(),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  bool assessSafeAreaSide(bool dialog, String safeSide) {
    if (safeSide == "left" &&
        _webViewProvider.webViewSplitActive &&
        _webViewProvider.splitLeftSlot == SplitSlotContent.app) {
      return false;
    } else if (safeSide == "right" &&
        _webViewProvider.webViewSplitActive &&
        _webViewProvider.splitRightSlot == SplitSlotContent.app) {
      return false;
    } else {
      if (!dialog) {
        if (!(_settingsProvider.fullScreenOverSides && _webViewProvider.currentUiMode == UiMode.fullScreen)) {
          return true;
        } else {
          return false;
        }
      } else {
        return false;
      }
    }
  }

  Widget _bottomBarStyleBottomBar() {
    if (_findInPageActive) {
      return Container(
        color: _themeProvider.secondBackground,
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () async {
                if (_findInteractionController == null) return;
                setState(() {
                  _findInPageActive = false;
                });
                _findController.text = "";
                _findInteractionController.clearMatches();
                _findFirstSubmitted = false;
              },
            ),
            Flexible(
              child: Form(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
                      child: Row(
                        children: <Widget>[
                          Flexible(
                            child: TextField(
                              onEditingComplete: () {
                                _findPreviousText = _findController.text;
                                _findAll();
                                _findFocus.unfocus();
                              },
                              controller: _findController,
                              focusNode: _findFocus,
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                hintText: "What are you looking for?",
                                hintStyle: TextStyle(fontStyle: FontStyle.italic, fontSize: 12),
                              ),
                              style: TextStyle(color: _themeProvider.mainText, fontSize: 16),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () {
                    _findPreviousText = _findController.text;
                    _findAll();
                    _findFocus.unfocus();
                  },
                ),
                if (_findFirstSubmitted)
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.keyboard_arrow_up),
                        onPressed: () {
                          _findNext(forward: false);
                          _findFocus.unfocus();
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.keyboard_arrow_down),
                        onPressed: () {
                          _findNext(forward: true);
                          _findFocus.unfocus();
                        },
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      color: _themeProvider.currentTheme == AppTheme.light ? Colors.white : _themeProvider.secondBackground,
      height: 38,
      child: GestureDetector(
        onLongPress: () => openUrlDialog(),
        onPanEnd: _settingsProvider.useTabsHideFeature && _settingsProvider.useTabsFullBrowser
            ? (DragEndDetails details) async {
                _webViewProvider.toggleHideTabs();
                if (await Prefs().getReminderAboutHideTabFeature() == false) {
                  Prefs().setReminderAboutHideTabFeature(true);
                  return showWebviewDialog<void>(
                    context: context,
                    barrierDismissible: false,
                    builder: (BuildContext context) {
                      return const TabsHideReminderDialog();
                    },
                  );
                }
              }
            : null,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 70,
              child: Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      splashColor: Colors.blueGrey,
                      child: const SizedBox(width: 35, child: Icon(Icons.arrow_back_ios_outlined, size: 20)),
                      onTap: () async {
                        _tryGoBack();
                      },
                    ),
                  ),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      splashColor: Colors.blueGrey,
                      child: const SizedBox(width: 35, child: Icon(Icons.arrow_forward_ios_outlined, size: 20)),
                      onTap: () async {
                        _tryGoForward();
                      },
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: !_webViewProvider.webViewSplitActive ? 8 : 13),
                child: Showcase(
                  key: _showCaseCloseButton,
                  title: 'Options menu',
                  description:
                      '\nLong press the bottom bar of the quick browser to open a '
                      'menu with additional options, including faction attack assists calls!\n\n'
                      'Swipe down/up to hide or show your tab bar!',
                  targetPadding: const EdgeInsets.only(top: 8),
                  disableMovingAnimation: true,
                  textColor: _themeProvider.mainText,
                  tooltipBackgroundColor: _themeProvider.secondBackground,
                  descTextStyle: const TextStyle(fontSize: 13),
                  tooltipPadding: const EdgeInsets.all(20),
                  child: GestureDetector(
                    child: Container(
                      color: Colors.transparent, // Background to extend the buttons detection area
                      child: Column(
                        children: [
                          if (!_webViewProvider.webViewSplitActive)
                            Column(
                              children: [
                                Text(
                                  "CLOSE",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: _themeProvider.mainText,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 10,
                                  ),
                                ),
                                SizedBox(
                                  width: 15,
                                  child: Divider(height: 3, thickness: 1, color: _themeProvider.mainText),
                                ),
                              ],
                            ),
                          if ((_currentUrl.contains("www.torn.com/loader.php?sid=attack&user2ID=") ||
                                  _currentUrl.contains("www.torn.com/page.php?sid=attack&user2ID=") ||
                                  _currentUrl.contains("www.torn.com/loader2.php?sid=getInAttack&user2ID=")) &&
                              UserHelper.factionId != 0)
                            Text(
                              "ASSIST",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.red,
                                fontSize: !_webViewProvider.webViewSplitActive ? 7 : 12,
                              ),
                            )
                          else
                            Text(
                              "OPTIONS",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _themeProvider.mainText,
                                fontSize: !_webViewProvider.webViewSplitActive ? 7 : 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                    onTap: () {
                      if (_webViewProvider.webViewSplitActive) {
                        openUrlDialog();
                        return;
                      }

                      if (_exitBrowserToApp()) _checkIfTargetsAttackedAndRevertChaining();
                    },
                  ),
                ),
              ),
            ),
            if (_isChainingBrowser)
              Row(children: _chainingActionButtons())
            else
              SizedBox(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (!_settingsProvider.removeTravelQuickReturnButton) _travelHomeIcon(),
                    _crimesMenuIcon(),
                    _cityMenuIcon(),
                    _quickItemsMenuIcon(),
                    _vaultsPopUpIcon(),
                    _tradesMenuIcon(),
                    _bazaarFillIcon(),
                    _vaultOptionsIcon(),
                    if (_chatIconShown) _hideChatIcon() else const SizedBox.shrink(),
                    _reloadIcon(),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Column mainWebViewColumn() {
    return Column(
      children: [
        if (_settingsProvider.loadBarBrowser)
          SizedBox(
            height: 2,
            child: ValueListenableBuilder<double>(
              valueListenable: _animatedProgress,
              builder: (_, progress, _) => progress < 1.0
                  ? LinearProgressIndicator(
                      value: progress,
                      backgroundColor: Colors.black,
                      valueColor: AlwaysStoppedAnimation<Color?>(Colors.deepOrange[300]),
                    )
                  : Container(height: 2),
            ),
          )
        else
          const SizedBox.shrink(),
        // ### WIDGETS

        // Profile attack
        Visibility(
          visible: !_fullScreenAndWidgetHide(),
          child: Column(
            children: [
              _profileAttackWidget,
              if (_isChainingBrowser)
                ExpandablePanel(
                  theme: const ExpandableThemeData(hasIcon: false, tapBodyToCollapse: false, tapHeaderToExpand: false),
                  collapsed: const SizedBox.shrink(),
                  controller: _chainWidgetController,
                  header: const SizedBox.shrink(),
                  expanded: ChainWidget(key: _chainWidgetKey, alwaysDarkBackground: true),
                ),
              // Crimes widget. NOTE: this one will open at the bottom if
              // appBar is at the bottom, so it's duplicated below the actual
              // webView widget
              if (_settingsProvider.appBarTop)
                ExpandablePanel(
                  theme: const ExpandableThemeData(hasIcon: false, tapBodyToCollapse: false, tapHeaderToExpand: false),
                  collapsed: const SizedBox.shrink(),
                  controller: _crimesController,
                  header: const SizedBox.shrink(),
                  expanded: _crimesActive ? CrimesWidget(controller: webViewController) : const SizedBox.shrink(),
                )
              else
                const SizedBox.shrink(),
              ExpandablePanel(
                theme: const ExpandableThemeData(hasIcon: false, tapBodyToCollapse: false, tapHeaderToExpand: false),
                collapsed: const SizedBox.shrink(),
                controller: _ocNnbController,
                header: const SizedBox.shrink(),
                expanded: _ocNnbTriggered ? FactionCrimesWidget(source: _ocSource) : const SizedBox.shrink(),
              ),
              // Quick items widget. NOTE: this one will open at the bottom if
              // appBar is at the bottom, so it's duplicated below the actual
              // webView widget
              if (_settingsProvider.appBarTop)
                ExpandablePanel(
                  theme: const ExpandableThemeData(hasIcon: false, tapBodyToCollapse: false, tapHeaderToExpand: false),
                  collapsed: const SizedBox.shrink(),
                  controller: _quickItemsController,
                  header: const SizedBox.shrink(),
                  expanded: _quickItemsActive && _settingsProvider.quickItemsEnabled
                      ? QuickItemsWidget(inAppWebViewController: webViewController, faction: false)
                      : const SizedBox.shrink(),
                )
              else
                const SizedBox.shrink(),
              if (_settingsProvider.appBarTop)
                ExpandablePanel(
                  theme: const ExpandableThemeData(hasIcon: false, tapBodyToCollapse: false, tapHeaderToExpand: false),
                  collapsed: const SizedBox.shrink(),
                  controller: _quickItemsFactionController,
                  header: const SizedBox.shrink(),
                  expanded: _quickItemsFactionActive && _settingsProvider.quickItemsFactionEnabled
                      ? QuickItemsWidget(inAppWebViewController: webViewController, faction: true)
                      : const SizedBox.shrink(),
                )
              else
                const SizedBox.shrink(),
              // Gym widget
              _gymExpandable,
              // Trades widget
              _tradesExpandable,
              // Vault widget
              _vaultExpandable,
              // City widget
              _cityExpandable,
              // Jail widget
              _jailExpandable,
              // Bounties widget
              _bountiesExpandable,
            ],
          ),
        ),

        // ### ACTUAL WEBVIEW
        Expanded(child: _mainWebViewStack()),

        // ### Widgets that go at the bottom if we have changes appbar to bottom
        Visibility(
          visible: !_fullScreenAndWidgetHide(),
          child: Column(
            children: [
              if (!_settingsProvider.appBarTop)
                ExpandablePanel(
                  theme: const ExpandableThemeData(hasIcon: false, tapBodyToCollapse: false, tapHeaderToExpand: false),
                  collapsed: const SizedBox.shrink(),
                  controller: _crimesController,
                  header: const SizedBox.shrink(),
                  expanded: _crimesActive ? CrimesWidget(controller: webViewController) : const SizedBox.shrink(),
                )
              else
                const SizedBox.shrink(),
              if (!_settingsProvider.appBarTop)
                ExpandablePanel(
                  theme: const ExpandableThemeData(hasIcon: false, tapBodyToCollapse: false, tapHeaderToExpand: false),
                  collapsed: const SizedBox.shrink(),
                  controller: _quickItemsController,
                  header: const SizedBox.shrink(),
                  expanded: _quickItemsActive && _settingsProvider.quickItemsEnabled
                      ? QuickItemsWidget(inAppWebViewController: webViewController, faction: false)
                      : const SizedBox.shrink(),
                )
              else
                const SizedBox.shrink(),
              if (!_settingsProvider.appBarTop)
                ExpandablePanel(
                  theme: const ExpandableThemeData(hasIcon: false, tapBodyToCollapse: false, tapHeaderToExpand: false),
                  collapsed: const SizedBox.shrink(),
                  controller: _quickItemsFactionController,
                  header: const SizedBox.shrink(),
                  expanded: _quickItemsFactionActive && _settingsProvider.quickItemsFactionEnabled
                      ? QuickItemsWidget(inAppWebViewController: webViewController, faction: true)
                      : const SizedBox.shrink(),
                )
              else
                const SizedBox.shrink(),
              // Terminal
              WebviewTerminal(
                webviewKey: widget.key,
                terminalProvider: _terminalProvider,
                webViewController: webViewController,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Stack _mainWebViewStack() {
    return Stack(
      key: _webViewAreaKey,
      children: [
        InAppWebView(
          windowId: _windowId,
          initialUrlRequest: _initialUrl,
          // Android cold-start: register handlers + initial-URL document-start scripts before the
          // first load, so the native registration race can't drop them (null elsewhere)
          initialUserScripts: _initialUserScripts,
          pullToRefreshController: _pullToRefreshController,
          findInteractionController: _findInteractionController,
          webViewEnvironment: _webViewProvider.webViewEnvironment, // Only assigned in Windows
          initialSettings: _initialWebViewSettings,
          // EVENTS
          onWebViewCreated: (c) async {
            webViewController = c;
            _webViewProvider.reportWebViewCreated();

            // #2843 watchdog: creation succeeded
            _webViewCreatedFired = true;
            _webViewCreatedWatchdog?.cancel();
            final createdTab = _webViewProvider.getTabByUid(_tabUid);
            if ((createdTab?.webviewCreationRetries ?? 0) > 0) {
              logToUser(
                "✅ Webview recovered after ${createdTab!.webviewCreationRetries} rebuilds (ref: #2843)",
                duration: 6,
                backgroundcolor: Colors.green.shade700,
                borderColor: Colors.green.shade900,
              );
            }
            createdTab?.webviewCreationRetries = 0;

            _travelHandler = ForeignStocksWebviewHandler(
              webViewController: webViewController,
              onTravelStatusChanged: (isAbroad) {
                if (mounted) {
                  setState(() {
                    _travelAbroad = isAbroad;
                  });
                }
              },
              settingsProvider: _settingsProvider,
            );

            // Clear cache (except for cookies) for each new session
            if (!_settingsProvider.webviewCacheEnabled && !Platform.isWindows) {
              await InAppWebViewController.clearAllCache();
            }

            // On Android/iOS the handler bundle was already registered race-free via initialUserScripts
            // (before the first load), so mark it done and let _ensureHandlersInjected no-op here
            if ((Platform.isAndroid || Platform.isIOS) &&
                _windowId == null &&
                (_initialUserScripts?.isNotEmpty ?? false)) {
              _handlersInjected = true;
              _registeredScriptGroups.addAll(_initialScriptGroups);
            }

            // Userscripts initial load
            if (Platform.isAndroid || ((Platform.isIOS || Platform.isWindows) && _windowId == null)) {
              await _ensureHandlersInjected();

              UnmodifiableListView<UserScript> scriptsToAdd = _userScriptsProvider.getCondSources(
                url: _initialUrl!.url.toString(),
                pdaApiKey: UserHelper.apiKey,
                time: UserScriptTime.start,
              );
              await _addUserScriptsAvoidDuplicates(scriptsToAdd);
              unawaited(_cityPdaMap.syncEarlyHide());
            } else if (Platform.isIOS && _windowId != null) {
              _terminalProvider.addInstruction(
                widget.key,
                "TORN PDA NOTE: iOS does not support user scripts injection in new windows (like this one), but only in "
                "full webviews. If you are trying to run a script, close this tab and open a new one from scratch.",
              );
            } else if (Platform.isWindows && _windowId != null) {
              _terminalProvider.addInstruction(
                widget.key,
                "TORN PDA NOTE: Windows does not support user scripts injection in new windows (like this one), but only in "
                "full webviews. If you are trying to run a script, close this tab and open a new one from scratch.",
              );
            }

            // ### HANDLERS ###

            WebviewHandlers.addTabStateHandler(
              webview: webViewController!,
              webViewProvider: _webViewProvider,
              tabUid: _tabUid,
            );

            WebviewHandlers.addTornPDACheckHandler(webview: webViewController!);

            // Copy to clipboard from the log doesn't work so we use a handler from JS fired from Torn
            WebviewHandlers.addCopyToClipboardHandler(webview: webViewController!);

            WebviewHandlers.addPageReloadHandler(webview: webViewController!);

            WebviewHandlers.addCityShopPurchaseHandler(webview: webViewController!);

            WebviewHandlers.addCityMapHandler(webview: webViewController!, onAction: _cityPdaMap.onPageAction);

            WebviewHandlers.addThemeChangeHandler(
              webview: webViewController!,
              setStateCallback: setState,
              themeProvider: _themeProvider,
              settingsProvider: _settingsProvider,
            );

            WebviewHandlers.addNotificationHandlers(
              webview: webViewController!,
              notificationsPlugin: FlutterLocalNotificationsPlugin(),
              assessNotificationPermissions: _assessNotificationPermissions,
            );

            addNotificationListHandlers(
              webview: webViewController!,
              notificationsPlugin: FlutterLocalNotificationsPlugin(),
            );

            addLiveUpdateHandlers(webview: webViewController!);

            WebviewHandlers.addLoadoutChangeHandler(webview: webViewController!);

            WebviewHandlers.addScriptApiHandlers(webview: webViewController!);

            WebviewHandlers.addTornChatCacheTrimHandler(webview: webViewController!, webViewProvider: _webViewProvider);

            WebviewHandlers.addChatProfileIconHandler(
              webview: webViewController!,
              onClick: (userId) => handleChatProfileIcon(
                userId,
                choice: pdaChat().prefs.profileIcon,
                usable: pdaChat().session.usable,
                connected: pdaChat().controller.ready && pdaChat().controller.connection == ChatConnection.connected,
                open: pdaChat().windows.openQuickWindow,
              ),
            );

            WebviewHandlers.addChainWebHandler(webview: webViewController!, onScreen: () => _chainWebOnScreen);

            WebviewHandlers.addLocalStorageMeasuredHandler(webview: webViewController!, webViewProvider: _webViewProvider);

            WebviewHandlers.addToastHandler(webview: webViewController!);

            WebviewHandlers.addLaunchIntentHandler(webview: webViewController!);

            WebviewHandlers.addExitFullScreenHandler(
              webview: webViewController!,
              exitFullScreenCallback: _exitFullScreenFromJS,
            );

            WebviewHandlers.addShareFileHandler(webview: webViewController!, context: context);

            WebviewHandlers.addQuickItemPickerHandler(
              webview: webViewController!,
              quickItemsProvider: context.read<QuickItemsProvider>(),
              settingsProvider: context.read<SettingsProvider>(),
            );

            publishTabState();
          },
          shouldOverrideUrlLoading: (c, action) async {
            final incomingUrl = action.request.url.toString();

            // Handle external schemes
            if (!incomingUrl.startsWith("http:") &&
                !incomingUrl.startsWith("https:") &&
                !incomingUrl.startsWith("tornpda:")) {
              try {
                await launchUrl(Uri.parse(incomingUrl), mode: LaunchMode.externalApplication);
              } catch (e) {
                log("Error launching intent: $e");

                // Extract the scheme from the URI
                String errorMessage = "Cannot find a compatible app for this link!";
                String scheme = Uri.parse(incomingUrl).scheme;

                if (scheme.isNotEmpty) {
                  errorMessage = "Cannot find a compatible app for link $scheme:";
                }

                BotToast.showText(
                  text: errorMessage,
                  textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                  contentColor: Colors.orange,
                  duration: const Duration(seconds: 4),
                  contentPadding: const EdgeInsets.all(10),
                  clickClose: true,
                );
              }
              return NavigationActionPolicy.CANCEL;
            }

            // Android ignores the answer for iframes
            if (Platform.isAndroid && !action.isForMainFrame) return NavigationActionPolicy.ALLOW;

            if (_settingsProvider.hitInMiniProfileOpensNewTab) {
              if (await _hitShouldOpenNewTab(c, action)) {
                return NavigationActionPolicy.CANCEL;
              }
            }

            // On Android, if we are in the trade page and the user received an update via
            // window.location.reload(), we need to reload the page manually
            // It comes as a standard request (which contains the same URL as the current one)
            if (Platform.isAndroid &&
                action.request.url.toString() == _currentUrl &&
                action.request.url.toString().contains("trade.php") &&
                action.request.url.toString().contains("step=view")) {
              _reload();
            }

            // If a tab is fully locked, cancel navigation
            // Note: the mini profiles consideration (above) should come first
            final lockedTabCancels = lockedTabShouldCancelsNavigation(action.request.url);
            if (lockedTabCancels) return NavigationActionPolicy.CANCEL;

            if (Platform.isAndroid || ((Platform.isIOS || Platform.isWindows) && _windowId == null)) {
              // Userscripts load before webpage begins loading
              await _ensureHandlersInjected();

              if (action.isForMainFrame && incomingUrl.startsWith("http") && !incomingUrl.endsWith(".user.js")) {
                await _removeStaleUserScripts(incomingUrl);
              }

              UnmodifiableListView<UserScript> scriptsToAdd = _userScriptsProvider.getCondSources(
                url: incomingUrl,
                pdaApiKey: UserHelper.apiKey,
                time: UserScriptTime.start,
              );
              await _addUserScriptsAvoidDuplicates(scriptsToAdd);
              if (action.isForMainFrame && incomingUrl.contains('city.php')) await _cityPdaMap.syncEarlyHide();

              // DEBUG
              if (_debugScriptsInjection) {
                final addList = [];
                for (final s in scriptsToAdd) {
                  addList.add(s.groupName);
                }
                log("Added normal scripts in shouldOverride: $addList");
              }
            }

            if (incomingUrl.contains("http://")) {
              _loadUrl(incomingUrl.replaceAll("http:", "https:"));
              // Only the https copy should load
              if (incomingUrl.startsWith("http://")) return NavigationActionPolicy.CANCEL;
              return NavigationActionPolicy.ALLOW;
            }

            // Profiles images in Torn (also used in the forums) come with a ?v= parameter at the end which makes
            // the WKWebview download the image instantly (or load a null page if downloads are disabled). So we
            // just get rid of the ?v= parameter and load it again without it
            if (incomingUrl.contains("profileimages.torn.com")) {
              final correctedUrl = incomingUrl.replaceAll(RegExp(r'\?v=\d+'), '');
              if (incomingUrl != correctedUrl) {
                // The incomingUrl contains the ?v= part, so we cancel the navigation.
                _loadUrl(correctedUrl);
                return NavigationActionPolicy.CANCEL;
              } else {
                // The incomingUrl does not contain the ?v= part (probably as we reloaded it), so we allow it.
                return NavigationActionPolicy.ALLOW;
              }
            }

            // Check for content-type header to prevent loading of non-JS files.
            // Add anyway if there's no header, as it's probably a userscript.
            if (_interceptUserScriptUrl(incomingUrl)) {
              _closeAdoptedWindowNeverLoaded();
              return NavigationActionPolicy.CANCEL;
            }

            return NavigationActionPolicy.ALLOW;
          },
          onCreateWindow: (c, request) async {
            if (!mounted) return true;
            final Uri? requestedUri = request.request.url;
            // A window opened without a URL would otherwise become the literal string "null"
            final String url = requestedUri == null
                ? "about:blank"
                : requestedUri.toString().replaceAll("http:", "https:");

            // On Android, userscript URLs can sometimes be detected here
            if (url.endsWith(".user.js")) {
              _interceptUserScriptUrl(url);
              return false;
            }

            // If we are not using tabs in the current browser, just load the URL (otherwise, if we try
            // to open a window, a new tab is created but we can't see it and looks like a glitch)
            if (!_settingsProvider.useTabsFullBrowser) {
              _loadUrl(url);
            } else {
              // Android guesses URL, so adopt window
              final int? windowId = Platform.isAndroid || requestedUri == null ? request.windowId : null;
              if (requestedUri == null) _recordBrowserFailure("window_without_url", "adopted");

              _openNewTabFromWindowRequest(windowId == null ? url : _blankUrl, windowId);
              return true;
            }
            return true;
          },
          onCloseWindow: (controller) async {
            // This wait is probably for login popups (e.g. Google), which can end on a Torn page
            if (_visitedOtherSite || !isTornHost(_latestUrl?.host)) {
              await Future.delayed(const Duration(seconds: 2));
            }
            _removeThisTab();
          },
          onLoadStart: (c, uri) async {
            _loadGen++;
            log("🌐 onLoadStart: $uri", name: "WEBVIEW FULL");
            if (_markInitialLoadStarted()) return;
            _loadStartedAt = DateTime.now();
            _loadStopTime = null;

            // Ignore the parking placeholder; a real page taking over unparks the tab
            if (_isParkingBlank(uri)) return;
            if (_isParked && uri != null) _isParked = false;
            _setLatestUrl(uri);
            _recovery?.onLoadStart();

            _heightExtendInjected = false;

            // FALLBACK: Always try to force update if reportTabLoadUrl wasn't called recently
            if (uri != null) {
              final now = DateTime.now();
              final lastCallAgo = _lastReportTabLoadUrlTime != null
                  ? now.difference(_lastReportTabLoadUrlTime!).inSeconds
                  : 999;

              if (lastCallAgo > 0.5) {
                // If reportTabLoadUrl wasn't called in the last 0.5 seconds
                _reportUrlVisit(uri, bypassThrottle: true);
              }
            }

            //_loadTimeMill = DateTime.now().millisecondsSinceEpoch;

            _webViewProvider.updateLastTabUse();
            publishTabState();

            _webViewProvider.verticalMenuClose();
            if (!mounted) return;

            // Reset animated progress for new page load
            setState(() {
              _animatedProgress.value = 0;
            });

            if (Platform.isAndroid) {
              _revertTransparentBackground();
            }

            // Re-register scripts when they were wiped (browser close, renderer crash) and the
            // reload doesn't trigger shouldOverrideUrlLoading
            //
            // We also inject whatever is missing right now. Whatever this one misses
            // is caught again in onLoadStop
            if (!_handlersInjected &&
                uri != null &&
                (Platform.isAndroid || ((Platform.isIOS || Platform.isWindows) && _windowId == null))) {
              try {
                await _ensureHandlersInjected();
                await _addUserScriptsAvoidDuplicates(
                  _userScriptsProvider.getCondSources(
                    url: uri.toString(),
                    pdaApiKey: UserHelper.apiKey,
                    time: UserScriptTime.start,
                  ),
                );
                if (!mounted) return;
                await _injectMissingDocumentStartScripts(c, uri.toString(), at: "loadStart");
              } catch (e) {
                log("⚠️ onLoadStart script registration error: $e", name: "WEBVIEW FULL");
              }
            }

            try {
              _currentUrl = uri.toString();

              // A reload hides Torn's map again
              if (_currentUrl.contains('city.php') && _cityPdaMap.hidesEarly) _cityTriggered = false;

              hideChatOnLoad();

              // Only the old loader check needs it
              final document = _currentUrl.contains("loader.php") ? parse(await webViewController!.getHtml()) : null;
              _assessGeneral(document);

              assessGymAndHuntingEnergyWarning(uri.toString());
              assessTravelAgencyEnergyNerveLifeWarning(uri.toString());
            } catch (e) {
              // Prevents issue if webView is closed too soon, in between the 'mounted' check and the rest of
              // the checks performed in this method
            }

            // Needs to be done as early as possible, but iOS does not like onLoadStart for this script
            if (Platform.isAndroid) {
              evaluateGreasyForMockVM(uri, c);
            }
          },
          onProgressChanged: (c, progress) async {
            if (!mounted) return;
            if (_isParked) return;

            // Check for URL changes during progress
            if (progress > 10) {
              // Wait for some progress to avoid initial load noise
              final currentUri = _latestUrl;
              if (currentUri != null && !_isParkingBlank(currentUri) && _lastReportedUrl != currentUri.toString()) {
                log(
                  "🔄 onProgressChanged URL change detected: $_lastReportedUrl -> ${currentUri.toString()}",
                  name: "WEBVIEW FULL",
                );
                _currentUrl = currentUri.toString();
                _heightExtendInjected = false;
                _reportUrlVisit(currentUri);
              }
            }

            try {
              _removeTravelAirplaneIfEnabled();

              hideChatOnLoad();

              if (mounted) {
                _progress = progress / 100;
                _animateProgressTo(_progress);
              }

              if (progress > 75 && !Platform.isWindows) {
                if (_pullRefreshing) {
                  _pullRefreshing = false;
                  _pullToRefreshController!.endRefreshing();
                }

                // onProgressChanged gets called before onLoadStart, so it works
                // both to add or remove widgets. It is much faster.
                _assessSectionsWithWidgets();
                // We reset here the triggers for the sections that are called every
                // time so that they can be called again
                _resetSectionsWithWidgets();

                await _maybeEnsureMinHeight(c);
              }
            } catch (e) {
              // Prevents issue if webView is closed too soon, in between the 'mounted' check and the rest of
              // the checks performed in this method
            }
          },
          onScrollChanged: (c, x, y) {
            // Android only: iOS reports these divided by contentScaleFactor, while getScrollX/Y
            // and scrollTo use raw points
            if (!Platform.isAndroid) return;
            if (_isParked) return;
            // A pending restore means this is the load resetting to 0; keep the saved target
            if (_scrollAfterLoad) return;
            _scrollX = x;
            _scrollY = y;
          },
          onLoadStop: (c, uri) async {
            log("🏁 onLoadStop: $uri", name: 'WEBVIEW FULL');
            _markInitialLoadStarted();
            if (!mounted) return;
            _setReloadInProgress(false);
            if (_isParkingBlank(uri)) return;
            final int gen = _loadGen;
            if (_webViewProvider.tornPageRefreshRC && isTornHost(uri?.host) && ChatEngine.pageLoadJS.isNotEmpty) {
              c.evaluateJavascript(source: ChatEngine.pageLoadJS);
            }
            if (isTornHost(uri?.host)) _nativeUser.refreshPushAfterTwoFA().ignore();
            _loadStopTime = DateTime.now();
            if (_webViewProvider.isTabUidVisible(_tabUid)) _webViewProvider.scheduleBlankCheck();
            _recovery?.onLoadStopBegin();
            if (_isParked && uri != null) _isParked = false;

            // Consumed here: clearing it further down (past several awaits that throw) could
            // leave it armed forever, and that now also freezes scroll tracking
            final bool restoreScrollNow = _scrollAfterLoad;
            _scrollAfterLoad = false;

            if (_settingsProvider.browserCenterEditingTextField &&
                // We also need to allow this from the Firebase Remote Config just
                // in case it interferes with other HTML elements
                _settingsProvider.browserCenterEditingTextFieldRemoteConfigAllowed) {
              c.evaluateJavascript(
                source: '''
                    if (!window.__pdaFocusinAdded) { window.__pdaFocusinAdded = true;
                    window.addEventListener('focusin', (event) => {
                      const target = event.target;

                      // Check if the target is an <input> element
                      const isInput = target.tagName === 'INPUT';

                      // Avoid checkboxes (e.g.: when selecting messages)
                      // getAttribute('class') is SVG-safe (className is SVGAnimatedString on SVG)
                      const isCheckbox = (target.getAttribute('class') || '').includes('checkbox');

                      const shouldScroll = isInput && !isCheckbox;

                      if (shouldScroll) {
                        setTimeout(() => {
                          target.scrollIntoView({ behavior: 'smooth', block: 'center' });
                        }, 300);
                      }
                    });
                    }
                  ''',
              );
            }

            if (_chainWebAllowed) {
              c.evaluateJavascript(
                source: chainWebInject(_webViewProvider.isTabUidOnScreen(_tabUid)),
              );
            }

            _maybeEnsureMinHeight(c).ignore();

            _firstLoadCompleted = true;

            // Ensure that transparent background is set to false after first load
            // In iOS we do it after load stop, otherwise a white flash is trigger in any case
            if (Platform.isIOS) {
              _revertTransparentBackground();
            }

            // iOS will start a download when we browser to an image with 'open image in new tab'
            // To prevent this from happening, in those cases we will open a new webview with useOnDownloadRequest
            // disabled, only to re-enable it later when we have loaded the new tab
            if (Platform.isIOS && !widget.allowDownloads) {
              _revertDownloads();
            }

            try {
              _currentUrl = uri.toString();

              // Needs to be done as early as possible, but iOS does not like onLoadStart for this script
              if (Platform.isIOS) {
                evaluateGreasyForMockVM(uri, c);
              }

              // Userscripts remove those no longer necessary
              List<String> scriptsToRemove = const [];
              if (Platform.isAndroid || ((Platform.isIOS || Platform.isWindows) && _windowId == null)) {
                scriptsToRemove = await _removeStaleUserScripts(uri.toString());
              }

              // DEBUG
              if (_debugScriptsInjection) {
                log("Removed scripts in loadStop: $scriptsToRemove");
              }

              // Userscripts add those that inject at the end
              UnmodifiableListView<UserScript> scriptsToAdd = _userScriptsProvider.getCondSources(
                url: uri.toString(),
                pdaApiKey: UserHelper.apiKey,
                time: UserScriptTime.end,
              );

              // Guarantee the handler bundle and this page's document-start scripts
              // are present whenever the page runs any userscript (start or end)
              // The page runs our calls in order
              _injectMissingDocumentStartScripts(
                c,
                uri.toString(),
                isCurrent: () => mounted && gen == _loadGen,
                afterRecovery: () => Future.wait(
                  scriptsToAdd.map(
                    (script) => webViewController!.evaluateJavascript(
                      source: oncePerDocument(script.groupName, script.source),
                    ),
                  ),
                ),
              ).ignore();

              // We need to inject directly, otherwise these scripts will only load in the next page visit
              // Guard once-per-document so hash navigation (which re-fire onLoadStop) don't re-run END scripts
              // Sent together, they still run in order
              Future.wait(
                scriptsToAdd.map(
                  (script) => webViewController!.evaluateJavascript(
                    source: oncePerDocument(script.groupName, script.source, guard: '!window.__pdaMiss'),
                  ),
                ),
              ).ignore();

              // DEBUG
              if (_debugScriptsInjection) {
                final addList = [];
                for (final s in scriptsToAdd) {
                  addList.add(s.groupName);
                }
                log("Added scripts in shouldOverride: $addList");
              }

              hideChatOnLoad();
              _highlightChat();
              _foldFactionDescriptionIfEnabled();

              // If we are using pull-to-refresh in a short page (that does not scroll), add a bit of body
              // height so that the pull-to-refresh triggers properly
              if (_settingsProvider.browserRefreshMethod != BrowserRefreshSetting.icon) {
                _addExtraHeightForPullToRefresh();
              }

              final html = await webViewController!.getHtml();
              final document = parse(html);

              // Force to show title
              if (!_isChainingBrowser) {
                _pageTitle = await _getPageTitle(document, showTitle: true);
              }

              if (widget.useTabs) {
                // Report title will only be used from onLoadStop, since onResourceLoad might trigger
                // it too early (before it has changed)
                _reportPageTitle();
              }

              _travelHandler?.assessTravel(document);
              _assessGeneral(document);

              // This is used in case the user presses reload. We need to wait for the page
              // load to be finished in order to scroll
              // A recovery error page keeps the rebuild target for the retry that loads
              final bool recoveryErrorPage = _recovery?.waitingRetry ?? false;
              if (restoreScrollNow &&
                  !recoveryErrorPage &&
                  (_settingsProvider.restoreScrollAfterReload || _restoreScrollAfterRebuild)) {
                _restoreScrollAfterRebuild = false;
                webViewController!.scrollTo(x: _scrollX ?? 0, y: _scrollY ?? 0);
              }

              _recovery?.onLoadStopEnd();

              // If we have a disposed rotation, we scroll to the last position
              if (_foundDisposedRotation) {
                _foundDisposedRotation = false;
                Future.delayed(const Duration(milliseconds: 500)).then((_) {
                  if (mounted) {
                    webViewController!.scrollTo(x: _disposedScrollX, y: _disposedScrollY);
                  }
                });
              }

              if (_settingsProvider.restoreSessionCookie) {
                if (_currentUrl.contains("torn.com")) {
                  Cookie? session = await cm.getCookie(url: WebUri("https://www.torn.com"), name: "PHPSESSID");
                  if (session != null) {
                    Prefs().setWebViewSessionCookie(session.value);
                  }
                }
              }

              if (_webViewProvider.pendingThemeSync.isNotEmpty && _settingsProvider.syncTornWebTheme) {
                if (_currentUrl.contains("www.torn.com")) {
                  if (_webViewProvider.pendingThemeSync == "light") {
                    _requestTornThemeChange(dark: false);
                  } else {
                    _requestTornThemeChange(dark: true);
                  }
                  _webViewProvider.pendingThemeSync = "";
                }
              }

              assessErrorCases(document: document);

              if (uri != null) {
                // Fallback to align tab history with the final URL once the page finishes loading
                final tab = _webViewProvider.getTabFromKey(widget.key);
                if (tab?.currentUrl != uri.toString()) {
                  _reportUrlVisit(uri, bypassThrottle: true);
                }
              }
            } catch (e) {
              // Prevents issue if webView is closed too soon, in between the 'mounted' check and the rest of
              // the checks performed in this method
            }

            publishTabState();

            // Re-grant focus after navigation / back-forward
            await _restoreNativeWebViewFocus();

            //log("Stop @ ${DateTime.now().millisecondsSinceEpoch - _loadTimeMill} ms");
          },
          onUpdateVisitedHistory: (c, uri, androidReload) async {
            if (!mounted) return;
            if (_isParkingBlank(uri)) return;
            if (_isParked && uri != null) _isParked = false;
            _setLatestUrl(uri);

            if (_quickItemsActive && uri != null && !isPersonalQuickItemsPage(uri.toString())) {
              setState(() {
                _quickItemsController.expanded = false;
                _quickItemsActive = false;
                _quickItemsTriggered = false;
              });
            }

            final sameUrl = uri?.toString() == _currentUrl;
            if (!sameUrl) {
              _heightExtendInjected = false;
            }

            await _maybeEnsureMinHeight(c);
            _reportUrlVisit(uri);
            _assessOCnnb(uri.toString()); // Using a more direct call for OCnnb
            return;
          },
          onLoadResource: (c, resource) async {
            if (!mounted) return;

            try {
              /// TRADES
              /// We are calling trades from here because onLoadStop does not
              /// work inside of Trades for iOS. Also, both in Android and iOS
              /// we need to catch deletions.
              // Two possible scenarios.
              // 1. Upon first call, "trade.php" might not always be in the resource. To avoid this,
              //    we check for url once, limiting it to TradesTriggered
              // 2. For the rest of the cases (updates, additions), we use the resource
              if (resource.url.toString().contains("trade.php") ||
                  (_currentUrl.contains("trade.php") && !_tradesTriggered)) {
                // We only allow this to trigger once, otherwise it wants to load dozens of times and causes
                // the webView to freeze for a bit
                if (_tradesOnResourceTriggerTime != null &&
                    DateTime.now().difference(_tradesOnResourceTriggerTime!).inSeconds < 2) {
                  return;
                }
                _tradesOnResourceTriggerTime = DateTime.now();

                _tradesTriggered = true;
                final html = await webViewController!.getHtml();
                final document = parse(html);
                final pageTitle = (await _getPageTitle(document))!.toLowerCase();
                if (Platform.isIOS) {
                  // iOS needs this check because the full trade URL won't trigger in onLoadStop
                  _currentUrl = (await webViewController!.getUrl()).toString();
                }
                _assessTrades(document, pageTitle);
              }

              // Properties (vault) for initialization and live transactions
              if (resource.url.toString().contains("properties.php") ||
                  (_currentUrl.contains("properties.php") && !_vaultTriggered)) {
                // We only allow this to trigger once, otherwise it wants to load dozens of times and causes
                // the webView to freeze for a bit
                if (_vaultOnResourceTriggerTime != null &&
                    DateTime.now().difference(_vaultOnResourceTriggerTime!).inSeconds < 2) {
                  return;
                }
                _vaultOnResourceTriggerTime = DateTime.now();

                if (!_vaultTriggered) {
                  final html = await webViewController!.getHtml();
                  final document = parse(html);
                  final pageTitle = (await _getPageTitle(document))!.toLowerCase();
                  _assessVault(doc: document, pageTitle: pageTitle);
                } else {
                  // If it's triggered, it's because we are inside and we performed an operation
                  // (deposit or withdrawal). In this case, we need to give a couple of seconds
                  // so that the new html elements appear and we can analyze them
                  Future.delayed(const Duration(seconds: 2)).then((value) async {
                    // Reset _vaultTriggered so that we can call _assessVault() again
                    _reassessVault();
                  });
                }
              }

              // Jail for initialization and live transactions
              if (resource.url.toString().contains("jailview.php")) {
                // Trigger once
                if (_jailOnResourceTriggerTime != null &&
                    DateTime.now().difference(_jailOnResourceTriggerTime!).inMilliseconds < 500) {
                  return;
                }
                _jailOnResourceTriggerTime = DateTime.now();

                // iOS needs URL report in jail pages
                if (Platform.isIOS) {
                  final uri = await webViewController!.getUrl();
                  _reportUrlVisit(uri);
                }

                final html = await webViewController!.getHtml();
                dom.Document document = parse(html);

                late List<dom.Element> query;
                for (var i = 0; i < 2; i++) {
                  if (!mounted) break;
                  query = document.querySelectorAll(".users-list > li");
                  if (query.isNotEmpty) {
                    break;
                  } else {
                    await Future.delayed(const Duration(seconds: 1));
                    if (!mounted) break;
                    final updatedHtml = await webViewController!.getHtml();
                    document = parse(updatedHtml);
                  }
                }
                if (query.isNotEmpty) {
                  _assessJail(document);
                }
              }

              // Bounties for initialization and live transactions
              if (resource.url.toString().contains("bounties.php")) {
                // Trigger once
                if (_bountiesOnResourceTriggerTime != null &&
                    DateTime.now().difference(_bountiesOnResourceTriggerTime!).inMilliseconds < 500) {
                  return;
                }
                _bountiesOnResourceTriggerTime = DateTime.now();

                // iOS needs URL report in jail pages
                if (Platform.isIOS) {
                  final uri = await webViewController!.getUrl();
                  _reportUrlVisit(uri);
                }

                final html = await webViewController!.getHtml();
                dom.Document document = parse(html);

                late List<dom.Element> query;
                for (var i = 0; i < 2; i++) {
                  if (!mounted) break;
                  query = document.querySelectorAll(".bounties-list > li");
                  if (query.isNotEmpty) {
                    break;
                  } else {
                    await Future.delayed(const Duration(seconds: 1));
                    if (!mounted) break;
                    final updatedHtml = await webViewController!.getHtml();
                    document = parse(updatedHtml);
                  }
                }
                if (query.isNotEmpty) {
                  _assessBounties(document);
                }
              }

              // Quick items armoury tab (faction)
              if (resource.initiatorType == "xmlhttprequest" && resource.url.toString().contains("factions.php") ||
                  (!resource.url.toString().contains("factions.php") && _quickItemsFactionTriggered)) {
                // We only allow this to trigger once, otherwise it wants to load dozens of times and causes
                // the webView to freeze for a bit
                if (_quickItemsFactionOnResourceTriggerTime != null &&
                    DateTime.now().difference(_quickItemsFactionOnResourceTriggerTime!).inSeconds < 1) {
                  return;
                }

                _quickItemsFactionOnResourceTriggerTime = DateTime.now();

                // We are not reporting the URL if we change tabs
                // (it does not work on desktop either)
                final uri = await webViewController!.getUrl();
                _currentUrl = uri.toString();

                if (isFactionQuickItemsPage(_currentUrl) && !_quickItemsFactionTriggered) {
                  _assessFactionQuickItems();
                } else if (!isFactionQuickItemsPage(_currentUrl) && _quickItemsFactionTriggered) {
                  _assessFactionQuickItems(deactivate: true);
                }
              }
            } catch (e) {
              // Prevents issue if webView is closed too soon, in between the 'mounted' check and the rest of
              // the checks performed in this method
            }

            return;
          },
          onConsoleMessage: (controller, consoleMessage) async {
            if (consoleMessage.message != "") {
              if (consoleMessage.message.contains("GM already defined")) {
                log("GM already present, skipping re-injection");
                return;
              }
              if (!consoleMessage.message.contains("Refused to connect to ") &&
                  !(consoleMessage.message.contains("TypeError: Load failed") &&
                      (consoleMessage.message.contains("torn.com/js/debug/sentry") ||
                          consoleMessage.message.contains("torn.com/builds/"))) &&
                  !consoleMessage.message.contains("Blocked a frame with origin") &&
                  !consoleMessage.message.contains("has been blocked by CORS policy") &&
                  !consoleMessage.message.contains("SecurityError: Failed to register a ServiceWorker") &&
                  !consoleMessage.message.contains("Error with Permissions-Policy header") &&
                  !consoleMessage.message.contains("srcset") &&
                  !consoleMessage.message.contains("Missed ID for Quote saving") &&
                  !consoleMessage.message.contains("@firebase/analytics: Failed to fetch this Firebase")) {
                final bool isJSError = consoleMessage.messageLevel == ConsoleMessageLevel.ERROR;
                _terminalProvider.addInstruction(widget.key, consoleMessage.message, isError: isJSError);

                log("TORN PDA CONSOLE: ${consoleMessage.message}");
              }
            }
          },
          onLongPressHitTestResult: (controller, result) async {
            if (result.extra == null) return;
            await _assessLongPressOptions(result, controller);
          },
          onDownloadStarting: (controller, request) async {
            _markInitialLoadStarted();
            if (request.mimeType != null && request.mimeType!.contains("image/")) {
              // We don't want to download images automatically
              final String u = request.url.toString().replaceAll("http:", "https:");

              // Avoid downloading the same image many times in a loop
              if (u == _currentUrl) {
                await webViewController!.updateSettings((settings) => settings.useOnDownloadStart = false);
                _firstLoadRestoreDownloads = false;
                loadImageWithBackground(controller, u);
                return;
              }

              _webViewProvider.addTab(url: u, allowDownloads: Platform.isIOS ? false : true, openerTabUid: _tabUid);
              _webViewProvider.activateTab(_webViewProvider.tabList.length - 1);
              return;
            } else if (request.url.toString().startsWith("blob:")) {
              final response = await webViewController?.callAsyncJavaScript(
                functionBody: "return fetch(url).then(r => r.text());",
                arguments: {"url": request.url.toString()},
              );
              if (response == null || response.value == null) return;
              await _downloadData(response.value, fileName: request.suggestedFilename);
            } else {
              await _downloadRequest(autoRequest: request);
            }
            return null;
          },
          // Reload webview after memory leak
          onWebContentProcessDidTerminate: (c) {
            // The restart drops the registered document-start scripts,
            // so allow the handler bundle to be re-injected on the next navigation
            _handlersInjected = false;
            _registeredSources.clear();
            c.reload();
          },
          onRenderProcessGone: (c, detail) {
            // Android renderer process died (crash or OS-killed under memory)
            // Tells Android we dealt with it, so it does not kill the whole app
            _handlersInjected = false;
            _registeredSources.clear();

            // Renderer deaths occur mostly on background (OOM kills)
            // Rebuild now only if the app is foreground AND this is a visible tab
            // ... otherwise, we will rebuild when the user focuses this tab again
            final bool appResumed = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
            final bool renderGoneVisible = _webViewProvider.isTabUidVisible(_tabUid);
            final bool rebuildNow = appResumed && renderGoneVisible;

            // Preserve the last known scroll so the rebuilt tab can restore the position
            final goneTab = _webViewProvider.getTabByUid(_tabUid);
            goneTab?.rendererGoneScrollX = _scrollX;
            goneTab?.rendererGoneScrollY = _scrollY;

            // One death fires this on every webview of the shared renderer; record ONE event per death
            try {
              if (!Platform.isWindows) {
                final DateTime now = DateTime.now();
                final DateTime? lastRecorded = _webViewProvider.lastRendererGoneRecorded;
                if (lastRecorded == null || now.difference(lastRecorded).inSeconds >= 2) {
                  _webViewProvider.lastRendererGoneRecorded = now;
                  Prefs().setLastRendererGoneMs(now.millisecondsSinceEpoch);

                  // Every tab reports the same death but only one report is saved, so describe the
                  // tab the user has open and not the one that was reported first
                  final List<TabDetails> allTabs = _webViewProvider.tabList;
                  final int activeIndex = _webViewProvider.currentTab;
                  final String? restoreUrl = (activeIndex >= 0 && activeIndex < allTabs.length)
                      ? allTabs[activeIndex].currentUrl
                      : null;
                  final bool restoreOk =
                      restoreUrl != null && (restoreUrl.startsWith("https://") || restoreUrl.startsWith("http://"));

                  FirebaseCrashlytics.instance.recordError(
                    "WebViewRenderProcessGone didCrash=${detail.didCrash} "
                    "priority=${detail.rendererPriorityAtExit} resumed=$appResumed "
                    "restoreOk=$restoreOk "
                    "tabs=${_webViewProvider.tabList.length}",
                    null,
                    reason: "Android WebView renderer gone (recovered, app not killed)",
                    fatal: false,
                  );
                }
              }
            } catch (_) {}

            // One event per webview of the shared renderer
            try {
              if (!Platform.isWindows) {
                analytics?.logEvent(
                  name: "webview_renderer_gone",
                  parameters: {
                    "did_crash": detail.didCrash ? "1" : "0",
                    "hw_layer": _webViewProvider.webViewHardwareLayerActiveForTelemetry ? "on" : "off",
                    "chat_limit_mb": _webViewProvider.tornChatCacheLimitActiveMb,
                    "source": "full",
                    "is_window": widget.windowId != null ? "1" : "0",
                    "tabs": _webViewProvider.tabList.length,
                    "resumed": appResumed ? "1" : "0",
                    "ls_kb": _webViewProvider.lastLocalStorageMeasuredTotalKb,
                  },
                );
                final DateTime now = DateTime.now();
                final DateTime? lastFgLogged = _webViewProvider.lastRendererGoneFgLogged;
                if (rebuildNow && (lastFgLogged == null || now.difference(lastFgLogged).inSeconds >= 2)) {
                  _webViewProvider.lastRendererGoneFgLogged = now;
                  analytics?.logEvent(
                    name: "webview_renderer_gone_fg",
                    parameters: {
                      "did_crash": detail.didCrash ? "1" : "0",
                      "hw_layer": _webViewProvider.webViewHardwareLayerActiveForTelemetry ? "on" : "off",
                      "chat_limit_mb": _webViewProvider.tornChatCacheLimitActiveMb,
                      "tabs": _webViewProvider.tabList.length,
                      "ls_kb": _webViewProvider.lastLocalStorageMeasuredTotalKb,
                    },
                  );
                }
              }
            } catch (_) {}

            logToUser(
              "💥 Android renderer gone (didCrash=${detail.didCrash}, resumed=$appResumed): "
              "${rebuildNow ? 'rebuilding this tab' : 'marked, will reload on focus'}",
              duration: 6,
            );

            if (rebuildNow) {
              _webViewProvider.rebuildUnresponsiveWebView(
                tabUid: _tabUid,
                isChainingBrowser: _isChainingBrowser,
                chainingPayload: _chainingPayload,
              );
            } else {
              _webViewProvider.getTabByUid(_tabUid)?.needsReloadAfterRendererGone = true;
            }
          },
          onReceivedError: (c, request, error) {
            if (!(request.isForMainFrame ?? false)) return;
            _markInitialLoadStarted();
            _recordBrowserFailure("load_error", "${error.type}", url: request.url);
            _recovery?.onLoadFailure("${error.type}");
          },
          onReceivedHttpError: (c, request, errorResponse) {
            if (!(request.isForMainFrame ?? false)) return;
            final int status = errorResponse.statusCode ?? 0;
            if (status < 400) return;
            _recordBrowserFailure("http_error", "$status", url: request.url);
          },
          onReceivedHttpAuthRequest: (c, challenge) async {
            TextEditingController usernameController = TextEditingController();
            TextEditingController passwordController = TextEditingController();

            bool proceed = false;
            await showDialog(
              context: context,
              builder: (context) {
                return AlertDialog(
                  title: const Text('Authentication Required'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: usernameController,
                        decoration: const InputDecoration(labelText: 'User'),
                      ),
                      TextField(
                        controller: passwordController,
                        decoration: const InputDecoration(labelText: 'Password'),
                        obscureText: true,
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      child: const Text('Cancel'),
                      onPressed: () {
                        Navigator.of(context).pop();
                      },
                    ),
                    TextButton(
                      child: const Text('Send'),
                      onPressed: () {
                        proceed = true;
                        Navigator.of(context).pop();
                      },
                    ),
                  ],
                );
              },
            );

            if (proceed) {
              return HttpAuthResponse(
                username: usernameController.text.trim(),
                password: passwordController.text.trim(),
                action: HttpAuthResponseAction.PROCEED,
                permanentPersistence: true,
              );
            }

            return HttpAuthResponse(action: HttpAuthResponseAction.CANCEL);
          },
        ),
        if (_recovery?.visible ?? false)
          Positioned.fill(
            child: WebviewRecoveryOverlay(recovery: _recovery!, background: _themeProvider.canvas),
          ),
      ],
    );
  }

  void _closeAdoptedWindowNeverLoaded() {
    if (_windowId == null) return;
    if (!_isBlankUrl(_webViewProvider.getTabByUid(_tabUid)?.currentUrl)) return;
    _removeThisTab();
  }

  void _removeThisTab() {
    final int index = _webViewProvider.tabList.indexWhere((t) => t.id == _tabUid);
    if (index > 0) _webViewProvider.removeTab(position: index);
  }

  void _setLatestUrl(WebUri? uri) {
    if (uri == null) return;
    _latestUrl = uri;
    if (!_isBlankUrl(uri.toString()) && !isTornHost(uri.host)) _visitedOtherSite = true;
  }

  bool _isBlankUrl(String? url) => url == null || url.isEmpty || url == _blankUrl;

  void _openNewTabFromWindowRequest(String url, int? windowId) {
    _webViewProvider.addTab(url: url, windowId: windowId, openerTabUid: _tabUid);
    _webViewProvider.activateTab(_webViewProvider.tabList.length - 1);
  }

  void _foldFactionDescriptionIfEnabled() {
    final mode = _settingsProvider.factionDescriptionFold;
    if (mode == "off") return;
    if (!_currentUrl.contains('torn.com/factions.php')) return;
    webViewController!.evaluateJavascript(source: factionDescriptionFoldJS(always: mode == "always"));
  }

  void _removeTravelAirplaneIfEnabled() {
    if (_settingsProvider.removeAirplane) {
      if (_latestUrl.toString() == "https://www.torn.com/page.php?sid=travel") {
        webViewController!.evaluateJavascript(source: travelRemovePlaneJS());
      }
    }
  }

  bool lockedTabShouldCancelsNavigation(WebUri? incomingUrl) {
    if (incomingUrl == null) return false;

    if (_forceAllowWhenLocked) {
      return false;
    }

    if (!_firstLoadCompleted) return false;

    final TabDetails? ownTab = _webViewProvider.getTabByUid(_tabUid);
    if (ownTab != null && ownTab.isLocked && ownTab.isLockFull) {
      // Let it load the first page (_currentUrl will be empty)
      if (_currentUrl.isNotEmpty) {
        // Check navigation exceptions
        for (var pair in _settingsProvider.lockedTabsNavigationExceptions) {
          final url1 = pair[0].trim();
          final url2 = pair[1].trim();

          if (url1.isEmpty || url2.isEmpty) continue;

          // Allow navigation if the current URL matches one of the URLs in the pair
          // and the incoming URL matches the other in the same pair
          if ((_matchesPatternWithWildcards(_currentUrl, url1) &&
                  _matchesPatternWithWildcards(incomingUrl.toString(), url2)) ||
              (_matchesPatternWithWildcards(_currentUrl, url2) &&
                  _matchesPatternWithWildcards(incomingUrl.toString(), url1))) {
            return false;
          }
        }

        // Paging inside the same section
        if (isSameLockedSection(_currentUrl, incomingUrl.toString())) {
          return false;
        }

        if (_settingsProvider.showTabLockWarnings) {
          if (_webViewProvider.lastLockToastShown == null ||
              DateTime.now().difference(_webViewProvider.lastLockToastShown!).inSeconds > 2) {
            _webViewProvider.lastLockToastShown = DateTime.now();
            late final ToastificationItem lockToast;
            lockToast = toastification.show(
              closeOnClick: true,
              alignment: Alignment.bottomCenter,
              margin: const EdgeInsets.only(bottom: 50),
              title: Container(
                color: Colors.transparent,
                child: Column(
                  children: [
                    const Icon(Icons.lock, color: Colors.red),
                    const SizedBox(height: 30),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(4.0),
                          border: Border.all(color: Colors.blue),
                        ),
                        child: const Text(
                          "Override!",
                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
                        ),
                      ),
                      onTap: () {
                        toastification.dismiss(lockToast);
                        _forceAllowWhenLocked = true;
                        webViewController!.loadUrl(urlRequest: URLRequest(url: WebUri.uri(incomingUrl)));
                        Future.delayed(const Duration(seconds: 2), () {
                          _forceAllowWhenLocked = false;
                        });
                      },
                    ),
                  ],
                ),
              ),
              autoCloseDuration: const Duration(seconds: 3),
              animationDuration: const Duration(milliseconds: 0),
              backgroundColor: _themeProvider.canvas,
              closeButton: ToastCloseButton(
                buttonBuilder: (context, onClose) {
                  return Icon(Icons.close, color: _themeProvider.mainText);
                },
              ),
              showProgressBar: false,
              style: ToastificationStyle.simple,
              borderSide: BorderSide(width: 1, color: Colors.grey[700]!),
            );
          }
        }

        if (_settingsProvider.fullLockNavigationAttemptOpensNewTab) {
          if (_lastFullLockBackgroundTabOpen == null ||
              DateTime.now().difference(_lastFullLockBackgroundTabOpen!).inSeconds > 2) {
            _webViewProvider.addTab(url: incomingUrl.toString(), openerTabUid: _tabUid);
            _lastFullLockBackgroundTabOpen = DateTime.now();
          }
        }

        return true;
      }
    }
    return false;
  }

  bool _matchesPatternWithWildcards(String url, String pattern) {
    if (pattern.contains('*')) {
      // Escape special regex characters, then replace the escaped wildcard with .*
      final regExpPattern = RegExp.escape(pattern).replaceAll(r'\*', '.*');
      return RegExp(regExpPattern, caseSensitive: false).hasMatch(url);
    } else {
      return url.contains(pattern);
    }
  }

  Future<void> loadImageWithBackground(InAppWebViewController controller, String imageUrl) async {
    String backgroundColor = _themeProvider.currentTheme == AppTheme.light ? '#FFFFFF' : '#000000';

    final String html =
        '''
<!DOCTYPE html>
<html>
  <head>
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <style>
      body {
        margin: 0;
        background-color: $backgroundColor;
        display: flex;
        justify-content: center;
        align-items: center;
        height: 100vh;
      }
      img {
        max-width: 100%;
        max-height: 100%;
      }
    </style>
  </head>
  <body>
    <img src="$imageUrl" />
  </body>
</html>
''';

    await controller.loadData(data: html, mimeType: 'text/html', encoding: 'utf-8', baseUrl: WebUri(imageUrl));
  }

  void evaluateGreasyForMockVM(WebUri? uri, InAppWebViewController c) {
    if (uri?.host == "greasyfork.org") {
      c.evaluateJavascript(
        source: greasyForkMockVM(
          jsonEncode(_userScriptsProvider.userScriptList.map((s) => ({"name": s.name, "version": s.version})).toList()),
        ),
      );
    }
  }

  Future<void> _assessLongPressOptions(InAppWebViewHitTestResult result, InAppWebViewController controller) async {
    final String resultExtra = result.extra ?? '';
    final bool isDifferentUrl = resultExtra.replaceAll("#", "") != _currentUrl;

    final bool isAnchor = result.type == InAppWebViewHitTestResultType.SRC_ANCHOR_TYPE;
    final bool isImageAnchor = result.type == InAppWebViewHitTestResultType.SRC_IMAGE_ANCHOR_TYPE;
    final bool isImage = result.type == InAppWebViewHitTestResultType.IMAGE_TYPE;

    final bool isProfileLink = resultExtra.contains("https://www.torn.com/profiles.php?XID=");
    final bool isAwardImage = resultExtra.contains("awardimages");
    final bool isHonorImage = resultExtra.contains("images/honors");

    // Evaluate if the result requires handling via long-press card
    final bool shouldHandleAnchor =
        isDifferentUrl && ((isAnchor && !isProfileLink) || (isImageAnchor && !isAwardImage && !isHonorImage));

    final bool shouldHandleImage = (isImage || isImageAnchor) && !isHonorImage;

    if (shouldHandleAnchor || shouldHandleImage) {
      final RequestFocusNodeHrefResult? focus = await controller.requestFocusNodeHref();

      // Ensure valid URL or image source before displaying card
      if ((shouldHandleAnchor && focus?.url != null) || (shouldHandleImage && focus?.src != null)) {
        _showLongPressCard(focus?.src, focus?.url);
      }
    }
  }

  /// Analysis of hit elements to change navigation behavior
  Future<bool> _hitShouldOpenNewTab(InAppWebViewController c, NavigationAction request) async {
    var hitResult = await c.getHitTestResult();
    if (hitResult?.extra == null) return false;

    // Mini Profiles
    if (request.request.url.toString().contains("https://www.torn.com/profiles.php?") &&
        hitResult!.extra!.contains("https://www.torn.com/images/honors")) {
      // Check for image types based on platform (simplifies the IF above)
      if ((Platform.isAndroid && hitResult.type != InAppWebViewHitTestResultType.SRC_IMAGE_ANCHOR_TYPE) ||
          (Platform.isIOS && hitResult.type != InAppWebViewHitTestResultType.IMAGE_TYPE)) {
        return false;
      }

      final html = await webViewController?.getHtml();
      if (html == null || html.isEmpty) return false;
      final document = parse(html);
      final miniProfile = document.querySelector("[class*='profile-mini-_wrapper_']");
      if (miniProfile != null) {
        _webViewProvider.addTab(url: request.request.url.toString(), openerTabUid: _tabUid);
        if (_settingsProvider.hitInMiniProfileOpensNewTabAndChangeTab) {
          _webViewProvider.activateTab(_webViewProvider.tabList.length - 1);
        }
        return true;
      }
    }

    return false;
  }

  void _addExtraHeightForPullToRefresh() {
    webViewController!.evaluateJavascript(source: addHeightForPullToRefresh());
  }

  Future removeAllUserScripts() async {
    if (Platform.isAndroid || ((Platform.isIOS || Platform.isWindows) && _windowId == null)) {
      final result = _scriptLock.then((_) async {
        await webViewController?.removeAllUserScripts();
        _registeredScriptGroups.clear();
        _registeredSources.clear();
        // This wipes the GM/PDA API too, so we need to allow it to be re-registered
        // Otherwise scripts run without GM_*/PDA_* after the browser is backgrounded
        _handlersInjected = false;
      });
      _scriptLock = result.catchError((_) {});
      try {
        await result;
      } catch (e) {
        log("Webview controller is null at userscripts removal");
      }
    }
  }

  /// Adds user scripts to the WebView, first removing any previously registered
  /// entries that share the same groupName. Without this, navigations that
  /// call addUserScripts (e.g. shouldOverrideUrlLoading firing for the initialUrlRequest
  /// in a child tab) accumulate multiple copies of the same script in the store,
  /// causing each to be injected several times on the next page load
  Future<void> _addUserScriptsAvoidDuplicates(Iterable<UserScript> scripts) {
    final result = _scriptLock.then((_) async {
      if (webViewController == null) return;
      // Closing the browser wipes the handler bundle too, scripts run in the order they were added
      await _ensureHandlersInjected();
      final changed = [
        for (final s in scripts)
          if (needsRegistering(s.groupName, s.source, _registeredSources)) s,
      ];
      if (changed.isEmpty) return;
      final groups = <String>{};
      for (final s in changed) {
        final group = s.groupName;
        if (group != null) groups.add(group);
      }
      groups.forEach(_registeredSources.remove);
      await Future.wait(groups.map((g) => webViewController!.removeUserScriptsByGroupName(groupName: g)));
      _registeredScriptGroups.addAll(groups);
      await webViewController!.addUserScripts(userScripts: changed);
      for (final s in changed) {
        if (s.groupName != null) _registeredSources[s.groupName!] = s.source;
      }
    });
    // Next caller waits for this one; swallow errors so a single failure doesn't break the chain
    _scriptLock = result.catchError((_) {});
    return result;
  }

  // Drops scripts not meant for url
  Future<List<String>> _removeStaleUserScripts(String url) {
    final result = _scriptLock.then((_) async {
      final c = webViewController;
      if (c == null) return const <String>[];
      final stale = _userScriptsProvider.getScriptsToRemove(url: url, registered: _registeredScriptGroups);
      stale.forEach(_registeredSources.remove);
      await Future.wait(stale.map((g) => c.removeUserScriptsByGroupName(groupName: g)));
      _registeredScriptGroups.removeAll(stale);
      return stale;
    });
    _scriptLock = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Every document-start script is registered with the once-per-document wrapper, so a copy
  /// evaluated later (see [_injectMissingDocumentStartScripts]) or a second registration of the
  /// same script can never run it twice in the same page
  UserScript _guardedOnce(UserScript script) {
    return UserScript(
      groupName: script.groupName,
      injectionTime: script.injectionTime,
      source: oncePerDocument(script.groupName, script.source),
      forMainFrameOnly: script.forMainFrameOnly,
      allowedOriginRules: script.allowedOriginRules,
      contentWorld: script.contentWorld,
    );
  }

  // Independent from the userscripts switch, and useless after document start
  List<UserScript> _tornChatCacheTrimScript() {
    return [
      UserScript(
        groupName: "__TornPDA_ChatCacheTrim__",
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        source: handler_tornChatCacheTrim(
          _webViewProvider.tornChatCacheLimitActiveMb,
          _webViewProvider.localStorageSafetyMbRC,
        ),
      ),
    ];
  }

  UnmodifiableListView<UserScript> _handlerSources() => _userScriptsProvider.getHandlerSources(
    apiKey: UserHelper.apiKey,
    tabUid: _tabUid,
    activeTabFocusEnabled: _settingsProvider.browserRestoreWebViewFocusRemoteConfigAllowed,
  );

  // Both registration paths use this
  List<UserScript> _handlerScripts(bool chatRemovalActive) => [
    ..._handlerSources(),
    ..._tornChatCacheTrimScript(),
    if (pdaChat().session.compiled) chatProfileIconScript,
    if (pdaChat().session.compiled) bankVaultScript,
    if (pdaChat().session.compiled && _webViewProvider.chatHidden(chatRemovalActive)) tchatGuardScript,
  ];

  /// Registers the handler bundle (GM API, PDA API,...)
  /// These scripts never change, so unlike user scripts we must not remove them
  Future<void> _ensureHandlersInjected() async {
    if (webViewController == null || _handlersInjected) return;
    final handlers = _handlerScripts(_localChatRemovalActive);
    await webViewController!.addUserScripts(userScripts: handlers.map(_guardedOnce).toList());
    _handlersInjected = true;
  }

  /// Handler bundle + document-start userscripts that did not run in the current document
  /// This asks the page which ones are missing and only evaluates those
  Future<void> _injectMissingDocumentStartScripts(
    InAppWebViewController c,
    String url, {
    String at = "loadStop",
    bool Function()? isCurrent,
    Future<void> Function()? afterRecovery,
  }) async {
    if (!(Platform.isAndroid || ((Platform.isIOS || Platform.isWindows) && _windowId == null))) return;

    final UnmodifiableListView<UserScript> startScripts = _userScriptsProvider.getCondSources(
      url: url,
      pdaApiKey: UserHelper.apiKey,
      time: UserScriptTime.start,
    );

    // The bundle is only needed if the page is going to run something that uses it
    final bool needsHandlers = startScripts.isNotEmpty || _userScriptsProvider.getActiveScriptsForUrl(url).isNotEmpty;
    if (!needsHandlers) return;

    final List<UserScript> handlers = _handlerSources();
    final List<UserScript> expected = <UserScript>[...handlers, ...startScripts];
    if (expected.isEmpty) return;

    final List<String> keys = expected.map((s) => s.groupName ?? "anon").toList();
    final probe = await c.evaluateJavascript(
      source:
          "(function(){var o=window.__pdaOnce||{};var k=${jsonEncode(keys)};var m=[];"
          "for(var i=0;i<k.length;i++){if(!o[k[i]])m.push(k[i]);}window.__pdaMiss=m.length>0;return JSON.stringify(m);})()",
    );

    final Set<String>? missing = _decodeMissingKeys(probe);
    if (missing == null) {
      if (probe != null) await c.evaluateJavascript(source: "window.__pdaMiss=false;");
      return;
    }
    if (missing.isEmpty) return;

    // The fork can skip a registration silently
    final lost = [for (final s in startScripts) if (missing.contains(s.groupName ?? "anon")) s.groupName];
    _scriptLock = _scriptLock.then((_) => lost.forEach(_registeredSources.remove));

    try {
      if (isCurrent != null && !isCurrent()) return;
      for (final s in handlers) {
        if (!missing.contains(s.groupName ?? "anon")) continue;
        await c.evaluateJavascript(source: oncePerDocument(s.groupName, s.source));
      }
      for (final s in startScripts) {
        if (!missing.contains(s.groupName ?? "anon")) continue;
        await c.evaluateJavascript(source: s.source);
      }
    } finally {
      // Reset even when cut short
      await c.evaluateJavascript(source: "window.__pdaMiss=false;");
    }
    if (afterRecovery != null && (isCurrent?.call() ?? true)) await afterRecovery();

    if (_debugScriptsInjection) {
      log("Recovered missing document-start scripts in $at: $missing");
    }
  }

  /// A failed probe returns nothing: never inject blindly, as that is what duplicates scripts
  Set<String>? _decodeMissingKeys(dynamic probe) {
    if (probe == null) return null;
    try {
      final dynamic decoded = probe is String ? jsonDecode(probe) : probe;
      if (decoded is List) return decoded.map((e) => e.toString()).toSet();
    } catch (_) {
      //
    }
    return null;
  }

  /// Handler bundle + the initial URL's document-start userscripts, registered natively at
  /// construction, so the cold-start race can't drop them
  UnmodifiableListView<UserScript>? get _initialUserScripts {
    if (_initialUserScriptsComputed) return _initialUserScriptsCache;
    _initialUserScriptsComputed = true;
    if (!((Platform.isAndroid || Platform.isIOS) && _windowId == null)) {
      return _initialUserScriptsCache = null;
    }
    final startScripts = _initialUrl?.url == null
        ? const <UserScript>[]
        : _userScriptsProvider.getCondSources(
            url: _initialUrl!.url.toString(),
            pdaApiKey: UserHelper.apiKey,
            time: UserScriptTime.start,
          );
    _initialScriptGroups = [for (final s in startScripts) if (s.groupName != null) s.groupName!];
    final scripts = <UserScript>[..._handlerScripts(widget.chatRemovalActive).map(_guardedOnce), ...startScripts];
    return _initialUserScriptsCache = UnmodifiableListView(scripts);
  }

  Future assessErrorCases({dom.Document? document}) async {
    if (_nativeUser.playerLastLoginMethod == NativeLoginType.none) {
      return;
    }

    if (document == null) {
      final html = await webViewController?.getHtml();
      if (html == null || html.isEmpty) return;
      document = parse(html);
    }

    // If for some reason we are logged out of Torn, try to login again
    if (document.body!.innerHtml.contains("Email address or password incorrect") ||
        document.body!.innerHtml.contains("multiple failures from your IP address")) {
      BotToast.showText(
        clickClose: true,
        text:
            "Authentication error detected!\n\nIf you have inserted your username and password combination in Torn "
            "PDA's settings section, please verify that they are correct!",
        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
        contentColor: Colors.red,
        duration: const Duration(seconds: 6),
        contentPadding: const EdgeInsets.all(10),
      );
      return;
    }

    // If for some reason we are logged out of Torn, try to login again
    if (_nativeAuth.tryAutomaticLogins && document.querySelectorAll("[class*='logInWrap_']").isNotEmpty) {
      final silenced = _nativeAuth.reloginSilenced(_nativeUser);
      if (_loginErrorToastTimer == null || DateTime.now().difference(_loginErrorToastTimer!).inSeconds > 4) {
        if (_webViewProvider.browserShowInForeground && !silenced) {
          BotToast.showText(
            text:
                "Trying to log back into Torn\n\n"
                "Please wait...!",
            textStyle: const TextStyle(fontSize: 14, color: Colors.white),
            contentColor: Colors.blue,
            duration: const Duration(seconds: 4),
            contentPadding: const EdgeInsets.all(10),
          );
        }
      }
      _loginErrorToastTimer = DateTime.now();

      // New attempts will be made in a row if unsuccessful, so make them wait longer
      // (this is the result of Torn going to an error page at first sometimes)
      if (!silenced) _webViewProvider.loginErrorRetrySeconds++;
      await Future.delayed(Duration(seconds: _webViewProvider.loginErrorRetrySeconds));

      final newDoc = parse(await webViewController!.getHtml());
      if (newDoc.querySelectorAll("[class*='logInWrap_']").isEmpty ||
          newDoc.body!.innerHtml.contains("failures from your IP address")) {
        return;
      }

      // At this point, try to use the stored credentials to log in again
      // (it does not matter what login method was used to obtain the sToken)
      if (_nativeUser.playerLastLoginMethod != NativeLoginType.none) {
        final TornLoginResponseContainer loginResponse = await _nativeAuth.requestTornRecurrentInitData(
          userProvider: _nativeUser,
          loginData: GetInitDataModel(playerId: UserHelper.playerId, sToken: _nativeUser.playerSToken),
          signedOut: true,
        );

        if (loginResponse.success) {
          webViewController!.loadUrl(urlRequest: URLRequest(url: WebUri(loginResponse.authUrl)));
          await Future.delayed(const Duration(seconds: 4));
          _webViewProvider.loginErrorRetrySeconds = 0;
        } else {
          if (silenced || loginResponse.tokensGone) return;
          if (loginResponse.transientError) {
            BotToast.showText(
              text: "Temporary authentication issue (timeout or server error). Please retry in a moment.",
              textStyle: const TextStyle(fontSize: 14, color: Colors.white),
              contentColor: Colors.orange,
              duration: const Duration(seconds: 4),
              contentPadding: const EdgeInsets.all(10),
            );
            return;
          }
          BotToast.showText(
            text:
                "Browser error while authenticating: please log in again or verify your user / pass combination "
                "in the Settings section!",
            textStyle: const TextStyle(fontSize: 14, color: Colors.white),
            contentColor: Colors.red,
            duration: const Duration(seconds: 4),
            contentPadding: const EdgeInsets.all(10),
          );
        }
      }
    }
  }

  void _reportUrlVisit(Uri? uri, {bool bypassThrottle = false}) {
    if (uri == null) {
      return;
    }

    // Never report the parking placeholder as a real visit
    if (_isParkingBlank(uri)) {
      return;
    }

    // This avoids reporting url such as "https://www.torn.com/imarket.php#/0.5912994041327981", which are generated
    // when returning from a bazaar and go straight to the market, not allowing to return to the item search
    if (uri.toString().contains("imarket.php#/")) {
      final RegExp expHtml = RegExp(r"imarket\.php#\/[0-9||.]+$");
      final matches = expHtml.allMatches(uri.toString()).map((m) => m[0]);
      if (matches.isNotEmpty) {
        return;
      }
    }

    if (_webViewProvider.areUrlsEquivalent(_lastReportedUrl, uri.toString())) {
      return;
    }

    // For certain URLs (e.g. forums or personal stats in iOS) we might be reporting this twice.
    // Once from [onUpdateVisitedHistory] and again from [onResourceLoad].
    // There are also sections such as personal stats that trigger [onUpdateVisitedHistory] several times
    // when loading and when browsing backwards
    final now = DateTime.now();
    if (!bypassThrottle && _urlTriggerTime != null && now.difference(_urlTriggerTime!).inMilliseconds < 1500) {
      return;
    }
    _urlTriggerTime = now;
    _lastReportedUrl = uri.toString();
    //log(uri.toString());

    if (!_omitTabHistory) {
      // Note: cannot be used in OnLoadStart because it won't trigger for certain pages (e.g. forums)
      _webViewProvider.reportTabLoadUrl(widget.key, uri.toString());
      _lastReportTabLoadUrlTime = DateTime.now();
    } else {
      _omitTabHistory = false;
    }
  }

  void _reportPageTitle() {
    _webViewProvider.reportTabPageTitle(widget.key, _pageTitle);
  }

  void _highlightChat() {
    if (!_currentUrl.contains('torn.com')) return;

    final intColor = Color(_settingsProvider.highlightColor);
    final background =
        'rgba(${(intColor.r * 255).round()}, ${(intColor.g * 255).round()}, ${(intColor.b * 255).round()}, ${intColor.a})';
    final senderColor =
        'rgba(${(intColor.r * 255).round()}, ${(intColor.g * 255).round()}, ${(intColor.b * 255).round()}, 1)';
    final String hlMap = jsonEncode([UserHelper.playerName, ..._settingsProvider.highlightWordList]);

    if (_settingsProvider.highlightChat) {
      webViewController!.evaluateJavascript(source: chatHighlightJS(highlights: hlMap));
      webViewController!.evaluateJavascript(
        source: chatHighlightStyleJS(background: background, senderColor: senderColor),
      );
    }
  }

  void hideChatOnLoad() {
    if (_webViewProvider.chatHidden(_localChatRemovalActive) || _webViewProvider.chatRemovalWhileFullScreen) {
      webViewController!.evaluateJavascript(source: removeChatJS());
    }
  }

  // False until the page is ready
  Future<bool> openWebChatDm(String userId) async {
    final controller = webViewController;
    if (controller == null) return false;
    if (!isTornHost((await controller.getUrl())?.host)) return false;
    if (await controller.isLoading()) return false;
    final hidden = _webViewProvider.chatHidden(_localChatRemovalActive) || _webViewProvider.chatRemovalWhileFullScreen;
    if (hidden) return true;
    await controller.evaluateJavascript(source: openWebChatDmJS(userId: userId));
    return true;
  }

  Future<void> setChatHidden(bool hidden, {bool report = true}) async {
    if (report) _webViewProvider.reportChatRemovalChange(_tabUid, hidden, false);
    if (mounted) setState(() => _localChatRemovalActive = hidden);
    _webViewProvider.verticalMenuClose();
    final controller = webViewController;
    if (controller == null) return;
    final shown = !_webViewProvider.chatHidden(hidden);
    controller.evaluateJavascript(source: shown ? restoreChatJS() : removeChatJS());
    await controller.updateSettings((settings) => settings.contentBlockers = [if (!shown) tchatBundleBlocker]);
    await controller.removeUserScriptsByGroupName(groupName: tchatGuardScript.groupName!);
    if (!shown) await controller.addUserScript(userScript: _guardedOnce(tchatGuardScript));
    _chatReloadPending = shown;
    if (shown && _webViewProvider.isTabUidVisible(_tabUid)) await showPendingChat();
  }

  // Background tabs reload once shown
  Future<void> showPendingChat() async {
    final controller = webViewController;
    if (!_chatReloadPending || controller == null) return;
    _chatReloadPending = false;
    // Only a reload brings the chat back
    final loaded = await controller.evaluateJavascript(
      source: "!!document.querySelector('#chatRoot *') && !window.__pdaNoTchat",
    );
    if (loaded != true) controller.reload();
  }

  void hideChatWhileFullScreen() {
    _localChatRemoveActiveBeforeFullScreen = _localChatRemovalActive;
    webViewController!.evaluateJavascript(source: removeChatJS());
  }

  void showChatAfterFullScreen() {
    _localChatRemovalActive = _localChatRemoveActiveBeforeFullScreen;
    if (!_webViewProvider.chatHidden(_localChatRemovalActive)) {
      webViewController!.evaluateJavascript(source: restoreChatJS());
    }
  }

  CustomAppBar buildCustomAppBar() {
    if (_findInPageActive) {
      return CustomAppBar(
        genericAppBar: AppBar(
          elevation: _settingsProvider.appBarTop ? 2 : 0,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          leading: IconButton(
            icon: const Icon(Icons.close, color: Colors.white),
            onPressed: () async {
              if (_findInteractionController == null) return;

              setState(() {
                _findInPageActive = false;
              });

              if (_wasFullScreenActiveWhenFindActivated) {
                _webViewProvider.setCurrentUiMode(UiMode.fullScreen, context);
                _wasFullScreenActiveWhenFindActivated = false;
              }

              _findController.text = "";
              _findInteractionController.clearMatches();
              _findFirstSubmitted = false;
            },
          ),
          title: Form(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 5, 10, 5),
                  child: Row(
                    children: <Widget>[
                      Flexible(
                        child: TextField(
                          onEditingComplete: () {
                            _findPreviousText = _findController.text;
                            _findAll();
                            _findFocus.unfocus();
                          },
                          controller: _findController,
                          focusNode: _findFocus,
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: "What are you looking for?",
                            hintStyle: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey[300], fontSize: 12),
                          ),
                          style: const TextStyle(color: Colors.white, fontSize: 16),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            IconButton(
              icon: const Icon(Icons.search, color: Colors.white),
              onPressed: () {
                _findPreviousText = _findController.text;
                _findAll();
                _findFocus.unfocus();
              },
            ),
            if (_findFirstSubmitted)
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_up, color: Colors.white),
                    onPressed: () {
                      _findNext(forward: false);
                      _findFocus.unfocus();
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white),
                    onPressed: () {
                      _findNext(forward: true);
                      _findFocus.unfocus();
                    },
                  ),
                ],
              ),
          ],
        ),
      );
    }

    final bool assistPossible =
        (_currentUrl.contains("www.torn.com/loader.php?sid=attack&user2ID=") ||
            _currentUrl.contains("www.torn.com/page.php?sid=attack&user2ID=") ||
            _currentUrl.contains("www.torn.com/loader2.php?sid=getInAttack&user2ID=")) &&
        UserHelper.factionId != 0;

    // Leading width calculation
    final bool hasBackIcon = !(_backButtonPopsContext && _webViewProvider.webViewSplitActive);
    final bool hasMemoryIcon = _settingsProvider.showMemoryInWebview;
    final int iconCount = (hasBackIcon ? 1 : 0) + (hasMemoryIcon ? 1 : 0);

    return CustomAppBar(
      onHorizontalDragEnd: (DragEndDetails details) {
        _goBackOrForward(details);
      },
      onPanEnd: _settingsProvider.useTabsHideFeature && _settingsProvider.useTabsFullBrowser
          ? (DragEndDetails details) async {
              _webViewProvider.toggleHideTabs();
              if (await Prefs().getReminderAboutHideTabFeature() == false) {
                Prefs().setReminderAboutHideTabFeature(true);
                return showWebviewDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (BuildContext context) {
                    return const TabsHideReminderDialog();
                  },
                );
              }
            }
          : null,
      genericAppBar: AppBar(
        elevation: _settingsProvider.appBarTop ? 2 : 0,
        primary: !_webViewProvider.webViewSplitActive,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        leadingWidth: iconCount * 40,
        leading: !hasBackIcon && !hasMemoryIcon
            ? null
            : Row(
                children: [
                  if (hasBackIcon)
                    Padding(
                      padding: const EdgeInsets.only(left: 15),
                      child: GestureDetector(
                        child: _backButtonPopsContext
                            ? const Icon(Icons.close, color: Colors.white)
                            : const Icon(Icons.arrow_back_ios, color: Colors.white),
                        onTap: () async {
                          // Normal behavior is just to pop and go to previous page
                          if (_backButtonPopsContext) {
                            if (!_browserExitRefused) _webViewProvider.setCurrentUiMode(UiMode.window, context);
                            if (mounted) {
                              if (_exitBrowserToApp()) _checkIfTargetsAttackedAndRevertChaining();
                            }
                          } else {
                            // But we can change and go back to previous page in certain
                            // situations (e.g. when going for the vault while trading)
                            final backPossible = await webViewController!.canGoBack();
                            if (backPossible) {
                              webViewController!.goBack();
                            } else {
                              if (!mounted) return;
                              Navigator.pop(context);
                            }
                            _backButtonPopsContext = true;
                          }
                        },
                      ),
                    ),
                  if (hasMemoryIcon)
                    Padding(
                      padding: const EdgeInsets.only(left: 15),
                      child: GestureDetector(
                        child: Icon(Icons.memory, color: _showMemoryWidget ? Colors.amber : null),
                        onTap: () {
                          _toggleMemoryWidget();
                        },
                      ),
                    ),
                ],
              ),
        title: GestureDetector(
          onTap: () {
            openUrlDialog();
          },
          onLongPress: () {
            showWebviewDialog<void>(
              barrierDismissible: !Platform.isIOS,
              context: context,
              builder: (BuildContext context) {
                return WebviewShortcutsDialog(inAppWebView: webViewController);
              },
            );
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Layout builder to check the width of the app bar
              // and assess whether to show back/forward navigation buttons
              final TabDetails? ownTab = _webViewProvider.getTabByUid(_tabUid);
              return Container(
                width: constraints.maxWidth,
                child: Row(
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    if (_showMemoryWidget)
                      Expanded(
                        child: DottedBorder(
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 2),
                            child: MemoryWidgetBrowser(),
                          ),
                          dashPattern: assistPossible ? const [1, 1] : const [1, 4],
                          color: assistPossible ? Colors.orange : Colors.white70,
                        ),
                      )
                    else
                      Flexible(
                        child: DottedBorder(
                          padding: assistPossible ? const EdgeInsets.all(3) : const EdgeInsets.all(6),
                          dashPattern: assistPossible ? const [1, 1] : const [1, 4],
                          color: assistPossible ? Colors.orange : Colors.white70,
                          child: ClipRRect(
                            child: Showcase(
                              key: _showCaseTitleBar,
                              title: 'Options menu',
                              description:
                                  '\nTap the page title to open a menu with additional options, '
                                  'including faction attack assists calls!\n\n'
                                  'Swipe left/right to browse back/forward\n\n'
                                  'Swipe down/up to hide or show your tab bar!',
                              targetPadding: const EdgeInsets.all(10),
                              disableMovingAnimation: true,
                              textColor: _themeProvider.mainText,
                              tooltipBackgroundColor: _themeProvider.secondBackground,
                              descTextStyle: const TextStyle(fontSize: 13),
                              tooltipPadding: const EdgeInsets.all(20),
                              child: ownTab != null && ownTab.customName.isNotEmpty && ownTab.customNameInTitle
                                  ? Row(
                                      children: [
                                        const Icon(MdiIcons.text, size: 14, color: Colors.lime),
                                        const SizedBox(width: 6),
                                        Text(
                                          ownTab.customName,
                                          overflow: TextOverflow.fade,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            color: Colors.white,
                                            fontStyle: FontStyle.italic,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Row(
                                      children: [
                                        if (assistPossible)
                                          Flexible(
                                            child: Column(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                const Text(
                                                  "ASSIST",
                                                  overflow: TextOverflow.fade,
                                                  style: TextStyle(fontSize: 9, color: Colors.orange),
                                                ),
                                                Text(
                                                  _pageTitle!,
                                                  overflow: TextOverflow.fade,
                                                  style: const TextStyle(fontSize: 14, color: Colors.white),
                                                ),
                                              ],
                                            ),
                                          )
                                        else
                                          Flexible(
                                            child: Text(
                                              _pageTitle!,
                                              overflow: TextOverflow.fade,
                                              style: const TextStyle(fontSize: 16, color: Colors.white),
                                            ),
                                          ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ),
                    if ((_settingsProvider.browserShowNavArrowsAppbar == "narrow" && constraints.maxWidth > 200) ||
                        (_settingsProvider.browserShowNavArrowsAppbar == "wide" && constraints.maxWidth > 400))
                      Padding(
                        padding: const EdgeInsets.only(left: 15),
                        child: Row(
                          children: [
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                splashColor: Colors.blueGrey,
                                onTap: () async {
                                  await _tryGoBack();
                                },
                                child: SizedBox(
                                  width: 40,
                                  child: Icon(
                                    Icons.arrow_back_ios_outlined,
                                    color: _webViewProvider.returnBackPagesNumber() == 0 ? Colors.grey : Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                splashColor: Colors.blueGrey,
                                onTap: () async {
                                  await _tryGoForward();
                                },
                                child: SizedBox(
                                  width: 40,
                                  child: Icon(
                                    Icons.arrow_forward_ios_outlined,
                                    color: _webViewProvider.returnForwardPagesNumber() == 0
                                        ? Colors.grey
                                        : Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      const SizedBox.shrink(),
                  ],
                ),
              );
            },
          ),
        ),
        actions: _isChainingBrowser
            ? _chainingActionButtons()
            : <Widget>[
                _crimesMenuIcon(),
                _quickItemsMenuIcon(),
                if (!_settingsProvider.removeTravelQuickReturnButton) _travelHomeIcon(),
                _vaultsPopUpIcon(),
                _tradesMenuIcon(),
                _vaultOptionsIcon(),
                _bazaarFillIcon(),
                _cityMenuIcon(),
                if (_chatIconShown) _hideChatIcon() else const SizedBox.shrink(),
                _reloadIcon(),
              ],
      ),
    );
  }

  void _toggleMemoryWidget() {
    _showMemoryWidget = !_showMemoryWidget;
    setState(() {});
  }

  Widget _reloadIcon() {
    return _settingsProvider.browserRefreshMethod != BrowserRefreshSetting.pull
        ? BrowserReloadButton(
            isReloading: _reloadInProgress,
            color: _webViewProvider.bottomBarStyleEnabled ? _themeProvider.mainText : Colors.white,
            onPressed: _reloadWithFeedback,
          )
        : const SizedBox.shrink();
  }

  void _logRecovery(String message) {
    if (Platform.isWindows) return;
    try {
      FirebaseCrashlytics.instance.log(message);
    } catch (_) {}
  }

  void _reloadForRecovery(String url) {
    if (_restoreScrollAfterRebuild) {
      _scrollX = widget.restoreScrollX ?? 0;
      _scrollY = widget.restoreScrollY ?? 0;
      _scrollAfterLoad = true;
    }
    try {
      webViewController?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
    } catch (_) {
      _recovery?.onLoadFailure("load_threw");
    }
  }

  Future<void> _captureTabSnapshot() async {
    if (!Platform.isAndroid || !_settingsProvider.browserRecoveryOverlayActive) return;
    final InAppWebViewController? controller = webViewController;
    if (controller == null || _isParked || (_recovery?.active ?? false)) return;
    if (!_webViewProvider.isTabUidVisible(_tabUid)) return;
    // An off screen webview can return a blank frame
    if (!_webViewProvider.browserShowInForeground && !_webViewProvider.webViewSplitActive) return;
    if (_currentUrl.isEmpty || _currentUrl == _blankUrl) return;

    try {
      final Uint8List? shot = await controller.takeScreenshot(
        screenshotConfiguration: ScreenshotConfiguration(compressFormat: CompressFormat.JPEG, quality: 60),
      );
      if (shot == null || shot.isEmpty) return;
      // The app came back while the capture was running
      if (!mounted || !_backgroundSnapshotRequested) return;
      _webViewProvider.storeTabSnapshot(_tabUid, shot);
    } catch (_) {}
  }

  void _onChatScreen() {
    if (pdaChat().windows.screenOpen.value) _browserUnderChat = mounted && ModalRoute.of(context)?.isCurrent == true;
  }

  bool get _chainWebAllowed =>
      Get.isRegistered<ChainStatusController>() && Get.find<ChainStatusController>().webLiveAllowed;

  // Only the chat may cover it
  bool get _chainWebOnScreen {
    if (!isTornHost(Uri.tryParse(_currentUrl)?.host)) return false;
    if (!mounted || WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return false;
    if (Get.find<PipController>().inPip.value || !_webViewProvider.isTabUidOnScreen(_tabUid)) return false;
    return ModalRoute.of(context)?.isCurrent == true || (pdaChat().windows.screenOpen.value && _browserUnderChat);
  }

  // Null when it can't be checked
  Future<Map<String, dynamic>?> probeBlankPage() async {
    final InAppWebViewController? controller = webViewController;
    if (!Platform.isAndroid || !mounted || controller == null || _isParked || (_recovery?.active ?? false)) {
      return null;
    }
    if (!_webViewProvider.isTabUidVisible(_tabUid)) return null;
    if (_loadStopTime == null || DateTime.now().difference(_loadStopTime!).inSeconds < 3) return null;
    final String host = Uri.tryParse(_currentUrl)?.host ?? "";
    if (host != "www.torn.com") return null;
    // Skip under dialogs or sheets
    if (ModalRoute.of(context)?.isCurrent == false) return null;
    final RenderObject? box = _webViewAreaKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final double ratio = MediaQuery.devicePixelRatioOf(context);
    final Offset origin = box.localToGlobal(Offset.zero) * ratio;
    final Size size = box.size * ratio;

    try {
      final dynamic raw = await controller.evaluateJavascript(source: blankProbeJs).timeout(const Duration(seconds: 3));
      if (raw is! String || !mounted || !_webViewProvider.isTabUidVisible(_tabUid)) return null;
      final Map<String, dynamic> page = jsonDecode(raw);
      if (page["ready"] != "complete") return null;
      final List points = page["points"];
      final Map? native = await _nativeChannel.invokeMethod<Map>("probeWebViewPixels", {
        "left": origin.dx.round(),
        "top": origin.dy.round(),
        "width": size.width.round(),
        "height": size.height.round(),
        "points": [
          for (final point in points) ...[(point[0] as num).toDouble(), (point[1] as num).toDouble()],
        ],
      }).timeout(const Duration(seconds: 3));
      final List? pixels = native?["pixels"];
      if (native == null || pixels == null || pixels.length != points.length) return null;

      // Debug: __pdaSimulateBlank = N inverts pixels
      final bool simulate = kDebugMode && (page["sim"] ?? 0) > 0;
      var valid = 0;
      var failed = 0;
      final List<String> detail = [];
      for (var i = 0; i < points.length; i++) {
        final List? color = points[i][2];
        final List pixel = pixels[i];
        detail.add("${color ?? "-"}>$pixel");
        if (color == null) continue;
        valid++;
        final bool pageWhite = color.every((c) => (c as num) >= 248);
        final bool pixelWhite = pixel.every((c) => (c as num) > 252);
        if (!pageWhite && pixelWhite != simulate) failed++;
      }
      final int text = page["text"] ?? 0;
      return {
        "blank": blankPageDetected(text: text, valid: valid, failed: failed),
        "failed": failed,
        "valid": valid,
        "text": text,
        "graphicsMb": native["graphicsMb"] ?? -1,
        "host": host,
        "points": detail.join(" "),
        "simulated": simulate,
      };
    } catch (_) {
      return null;
    }
  }

  /// Armed as soon as the spinner shows, so a platform channel that never answers
  /// (dead renderer) can't leave the spinner running forever
  void _setReloadInProgress(bool value) {
    _reloadWatchdog?.cancel();
    _reloadWatchdog = null;

    if (!mounted) return;

    if (value) {
      _reloadWatchdog = Timer(const Duration(seconds: 15), () => _setReloadInProgress(false));
    }

    if (_reloadInProgress == value) return;
    setState(() {
      _reloadInProgress = value;
    });
  }

  /// The spinner is feedback, not a lock: a second tap while the page is still loading
  /// issues a fresh reload, which is what gets a stuck WebView moving again. Only the
  /// short async prologue (probe + scroll reads) is guarded against re-entry.
  Future<void> _reloadWithFeedback({bool showToast = false}) async {
    if (_reloadRequestActive) return;
    _reloadRequestActive = true;
    _setReloadInProgress(true);

    if (showToast) {
      BotToast.showText(
        text: "Reloading...",
        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
        contentColor: Colors.grey[600]!,
        duration: const Duration(seconds: 1),
        contentPadding: const EdgeInsets.all(10),
      );
    }

    try {
      var scrollCaptured = false;

      try {
        final controller = webViewController;
        if (controller == null) {
          throw StateError('WebView controller is not available');
        }

        // Check if the webview is active. A disposed controller throws; a hung one
        // times out instead of blocking the reload attempt below
        await controller.getUrl().timeout(_reloadProbeTimeout);

        if (!Platform.isWindows) {
          _scrollX = await controller.getScrollX().timeout(_reloadProbeTimeout);
          _scrollY = await controller.getScrollY().timeout(_reloadProbeTimeout);
          scrollCaptured = true;
        }
      } on FlutterError catch (e) {
        if (e.message.contains("was used after being disposed")) {
          _webViewProvider.rebuildUnresponsiveWebView(
            isChainingBrowser: _isChainingBrowser,
            chainingPayload: _chainingPayload,
            reason: "disposed_controller",
          );
          logToUser("Found crashed browser, trying to rebuild!", duration: 5);
          _setReloadInProgress(false);
          return;
        }
        // Any other platform error: still worth trying to reload, just without scroll restoration
        log('Reload probe failed: $e');
      } catch (e) {
        log('Reload probe failed: $e');
      }

      // Armed before reloading, so the load's own scroll reset can't overwrite the target
      if (scrollCaptured) _scrollAfterLoad = true;

      _reloadRequestActive = false;

      try {
        await _reload();
      } catch (e, stackTrace) {
        log('Failed to reload browser: $e', error: e, stackTrace: stackTrace);
        logToUser("Couldn't reload this page. Try again.", duration: 4);
        _setReloadInProgress(false);
      }
    } finally {
      _reloadRequestActive = false;
    }
  }

  Future<void> _goBackOrForward(DragEndDetails details) async {
    bool rightToLeft = details.primaryVelocity! < 0;
    bool leftToRight = details.primaryVelocity! > 0;

    if (rightToLeft) {
      _settingsProvider.browserReverseNavitagtionSwipe ? _tryGoBack() : _tryGoForward();
    } else if (leftToRight) {
      _settingsProvider.browserReverseNavitagtionSwipe ? _tryGoForward() : _tryGoBack();
    }
  }

  Future _tryGoBack() async {
    _webViewProvider.verticalMenuClose();

    // It's much more precise to use the native implementation (when not using tabs),
    // since onLoadStop and onLoadResource won't trigger always and need exceptions
    if (widget.useTabs) {
      _webViewProvider.tryGoBack();
    } else {
      final bool success = await webViewController!.canGoBack();
      if (success) {
        await webViewController!.goBack();
      }
    }
  }

  Future _tryGoForward() async {
    _webViewProvider.verticalMenuClose();
    if (widget.useTabs) {
      _webViewProvider.tryGoForward();
    } else {
      final bool success = await webViewController!.canGoForward();
      if (success) {
        await webViewController!.goForward();
      }
    }
  }

  Future<void> _maybeEnsureMinHeight(InAppWebViewController controller) async {
    if (!_settingsProvider.browserExtendHeightForKeyboard ||
        !_settingsProvider.browserExtendHeightForKeyboardRemoteConfigAllowed) {
      return;
    }

    if (_heightExtendInjected) return;

    _heightExtendInjected = true;

    await controller.evaluateJavascript(source: ensureMinDocumentHeightForKeyboardJS(minViewportMultiple: 1.5));
  }

  /// Note: several other modules are called in onProgressChanged, since it's
  /// faster. The ones here probably would not benefit from it.
  Future _assessGeneral(dom.Document? document) async {
    _assessBackButtonBehavior();
    _assessBazaarOwn();
    _assessBazaarOthers();
    _assessBarsRedirect();
    _assessProfileImagesHttps();
    _assessExitFullScreenScript();
    _assessProfileAgeToWords();
    _assessBugReportsWarning();
    if (document != null) _assessOldLoaderRedirect(document);
    await _assessCityShopBuy100();
    await _assessCityShopPurchaseHook();
  }

  // Only players with city shop alerts on and auto-pause enabled report purchases
  Future _assessCityShopPurchaseHook() async {
    if (!_currentUrl.contains('shops.php')) return;
    if (!await Prefs().getCityShopAutoPauseEnabled()) return;
    try {
      final profile = await FirestoreHelper().getUserProfile();
      if (profile?.cityShopRestockNotification != true) return;
    } catch (e) {
      return;
    }
    await webViewController?.evaluateJavascript(source: cityShopsPurchaseHookJS());
  }

  Future _assessCityShopBuy100() async {
    if (!_currentUrl.contains('shops.php') && !_currentUrl.contains('bigalgunshop.php')) {
      return;
    }

    if (!await Prefs().getCityShopsBuyMaxEnabled()) {
      return;
    }

    await webViewController?.evaluateJavascript(source: cityShopsBuy100JS());
  }

  Future _assessSectionsWithWidgets() async {
    bool anySectionTriggered = false;
    bool getItems = false;
    bool getCrimes = false;
    bool getGym = false;
    bool getCity = false;
    bool getTrades = false;
    bool getVault = false;
    bool getProfile = false;
    bool getAttack = false;
    bool getJail = false;
    bool getBounties = false;

    if ((isPersonalQuickItemsPage(_currentUrl) && !_quickItemsTriggered) ||
        (!isPersonalQuickItemsPage(_currentUrl) && _quickItemsTriggered)) {
      anySectionTriggered = true;
      getItems = true;
    }

    if ((_currentUrl.contains('crimes.php') && !_crimesTriggered) ||
        (!_currentUrl.contains('crimes.php') && _crimesTriggered)) {
      anySectionTriggered = true;
      getCrimes = true;
    }

    if ((_currentUrl.contains('gym.php') && !_gymTriggered) || (!_currentUrl.contains('gym.php') && _gymTriggered)) {
      anySectionTriggered = true;
      getGym = true;
    }

    if ((_currentUrl.contains('city.php') && !_cityTriggered) ||
        (!_currentUrl.contains('city.php') && (_cityTriggered || _cityIconActive))) {
      anySectionTriggered = true;
      getCity = true;
    }

    if (!_currentUrl.contains("trade.php") && _tradesTriggered) {
      // This is different to the others, here we call only so that trades is deactivated
      anySectionTriggered = true;
      getTrades = true;
    }

    if (!_currentUrl.contains("properties.php") && (_vaultTriggered || _vaultIconActive)) {
      // This is different to the others, here we call only so that properties is deactivated
      anySectionTriggered = true;
      getVault = true;
    }

    if (!_currentUrl.contains("jailview.php") && (_jailExpandable is JailWidget)) {
      // This is different to the others, here we call only so that jail is deactivated
      if (mounted) setState(() => _jailExpandable = const SizedBox.shrink());
    } else if (_currentUrl.contains("jailview.php") && (_jailExpandable is! JailWidget)) {
      // Note: jail is also in onResource. This will make sure jail activates correctly
      // in some devices
      getJail = true;
    }

    if (!_currentUrl.contains("bounties.php") && (_bountiesExpandable is BountiesWidget)) {
      // This is different to the others, here we call only so that bounties is deactivated
      if (mounted) setState(() => _bountiesExpandable = const SizedBox.shrink());
    } else if (_currentUrl.contains("bounties.php") && (_bountiesExpandable is! BountiesWidget)) {
      // Note: bounties is also in onResource. This will make sure bounties activates correctly
      // in some devices
      getBounties = true;
    }

    // Using a more direct call for OC NNB
    // The script handles repetitions and we handle how many times API are called
    _assessOCnnb(_currentUrl);

    if (_settingsProvider.extraPlayerInformation) {
      const profileUrl = 'torn.com/profiles.php?XID=';
      const profileUrl2 = 'torn.com/profiles.php?NID=';
      if (((!_currentUrl.contains(profileUrl) && !_currentUrl.contains(profileUrl2)) && _profileTriggered) ||
          ((_currentUrl.contains(profileUrl) || _currentUrl.contains(profileUrl2)) && !_profileTriggered) ||
          ((_currentUrl.contains(profileUrl) || _currentUrl.contains(profileUrl2)) &&
              _currentUrl != _lastProfileVisited)) {
        anySectionTriggered = true;
        getProfile = true;
      }

      const attackUrl = 'page.php?sid=attack&user2ID=';
      const attackUrl2 = 'loader2.php?sid=getInAttack&user2ID=';
      final onAttack = _currentUrl.contains(attackUrl) || _currentUrl.contains(attackUrl2);
      if ((!onAttack && _attackTriggered) ||
          (onAttack && (!_attackTriggered || _currentUrl != _lastProfileVisited))) {
        anySectionTriggered = true;
        getAttack = true;
      }
    }

    if (anySectionTriggered) {
      dom.Document doc;
      var pageTitle = "";
      final html = await webViewController!.getHtml();
      if (html == null) return;

      doc = parse(html);
      pageTitle = (await _getPageTitle(doc))!.toLowerCase();

      if (getItems) _assessQuickItems(pageTitle);
      if (getCrimes) _assessCrimes(pageTitle);
      if (getGym) _assessGym(pageTitle);
      if (getCity) _assessCity(doc, pageTitle);
      if (getTrades) _decideIfCallTrades(doc: doc, pageTitle: pageTitle);
      if (getVault) _assessVault(doc: doc, pageTitle: pageTitle);
      if (getProfile) _assessProfileAttack(document: doc, pageTitle: pageTitle);
      if (getAttack) _assessProfileAttack(document: doc, pageTitle: pageTitle);
      if (getJail) _assessJail(doc);
      if (getBounties) _assessBounties(doc);
    }
  }

  void _resetSectionsWithWidgets() {
    if (_currentUrl.contains('item.php') && _quickItemsTriggered) {
      _crimesTriggered = false;
      _gymTriggered = false;
      _vaultTriggered = false;
      _cityTriggered = false;
      _tradesTriggered = false;
      _profileTriggered = false;
      _attackTriggered = false;
    } else if (_currentUrl.contains('crimes.php') && _crimesTriggered) {
      _quickItemsTriggered = false;
      _gymTriggered = false;
      _vaultTriggered = false;
      _cityTriggered = false;
      _tradesTriggered = false;
      _profileTriggered = false;
      _attackTriggered = false;
    } else if (_currentUrl.contains('gym.php') && _gymTriggered) {
      _crimesTriggered = false;
      _quickItemsTriggered = false;
      _vaultTriggered = false;
      _cityTriggered = false;
      _tradesTriggered = false;
      _profileTriggered = false;
      _attackTriggered = false;
    } else if (_currentUrl.contains('properties.php') && _vaultTriggered) {
      _crimesTriggered = false;
      _gymTriggered = false;
      _quickItemsTriggered = false;
      _cityTriggered = false;
      _tradesTriggered = false;
      _profileTriggered = false;
      _attackTriggered = false;
    } else if (_currentUrl.contains('city.php') && _cityTriggered) {
      _crimesTriggered = false;
      _gymTriggered = false;
      _vaultTriggered = false;
      _quickItemsTriggered = false;
      _tradesTriggered = false;
      _profileTriggered = false;
      _attackTriggered = false;
    } else if (_currentUrl.contains("trade.php") && _tradesTriggered) {
      _crimesTriggered = false;
      _gymTriggered = false;
      _vaultTriggered = false;
      _quickItemsTriggered = false;
      _cityTriggered = false;
      _profileTriggered = false;
      _attackTriggered = false;
    } else if ((_currentUrl.contains("torn.com/profiles.php?XID=") ||
            _currentUrl.contains("torn.com/profiles.php?NID=")) &&
        _profileTriggered) {
      _crimesTriggered = false;
      _gymTriggered = false;
      _vaultTriggered = false;
      _quickItemsTriggered = false;
      _tradesTriggered = false;
      _cityTriggered = false;
      _attackTriggered = false;
    } else if ((_currentUrl.contains("loader.php?sid=attack&user2ID=") ||
            _currentUrl.contains("page.php?sid=attack&user2ID=") ||
            _currentUrl.contains("loader2.php?sid=getInAttack&user2ID=")) &&
        _attackTriggered) {
      _crimesTriggered = false;
      _gymTriggered = false;
      _vaultTriggered = false;
      _quickItemsTriggered = false;
      _tradesTriggered = false;
      _cityTriggered = false;
      _profileTriggered = false;
    } else {
      _crimesTriggered = false;
      _gymTriggered = false;
      _vaultTriggered = false;
      _quickItemsTriggered = false;
      _cityTriggered = false;
      _tradesTriggered = false;
      _profileTriggered = false;
      _attackTriggered = false;
    }
  }

  Future _assessBackButtonBehavior() async {
    // We show an X and close upon button press if
    //   - we are not moving to a place with a vault; or
    //   - we are not moving to items/armoury with an active chaining browser
    if ((!_currentUrl.contains('properties.php#/p=options&tab=vault') &&
            !_currentUrl.contains('factions.php?step=your#/tab=armoury&start=0&sub=donate') &&
            !_currentUrl.contains('companies.php#/option=funds')) &&
        (!_currentUrl.contains('items.php') && !_currentUrl.contains('factions.php') && !_isChainingBrowser)) {
      _backButtonPopsContext = true;
    }
    // However, if we come from Trades, we'll also change
    // the back button behavior to ensure we are returning to Trades
    else {
      final history = (await webViewController!.getCopyBackForwardList())!;
      // Check if we have more than a single page in history (otherwise we don't come from Trades)
      if (history.currentIndex! > 0) {
        if (history.list![history.currentIndex! - 1].url.toString().contains('trade.php')) {
          _backButtonPopsContext = false;
        }
      }
    }
  }

  /// This will try first with H4 (works for most Torn sections) and revert
  /// to the URL if it doesn't find anything
  /// [showTitle] show ideally only be set to true in onLoadStop
  /// URLs might show up while loading the page in onProgressChange
  Future<String?> _getPageTitle(dom.Document document, {bool showTitle = false}) async {
    String? title = '';

    dom.Element? h4 = document.querySelector(".content-title > h4");
    // Some desktop views might incorporate different elements for the title
    h4 ??= document.querySelector("[class^='titleContainer___'] h4");

    if (h4 != null) {
      title = cleanTabTitle(pda_parser.HtmlParser.fix(h4.innerHtml));
    }

    if (title.isEmpty && showTitle) {
      title = (await webViewController!.getTitle())!;
      if (title.contains(' |')) {
        title = title.split(' |')[0];
      }
    }

    // If title is missing, we only show the domain
    if (title.contains('https://www.')) {
      title = title.replaceAll('https://www.', '');
    } else if (title.contains('https://')) {
      title = title.replaceAll('https://', '');
    }

    if (title.toLowerCase().contains('error') || title.toLowerCase().contains('please validate')) {
      if (mounted) {
        setState(() {
          _pageTitle = 'Torn';
        });
      }
    } else {
      if (mounted && showTitle) {
        setState(() {
          _pageTitle = title;
        });
      }
    }
    return title;
  }

  Widget _travelHomeIcon() {
    if (!_travelAbroad) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          splashColor: Colors.blueGrey,
          child: Icon(
            Icons.home,
            color: _travelHomeIconTriggered
                ? Colors.orange
                : (_webViewProvider.bottomBarStyleEnabled ? _themeProvider.mainText : Colors.white),
          ),
          onTap: () async {
            if (!_travelHomeIconTriggered) {
              setState(() => _travelHomeIconTriggered = true);
              BotToast.showText(
                text: 'Tap again to travel back!',
                textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                contentColor: Colors.orange[800]!,
                duration: const Duration(seconds: 3),
                contentPadding: const EdgeInsets.all(10),
              );
              Future.delayed(const Duration(seconds: 3)).then((_) {
                if (mounted) setState(() => _travelHomeIconTriggered = false);
              });
            } else {
              await webViewController!.evaluateJavascript(source: travelReturnHomeJS());
              Future.delayed(const Duration(seconds: 3)).then((_) {
                if (mounted) setState(() => _travelHomeIconTriggered = false);
              });
            }
          },
        ),
      ),
    );
  }

  // CRIMES
  Future _assessCrimes(String pageTitle) async {
    if (mounted) {
      if (!pageTitle.contains('crimes')) {
        setState(() {
          _crimesController.expanded = false;
          _crimesActive = false;
        });
        return;
      }

      // Stops any successive calls once we are sure that the section is the
      // correct one. onLoadStop will reset this for the future.
      //
      if (_crimesTriggered) {
        return;
      }
      _crimesTriggered = true;

      setState(() {
        _crimesController.expanded = true;
        _crimesActive = true;
      });
    }
  }

  Widget _crimesMenuIcon() {
    if (_crimesActive) {
      return OpenContainer(
        transitionDuration: const Duration(milliseconds: 300),
        transitionType: ContainerTransitionType.fade,
        openBuilder: (BuildContext context, VoidCallback _) {
          return CrimesOptions();
        },
        closedElevation: 0,
        closedShape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(56 / 2))),
        closedColor: Colors.transparent,
        openColor: _themeProvider.canvas,
        closedBuilder: (BuildContext context, VoidCallback openContainer) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: SizedBox(
              height: 20,
              width: 20,
              child: Icon(
                MdiIcons.fingerprint,
                color: _webViewProvider.bottomBarStyleEnabled ? _themeProvider.mainText : Colors.white,
              ),
            ),
          );
        },
      );
    } else {
      return const SizedBox.shrink();
    }
  }

  // GYM
  Future _assessGym(String pageTitle) async {
    if (mounted) {
      if (!pageTitle.contains('gym')) {
        setState(() {
          _gymTriggered = false;
          _gymExpandable = const SizedBox.shrink();
        });
        return;
      }

      // Stops any successive calls once we are sure that the section is the
      // correct one. onLoadStop will reset this for the future.
      if (_gymTriggered) {
        return;
      }
      _gymTriggered = true;

      setState(() {
        _gymExpandable = const GymWidget();
      });
    }
  }

  // TRADES
  Future _assessTrades(dom.Document document, String pageTitle) async {
    final easyUrl = _currentUrl.replaceAll('#', '').replaceAll('/', '').split('&');

    // Try to get the page title after the section loads
    if (_currentUrl.contains('trade') && pageTitle.isEmpty) {
      await Future.delayed(const Duration(milliseconds: 1500));
      final html = await webViewController!.getHtml();
      document = parse(html);
      pageTitle = (await _getPageTitle(document))!.toLowerCase();
    }

    if (pageTitle.contains('trade') && _currentUrl.contains('trade.php')) {
      // Activate trades icon even before starting a trade, so that it can be deactivated
      if (mounted) {
        setState(() {
          _tradesIconActive = true;
        });
      }
      _lastTradeCallWasIn = true;
      if (!easyUrl[0].contains('step=initiateTrade') && !easyUrl[0].contains('step=view')) {
        if (_tradesFullActive) {
          _toggleTradesWidget(active: false);
        }
        return;
      }

      // This is a trade that was just finished (step=view instead of step=logview)
      // We hide the widget to avoid sides getting mixed up
      String? html = await webViewController!.getHtml();
      if (html != null && html.contains("The trade was accepted by")) {
        final nameBar = document.querySelector(".right .title-black")?.innerHtml ?? "";
        if (nameBar.contains("items traded")) {
          if (_tradesFullActive) {
            _toggleTradesWidget(active: false);
          }
          return;
        }
      }
    } else {
      if (_tradesFullActive) {
        _toggleTradesWidget(active: false);
      }
      if (mounted) {
        setState(() {
          _tradesIconActive = false;
        });
      }
      _lastTradeCallWasIn = false;
      return;
    }

    // We only get this once and if we are inside a trade
    // It's also in the callback from trades options
    if (!_tradesPreferencesLoaded) {
      _tradeCalculatorEnabled = await Prefs().getTradeCalculatorEnabled();
      _tradesPreferencesLoaded = true;
    }
    if (!_tradeCalculatorEnabled) {
      if (_tradesFullActive) {
        _toggleTradesWidget(active: false);
      }
      return;
    }

    String sellerName;
    int sellerId = 0;
    int tradeId;
    // Element containers
    List<dom.Element> leftMoneyElements;
    List<dom.Element> leftItemsElements;
    List<dom.Element> leftPropertyElements;
    List<dom.Element> leftSharesElements;
    List<dom.Element> rightMoneyElements;
    List<dom.Element> rightItemsElements;
    List<dom.Element> rightPropertyElements;
    List<dom.Element> rightSharesElements;

    // Because only the frame reloads, if we can't find anything
    // we'll wait 1 second, get the html again and query again
    final totalFinds = document.querySelectorAll(".color1 .left , .color2 .left , .color1 .right , .color2 .right");

    try {
      if (totalFinds.isEmpty) {
        await Future.delayed(const Duration(milliseconds: 1500));
        final updatedHtml = await webViewController!.getHtml();
        final updatedDoc = parse(updatedHtml);
        document = updatedDoc;
      }

      leftMoneyElements = document.querySelectorAll("#trade-container .left .color1 .name");
      leftItemsElements = document.querySelectorAll("#trade-container .left .color2 .name");
      leftPropertyElements = document.querySelectorAll("#trade-container .left .color3 .name");
      leftSharesElements = document.querySelectorAll("#trade-container .left .color4 .name");
      rightMoneyElements = document.querySelectorAll("#trade-container .right .color1 .name");
      rightItemsElements = document.querySelectorAll("#trade-container .right .color2 .name");
      rightPropertyElements = document.querySelectorAll("#trade-container .right .color3 .name");
      rightSharesElements = document.querySelectorAll("#trade-container .right .color4 .name");
      sellerName = document.querySelector(".right .title-black")?.innerHtml ?? "";

      final sellerIdString = document.querySelectorAll("#trade-container .log li .desc a");
      for (final html in sellerIdString) {
        final RegExp regId = RegExp("XID=([0-9]+)");
        final matches = regId.allMatches(html.attributes["href"]!);
        final id = int.parse(matches.elementAt(0).group(1)!);
        if (id != UserHelper.playerId) {
          sellerId = id;
          break;
        }
      }
    } catch (e) {
      return;
    }

    // Trade Id
    try {
      final RegExp regId = RegExp("&ID=([0-9]+)");
      final matches = regId.allMatches(_currentUrl);
      tradeId = int.parse(matches.elementAt(0).group(1)!);
    } catch (e) {
      tradeId = 0;
    }

    // Activate trades widget
    _toggleTradesWidget(active: true);

    // Initialize trades provider, which in turn feeds the trades widget
    if (!mounted) return;
    final tradesProvider = Provider.of<TradesProvider>(context, listen: false);
    tradesProvider.updateTrades(
      playerId: UserHelper.playerId,
      playerName: UserHelper.playerName,
      sellerName: sellerName,
      sellerId: sellerId,
      tradeId: tradeId,
      leftMoneyElements: leftMoneyElements,
      leftItemsElements: leftItemsElements,
      leftPropertyElements: leftPropertyElements,
      leftSharesElements: leftSharesElements,
      rightMoneyElements: rightMoneyElements,
      rightItemsElements: rightItemsElements,
      rightPropertyElements: rightPropertyElements,
      rightSharesElements: rightSharesElements,
      tornExchangeActiveRemoteConfig: _settingsProvider.tornExchangeEnabledStatusRemoteConfig,
    );
  }

  void _toggleTradesWidget({required bool active}) {
    if (active) {
      if (mounted) {
        setState(() {
          _tradesFullActive = true;
          _tradesExpandable = TradesWidget(themeProv: _themeProvider, webView: webViewController);
        });
      }
    } else {
      if (mounted) {
        setState(() {
          _tradesFullActive = false;
          _tradesExpandable = const SizedBox.shrink();
        });
      }
    }
  }

  Widget _vaultsPopUpIcon() {
    if (_tradesIconActive) {
      return PopupMenuButton<VaultsOptions>(
        icon: Icon(
          MdiIcons.cash100,
          color: _webViewProvider.bottomBarStyleEnabled ? _themeProvider.mainText : Colors.white,
        ),
        onSelected: _openVaultsOptions,
        itemBuilder: (BuildContext context) {
          return _popupOptionsChoices.map((VaultsOptions choice) {
            return PopupMenuItem<VaultsOptions>(
              value: choice,
              child: Row(children: [Text(choice.description!)]),
            );
          }).toList();
        },
      );
    } else {
      return const SizedBox.shrink();
    }
  }

  Future _openVaultsOptions(VaultsOptions choice) async {
    switch (choice.description) {
      case "Personal vault":
        _loadUrl("https://www.torn.com/properties.php#/p=options&tab=vault");
      case "Faction vault":
        _loadUrl("https://www.torn.com/factions.php?step=your#/tab=armoury&start=0&sub=donate");
      case "Company vault":
        _loadUrl("https://www.torn.com/companies.php#/option=funds");
      case "Personal vault (new tab)":
        _webViewProvider.addTab(url: "https://www.torn.com/properties.php#/p=options&tab=vault", openerTabUid: _tabUid);
      case "Faction vault (new tab)":
        _webViewProvider.addTab(
          url: "https://www.torn.com/factions.php?step=your#/tab=armoury&start=0&sub=donate",
          openerTabUid: _tabUid,
        );
      case "Company vault (new tab)":
        _webViewProvider.addTab(url: "https://www.torn.com/companies.php#/option=funds", openerTabUid: _tabUid);
    }
  }

  Widget _tradesMenuIcon() {
    if (_tradesIconActive) {
      return Showcase(
        key: _showCaseTradeOptions,
        title: 'Trading options!',
        description:
            '\nIf you are a trader, you can manage the different trading providers available in Torn PDA '
            'by tapping this icon (e.g.: Torn Exchange)!\n\nThere\'s also additional options available, '
            'such as detailed profit information.\n\nIf you prefer, you can also deactivate the whole Trade Calculator '
            'widget to gain some space.',
        targetPadding: const EdgeInsets.all(10),
        disableMovingAnimation: true,
        textColor: _themeProvider.mainText,
        tooltipBackgroundColor: _themeProvider.secondBackground,
        descTextStyle: const TextStyle(fontSize: 13),
        tooltipPadding: const EdgeInsets.all(20),
        child: OpenContainer(
          transitionDuration: const Duration(milliseconds: 300),
          transitionType: ContainerTransitionType.fade,
          openBuilder: (BuildContext context, VoidCallback _) {
            return TradesOptions(playerId: UserHelper.playerId, callback: _tradesPreferencesLoad);
          },
          closedElevation: 0,
          closedShape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(56 / 2))),
          closedColor: Colors.transparent,
          openColor: _themeProvider.canvas,
          closedBuilder: (BuildContext context, VoidCallback openContainer) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: SizedBox(
                height: 20,
                width: 20,
                child: Icon(
                  MdiIcons.accountSwitchOutline,
                  color: _webViewProvider.bottomBarStyleEnabled ? _themeProvider.mainText : Colors.white,
                ),
              ),
            );
          },
        ),
      );
    } else {
      return const SizedBox.shrink();
    }
  }

  Future _tradesPreferencesLoad() async {
    _tradeCalculatorEnabled = await Prefs().getTradeCalculatorEnabled();
    _decideIfCallTrades();
  }

  // Avoid continuous calls to trades from different activators
  Future _decideIfCallTrades({dom.Document? doc, String pageTitle = ""}) async {
    final now = DateTime.now();
    final diff = now.difference(_lastTradeCall);
    if (diff.inSeconds > 1 || !_lastTradeCallWasIn) {
      _lastTradeCall = now;

      // Call trades. If we come from onProgressChanged we already have document
      // and title (quicker). Otherwise, we need to get them (if we come from trade options)
      if (mounted) {
        if (doc != null && pageTitle.isNotEmpty) {
          _assessTrades(doc, pageTitle);
        } else {
          _currentUrl = (await webViewController!.getUrl()).toString();
          final html = await webViewController!.getHtml();
          final d = parse(html);
          final t = (await _getPageTitle(d))!.toLowerCase();
          _assessTrades(d, t);
        }
      }
    }
  }

  // PROPERTIES
  Future _assessVault({dom.Document? doc, String pageTitle = "", bool fromReassess = false}) async {
    if (!pageTitle.toLowerCase().contains('properties')) {
      setState(() {
        _vaultIconActive = false;
        _vaultExpandable = const SizedBox.shrink();
      });
      return;
    }

    setState(() {
      _vaultIconActive = true;
    });

    // We only get this once and if we are inside the vault
    // It's also in the callback from vault options
    if (!_vaultPreferencesLoaded) {
      await _reassessVault();
      _vaultPreferencesLoaded = true;
    }

    if (!_vaultEnabled) {
      setState(() {
        _vaultExpandable = const SizedBox.shrink();
      });
      return;
    }

    // Stops any successive calls
    if (_vaultTriggered) return;
    _vaultTriggered = true;

    // Prevents double activation because onLoadResource triggers twice when the vault loads for the
    // first time, with one activation coming from reassessVault() and resetting _vaultTriggered
    if (fromReassess && DateTime.now().difference(_vaultTriggeredTime).inSeconds < 3) return;
    _vaultTriggeredTime = DateTime.now();

    // Android should get all elements every time, as it takes 100ms to load. iOS loads at the
    // very beginning and might need a few tries. So we give 5 seconds.
    List<dom.Element>? allTransactions;
    for (var i = 0; i < 10; i++) {
      if (!mounted) break;
      allTransactions = doc!.querySelectorAll("ul.vault-trans-list > li:not(.title)");
      if (allTransactions.isNotEmpty) {
        break;
      } else {
        await Future.delayed(const Duration(milliseconds: 500));
        if (!mounted) break;
        final updatedHtml = await webViewController!.getHtml();
        doc = parse(updatedHtml);
      }
    }

    if (allTransactions!.isEmpty) {
      _vaultDetected = false;
      return;
    } else {
      _vaultDetected = true;
    }

    // Activate the vault widget itself. UniqueKey so that we load a new widget when values change
    setState(() {
      _vaultExpandable = VaultWidget(key: UniqueKey(), vaultHtml: allTransactions, playerId: UserHelper.playerId);
    });
  }

  Widget _vaultOptionsIcon() {
    if (_vaultIconActive) {
      return OpenContainer(
        transitionDuration: const Duration(milliseconds: 300),
        transitionType: ContainerTransitionType.fade,
        openBuilder: (BuildContext context, VoidCallback _) {
          return VaultOptionsPage(vaultDetected: _vaultDetected, callback: _reassessVault);
        },
        closedElevation: 0,
        closedShape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(56 / 2))),
        closedColor: Colors.transparent,
        openColor: _themeProvider.canvas,
        closedBuilder: (BuildContext context, VoidCallback openContainer) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: SizedBox(
              height: 20,
              width: 20,
              child: Icon(
                MdiIcons.safeSquareOutline,
                color: _webViewProvider.bottomBarStyleEnabled ? _themeProvider.mainText : Colors.white,
              ),
            ),
          );
        },
      );
    } else {
      return const SizedBox.shrink();
    }
  }

  Future _reassessVault() async {
    if (!mounted) return;
    _vaultEnabled = await Prefs().getVaultEnabled();
    // Reset _vaultTriggered so that we can call _assessVault() again
    _vaultTriggered = false;
    final html = await webViewController!.getHtml();
    final document = parse(html);
    final pageTitle = (await _getPageTitle(document))!.toLowerCase();
    _assessVault(doc: document, pageTitle: pageTitle, fromReassess: true);
  }

  // CITY
  Future _assessCity(dom.Document document, String pageTitle) async {
    if (!pageTitle.contains('city') || pageTitle.contains('raceway')) {
      _cityPdaMap.leave();
      setState(() {
        _cityIconActive = false;
        _cityExpandable = const SizedBox.shrink();
      });
      return;
    }

    setState(() {
      _cityIconActive = true;
    });

    // Stops any successive calls
    if (_cityTriggered) {
      return;
    }
    _cityTriggered = true;
    unawaited(_cityPdaMap.syncEarlyHide());

    // We only get this once and if we are inside the city
    // It's also in the callback from city options
    if (!_cityPreferencesLoaded) {
      await _cityPreferencesLoad(init: true);
      _cityPreferencesLoaded = true;
    }

    final mapOff = await Prefs().getDisableTerritoryMap();
    final showButton = !mapOff && await Prefs().getCityShowPdaMapButton();
    _cityPdaMap.finderOn = _cityEnabled;
    if (!_cityEnabled && !showButton && (mapOff || !await Prefs().getCityOpensPdaMap())) {
      // May be hidden by an old script
      await _cityPdaMap.showTornMap();
      setState(() {
        _cityExpandable = const SizedBox.shrink();
      });
      return;
    }

    _cityPdaMap.mapClean = _cityEnabled && await Prefs().getCityMapCleanView();
    final pdaMapFirst = await _cityPdaMap.hideForArrival();

    // The new map renders items on a Leaflet canvas (no DOM element per item),
    // so we read the item IDs from the live map instead of parsing the page HTML.
    //
    // We retry several times and allow the map to load. If the user lands in the city list, this will
    // also trigger and the user will have 30 seconds to load the map (after that, only reloading
    // or browsing out/in of city will force a reload)
    final mapItemsList = <String>[];
    var mapReady = false;
    for (var i = 0; i < 30; i++) {
      if (!mounted) break;
      // Without the finder, only wait for the map
      final dynamic jsResult = await webViewController!.evaluateJavascript(
        source: _cityEnabled ? highlightCityItemsJS() : cityMapRectJS(),
      );
      final resultStr = jsResult?.toString() ?? "";
      if (resultStr.isEmpty || resultStr == "NOT_READY") {
        await Future.delayed(const Duration(seconds: 1));
        continue;
      }
      try {
        final decoded = jsonDecode(resultStr);
        if (decoded is List) {
          for (final id in decoded) {
            mapItemsList.add(id.toString());
          }
        }
        mapReady = true;
        break;
      } catch (_) {
        await Future.delayed(const Duration(seconds: 1));
      }
    }

    if (!mapReady) {
      // Set false so that the page can be reloaded if city widget didn't load
      _cityTriggered = false;
      if (pdaMapFirst || _cityPdaMap.active) await _cityPdaMap.showTornMap();
      return;
    }

    if (!pdaMapFirst && !_cityPdaMap.active) {
      await webViewController?.evaluateJavascript(source: cityMapCleanJS(hidden: _cityPdaMap.mapClean));
    }

    // Nothing waits for the API
    if (_cityEnabled) unawaited(_cityPdaMap.prices.load(mapItemsList));
    await _showCityWidget(showButton);
  }

  Future<List<Item>> _fetchCityItems() async {
    final dynamic apiResponse = await ApiCallsV1.getItems();
    if (apiResponse is! ItemsModel) throw StateError('items unavailable');
    apiResponse.items!.forEach((key, value) {
      // Assign correct ids
      value.id = key;
    });
    return apiResponse.items!.values.toList();
  }

  Future<void> _showCityWidget(bool showButton) async {
    if (!mounted) return;
    // Show only if still on city when data arrives, checking the URL not _cityTriggered
    // (that flag gets transiently reset by URL churn on a fresh direct-open load)
    if (!_currentUrl.contains('city.php')) {
      _cityPdaMap.leave();
      setState(() {
        _cityExpandable = const SizedBox.shrink();
      });
      return;
    }
    setState(() {
      _cityExpandable = CityWidget(
        pdaMap: _cityPdaMap,
        pdaMapButton: _cityPdaMapButton,
        showFinder: _cityEnabled,
        showButton: showButton,
      );
    });
    await _cityPdaMap.arrive();
  }

  Widget _cityMenuIcon() {
    if (_cityIconActive) {
      return OpenContainer(
        transitionDuration: const Duration(milliseconds: 300),
        transitionType: ContainerTransitionType.fade,
        openBuilder: (BuildContext context, VoidCallback _) {
          return CityOptions(callback: _cityPreferencesLoad);
        },
        closedElevation: 0,
        closedShape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(56 / 2))),
        closedColor: Colors.transparent,
        openColor: _themeProvider.canvas,
        closedBuilder: (BuildContext context, VoidCallback openContainer) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
            child: SizedBox(
              height: 20,
              width: 20,
              child: Icon(
                MdiIcons.cityVariantOutline,
                color: _webViewProvider.bottomBarStyleEnabled ? _themeProvider.mainText : Colors.white,
              ),
            ),
          );
        },
      );
    } else {
      return const SizedBox.shrink();
    }
  }

  Future _cityPreferencesLoad({bool init = false}) async {
    _cityEnabled = await Prefs().getCityEnabled();
    // Reset city so that it can be assessed again
    _cityTriggered = false;
    // Do not reload upon first city activation, otherwise we get a reload glitch. Do it only
    // after we have activated/deactivated the city
    if (!init) {
      await _cityPdaMap.syncEarlyHide();
      await _reload();
    }
  }

  // BAZAAR (OWN)
  Future _assessBazaarOwn() async {
    final easyUrl = _currentUrl.replaceAll('#', '');
    if (easyUrl.contains('bazaar.php/add')) {
      _bazaarActiveOwn = true;
    } else {
      _bazaarActiveOwn = false;
    }
  }

  // BAZAAR (OTHERS)
  Future _assessBazaarOthers() async {
    final easyUrl = _currentUrl.replaceAll('#', '');
    if (easyUrl.contains('bazaar.php?userId=')) {
      await webViewController!.evaluateJavascript(source: addOthersBazaarFillButtonsJS());
    }
  }

  Widget _bazaarFillIcon() {
    if (_bazaarActiveOwn) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: 8.0, vertical: _webViewProvider.bottomBarStyleEnabled ? 0 : 20),
        child: GestureDetector(
          onTap: () async {
            _bazaarFillActive
                ? await webViewController!.evaluateJavascript(source: removeOwnBazaarFillButtonsJS())
                : await webViewController!.evaluateJavascript(source: addOwnBazaarFillButtonsJS());

            if (mounted) {
              setState(() {
                _bazaarFillActive ? _bazaarFillActive = false : _bazaarFillActive = true;
              });
            }
          },
          child: Text(
            "FILL",
            style: TextStyle(
              color: _bazaarFillActive
                  ? Colors.yellow[600]
                  : _webViewProvider.bottomBarStyleEnabled
                  ? _themeProvider.mainText
                  : Colors.white,
              fontSize: 12,
            ),
          ),
        ),
      );
    } else {
      return const SizedBox.shrink();
    }
  }

  // QUICK ITEMS
  Future _assessQuickItems(String pageTitle) async {
    if (mounted) {
      // Html may be from the previous page
      if (!pageTitle.contains('items') || !isPersonalQuickItemsPage(_currentUrl)) {
        setState(() {
          _quickItemsController.expanded = false;
          _quickItemsActive = false;
          _quickItemsTriggered = false;
        });
        return;
      }

      // Stops any successive calls once we are sure that the section is the
      // correct one. onLoadStop will reset this for the future.
      // Otherwise we would call the API every time onProgressChanged ticks
      if (_quickItemsTriggered) {
        return;
      }
      _quickItemsTriggered = true;

      final quickItemsProvider = context.read<QuickItemsProvider>();
      quickItemsProvider.loadItems();

      setState(() {
        _quickItemsController.expanded = true;
        _quickItemsActive = true;
      });
    }
  }

  // QUICK ITEMS
  Future _assessFactionQuickItems({bool deactivate = false}) async {
    if (mounted) {
      if (deactivate || !isFactionQuickItemsPage(_currentUrl)) {
        setState(() {
          _quickItemsFactionController.expanded = false;
          _quickItemsFactionActive = false;
          _quickItemsFactionTriggered = false;
        });
        return;
      }

      // Stops any successive calls once we are sure that the section is the
      // correct one. onLoadStop will reset this for the future.
      // Otherwise we would call the API every time onProgressChanged ticks
      if (_quickItemsFactionTriggered) {
        return;
      }
      _quickItemsFactionTriggered = true;

      final quickItemsProviderFaction = context.read<QuickItemsProviderFaction>();
      quickItemsProviderFaction.loadItems();

      setState(() {
        _quickItemsFactionController.expanded = true;
        _quickItemsFactionActive = true;
      });
    }
  }

  Widget _quickItemsMenuIcon() {
    if (_quickItemsActive || _quickItemsFactionActive) {
      return OpenContainer(
        transitionDuration: const Duration(milliseconds: 300),
        transitionType: ContainerTransitionType.fade,
        openBuilder: (BuildContext context, VoidCallback _) {
          return QuickItemsOptions(isFaction: _quickItemsFactionActive);
        },
        closedElevation: 0,
        closedShape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(56 / 2))),
        closedColor: Colors.transparent,
        openColor: _themeProvider.canvas,
        closedBuilder: (BuildContext context, VoidCallback openContainer) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: SizedBox(
              height: 20,
              width: 20,
              child: Image.asset(
                'images/icons/quick_items.png',
                color: _webViewProvider.bottomBarStyleEnabled ? _themeProvider.mainText : Colors.white,
              ),
            ),
          );
        },
      );
    } else {
      return const SizedBox.shrink();
    }
  }

  void _assessProfileAgeToWords() {
    if (_currentUrl.contains("www.torn.com/profiles.php?")) {
      webViewController?.evaluateJavascript(source: ageToWordsOnProfile());
    }
  }

  void _assessBugReportsWarning() {
    if (_currentUrl.contains("forums.php#/p=newthread&f=19&b=0&a=0") && !_bugReportsWarningPrompted) {
      _bugReportsWarningPrompted = true;
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text("WARNING"),
          content: Scrollbar(
            controller: _scrollControllerBugsReport,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _scrollControllerBugsReport,
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Torn PDA is a third-party application, and is not developed by Torn."),
                    const SizedBox(height: 10),
                    const Text(
                      "Please do not report PDA bugs here, as they will be closed by Torn staff. Any bugs "
                      "caused by the app should be reported to the developers via one of the buttons at"
                      "the bottom.",
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Make sure that you have tested in "
                      "${Platform.isIOS ? "Safari" : "your system browser"}"
                      " first to see whether the issue persists. If you're not sure, reach out to us below.",
                    ),
                    const SizedBox(height: 30),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          child: const Text("Forum Thread"),
                          onPressed: () {
                            _loadUrl("https://www.torn.com/forums.php#/p=threads&f=67&t=16163503");
                            Navigator.of(context).pop();
                          },
                        ),
                        TextButton(
                          child: const Text("Discord"),
                          onPressed: () =>
                              launchUrl(Uri.parse("https://discord.gg/vyP23kJ"), mode: LaunchMode.externalApplication),
                        ),
                        TextButton(child: const Text("Close"), onPressed: () => Navigator.of(context).pop()),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
  }

  void _assessOldLoaderRedirect(dom.Document document) {
    if (!_currentUrl.contains("loader.php")) return;
    if (document.outerHtml.contains("Please use the new endpoints instead (page.php).")) {
      try {
        final newUrl = _currentUrl.replaceFirst("loader.php", "page.php");
        BotToast.showText(text: "Redirecting to Torn's updated loader (page.php)...");
        _loadUrl(newUrl);
      } on Exception catch (e) {
        logToUser("Failed to redirect to new loader: $e");
        BotToast.showText(text: "Failed to redirect to Torn's updated loader.", backgroundColor: Colors.red);
      }
    }
  }

  // ASSESS PROFILES
  Future _assessProfileAttack({required dom.Document document, String pageTitle = ""}) async {
    if (mounted) {
      if (!_currentUrl.contains('loader.php?sid=attack&user2ID=') &&
          !_currentUrl.contains("page.php?sid=attack&user2ID=") &&
          !_currentUrl.contains('loader2.php?sid=getInAttack&user2ID=') &&
          !_currentUrl.contains('torn.com/profiles.php?XID=') &&
          !_currentUrl.contains('torn.com/profiles.php?NID=')) {
        setState(() {
          _profileTriggered = false;
          _profileAttackWidget = const SizedBox.shrink();
        });
        return;
      }

      int userId = 0;

      if (_currentUrl.contains('torn.com/profiles.php?XID=') || _currentUrl.contains('torn.com/profiles.php?NID=')) {
        if (_profileTriggered && _currentUrl == _lastProfileVisited) {
          return;
        }
        _profileTriggered = true;
        _lastProfileVisited = _currentUrl;

        try {
          if (_currentUrl.contains('torn.com/profiles.php?XID=')) {
            final RegExp regId = RegExp(r"php\?XID=([0-9]+)");
            final matches = regId.allMatches(_currentUrl);

            userId = int.parse(matches.elementAt(0).group(1)!);

            setState(() {
              _profileAttackWidget = ProfileAttackCheckWidget(
                key: UniqueKey(),
                profileId: userId,
                apiKey: UserHelper.apiKey,
                profileCheckType: ProfileCheckType.profile,
                themeProvider: _themeProvider,
              );
            });
          } else if (_currentUrl.contains('torn.com/profiles.php?NID=')) {
            // When the URL is constructed with name instead of ID (e.g.: when the heart icon is pressed),
            // we capture the ID from the profile element, ensuring that it's besides the correct name

            final result = await WebViewUtils.waitForElement(
              webViewController: webViewController!,
              selector: 'a.profile-image-wrapper[href*="XID="]',
              maxSeconds: 6,
              intervalSeconds: 1,
              returnElements: true,
            );

            if (result == null) throw ("No html tag found");

            document = result['document'] as dom.Document;
            final elements = result['elements'] as List<dom.Element>;
            final anchor = elements.first;
            final match = RegExp(r"XID=([^&]+)").firstMatch(anchor.attributes['href']!)!;
            userId = int.parse(match.group(1)!);

            setState(() {
              _profileAttackWidget = ProfileAttackCheckWidget(
                key: UniqueKey(),
                profileId: userId,
                apiKey: UserHelper.apiKey,
                profileCheckType: ProfileCheckType.profile,
                themeProvider: _themeProvider,
              );
            });
          }
        } catch (e, trace) {
          log("Issue locating NID user ID: $e, $trace", name: "Profile Check");
          userId = 0;
        }
      } else if (_currentUrl.contains('loader.php?sid=attack&user2ID=') ||
          _currentUrl.contains("page.php?sid=attack&user2ID=") ||
          _currentUrl.contains('loader2.php?sid=getInAttack&user2ID=')) {
        if (_attackTriggered && _currentUrl == _lastProfileVisited) {
          return;
        }
        _attackTriggered = true;
        _lastProfileVisited = _currentUrl;

        try {
          final RegExp regId = RegExp("&user2ID=([0-9]+)");
          final matches = regId.allMatches(_currentUrl);
          userId = int.parse(matches.elementAt(0).group(1)!);
          setState(() {
            if (_settingsProvider.profileCheckAttackEnabled) {
              _profileAttackWidget = ProfileAttackCheckWidget(
                key: UniqueKey(),
                profileId: userId,
                apiKey: UserHelper.apiKey,
                profileCheckType: ProfileCheckType.attack,
                themeProvider: _themeProvider,
                onStatusFetched: _onAttackTargetStatus,
              );
            } else {
              _profileAttackWidget = const SizedBox.shrink();
              if (_settingsProvider.attackHospitalTimerEnabled) _fetchAttackTargetStatus(userId);
            }
          });
        } catch (e) {
          userId = 0;
        }
      }
    }
  }

  Future<void> _fetchAttackTargetStatus(int userId) async {
    final result = await ApiCallsV1.getOtherProfileBasic(playerId: userId.toString());
    if (result is BasicProfileModel) {
      _onAttackTargetStatus(result.status?.state, result.status?.until);
    }
  }

  void _onAttackTargetStatus(String? state, int? until) {
    if (!mounted || !_settingsProvider.attackHospitalTimerEnabled || state != "Hospital" || until == null) return;
    if (!_currentUrl.contains("sid=attack&user2ID=") && !_currentUrl.contains("sid=getInAttack&user2ID=")) return;
    webViewController?.evaluateJavascript(source: hospitalTimerJS(until: until));
  }

  Future _assessBarsRedirect() async {
    final inTorn = _currentUrl.contains("torn.com");
    if (inTorn) {
      webViewController?.evaluateJavascript(source: barsDoubleClickRedirectJS());
    }
  }

  void _assessProfileImagesHttps() {
    if (!Platform.isAndroid || !_currentUrl.contains("torn.com")) return;
    webViewController?.evaluateJavascript(
      source: oncePerDocument(RemoteSnippets.profileImagesHttps, profileImagesHttpsJS()),
    );
  }

  Future _assessExitFullScreenScript() async {
    final inTorn = _currentUrl.contains("torn.com");
    final isFullScreen = _webViewProvider.currentUiMode == UiMode.fullScreen;

    if (inTorn && isFullScreen && _settingsProvider.fullScreenHeaderDoubleTap) {
      webViewController?.evaluateJavascript(source: exitFullScreenOnHeaderDoubleClick(isIOS: Platform.isIOS));
    }
  }

  // HIDE CHAT
  bool get _chatIconShown => _webViewProvider.chatRemovalEnabledGlobal || pdaChat().session.compiled;

  Widget _hideChatIcon() {
    if (pdaChat().session.compiled) {
      return ChatIconButton(
        color: _webViewProvider.bottomBarStyleEnabled ? _themeProvider.mainText : Colors.white,
        hiddenInTab: _localChatRemovalActive,
        hiddenEverywhere: _webViewProvider.chatRemovalActiveGlobal,
        onHideInTab: setChatHidden,
        onHideEverywhere: _webViewProvider.setChatHiddenEverywhere,
        alwaysShown: _webViewProvider.chatRemovalEnabledGlobal,
        tabUid: _tabUid,
      );
    }
    if (!_localChatRemovalActive) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: GestureDetector(
          child: Icon(
            MdiIcons.chatOutline,
            color: _webViewProvider.bottomBarStyleEnabled ? _themeProvider.mainText : Colors.white,
          ),
          onTap: () async {
            webViewController!.evaluateJavascript(source: removeChatJS());
            _webViewProvider.reportChatRemovalChange(_tabUid, true, false);
            setState(() {
              _localChatRemovalActive = true;
            });
            _webViewProvider.verticalMenuClose();
          },
          onLongPress: () async {
            webViewController!.evaluateJavascript(source: removeChatJS());
            _webViewProvider.reportChatRemovalChange(_tabUid, true, true);
            setState(() {
              _localChatRemovalActive = true;
            });
            _webViewProvider.verticalMenuClose();

            BotToast.showText(
              crossPage: false,
              text: "Default chat hide enabled (new tabs)",
              textStyle: const TextStyle(fontSize: 14, color: Colors.white),
              contentColor: Colors.blue,
              duration: const Duration(seconds: 2),
              contentPadding: const EdgeInsets.all(10),
            );
          },
        ),
      );
    } else {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: GestureDetector(
          child: Icon(MdiIcons.chatRemoveOutline, color: Colors.orange[500]),
          onTap: () async {
            webViewController!.evaluateJavascript(source: restoreChatJS());
            _webViewProvider.reportChatRemovalChange(_tabUid, false, false);
            setState(() {
              _localChatRemovalActive = false;
            });
            _webViewProvider.verticalMenuClose();
          },
          onLongPress: () async {
            webViewController!.evaluateJavascript(source: restoreChatJS());
            _webViewProvider.reportChatRemovalChange(_tabUid, false, true);
            setState(() {
              _localChatRemovalActive = false;
            });
            _webViewProvider.verticalMenuClose();

            BotToast.showText(
              crossPage: false,
              text: "Default chat hide disabled",
              textStyle: const TextStyle(fontSize: 14, color: Colors.white),
              contentColor: Colors.grey[700]!,
              duration: const Duration(seconds: 2),
              contentPadding: const EdgeInsets.all(10),
            );
          },
        ),
      );
    }
  }

  Future _reload() async {
    if (webViewController == null) return;

    // Reset city so that it can be reloaded and icons don't disappear
    if (_cityTriggered) _cityTriggered = false;

    if (Platform.isAndroid || Platform.isWindows) {
      // Times out instead of hanging on a dead renderer; falls back to _currentUrl below
      final Uri? reloadUri = await webViewController!.getUrl().timeout(_reloadProbeTimeout, onTimeout: () => null);
      UnmodifiableListView<UserScript> scriptsToAdd = _userScriptsProvider.getCondSources(
        url: reloadUri?.toString() ?? _currentUrl,
        pdaApiKey: UserHelper.apiKey,
        time: UserScriptTime.start,
      );
      await _addUserScriptsAvoidDuplicates(scriptsToAdd);

      // DEBUG
      if (_debugScriptsInjection) {
        final addList = [];
        for (final s in scriptsToAdd) {
          addList.add(s.groupName);
        }
        log("Added scripts in Android reload: $addList");
      }

      webViewController!.reload();
    } else if (Platform.isIOS) {
      final currentURI = await webViewController!.getUrl().timeout(_reloadProbeTimeout, onTimeout: () => null);
      _loadUrl(currentURI?.toString() ?? _currentUrl);
    }
  }

  // Keeps the toast: the FAB and the tab menu can fire this while the reload icon
  // is off screen or disabled altogether (pull-to-refresh mode), so the spinner alone
  // would leave those paths without feedback
  Future reloadFromOutside() => _reloadWithFeedback(showToast: true);

  Future<void> openUrlDialog() async {
    _webViewProvider.verticalMenuClose();
    final url = await webViewController!.getUrl();
    return showWebviewDialog<void>(
      context: context,
      // iOS can dismiss immediately due to the opening gesture; keep the dialog open
      barrierDismissible: !Platform.isIOS,
      builder: (BuildContext context) {
        return WebviewUrlDialog(
          title: _pageTitle,
          url: url.toString(),
          inAppWebview: webViewController,
          callFindInPage: _activateFindInPage,
          webviewKey: widget.key,
          openDevTools: _openDevTools,
          onSoftCacheReset: _softCacheResetAndReload,
          onZoom: _showZoomPanel,
        );
      },
    );
  }

  // clearAllCache is HTTP cache only
  Future<void> _softCacheResetAndReload() async {
    if (webViewController == null) return;
    try {
      await InAppWebViewController.clearAllCache();
    } catch (e) {
      _softCacheToast('Could not clear the cache', success: false);
      return;
    }
    _softCacheToast('Cache cleared, reloading', success: true);
    await _reloadWithFeedback();
  }

  void _softCacheToast(String text, {required bool success}) {
    BotToast.showText(
      text: text,
      textStyle: const TextStyle(fontSize: 14, color: Colors.white),
      contentColor: success ? Colors.grey[600]! : Colors.red[700]!,
      duration: const Duration(seconds: 2),
      contentPadding: const EdgeInsets.all(10),
    );
  }

  void _showZoomPanel() {
    if (_zoomPanel != null) return;
    for (final tab in _webViewProvider.tabList) {
      tab.webViewKey?.currentState?._hideZoomPanel();
    }
    _zoomPanel = OverlayEntry(
      builder: (_) => Positioned(left: 0, right: 0, bottom: 0, child: BrowserZoomLivePanel(onClose: _hideZoomPanel)),
    );
    Overlay.of(context, rootOverlay: true).insert(_zoomPanel!);
  }

  void _hideZoomPanel() {
    _zoomPanel?.remove();
    _zoomPanel = null;
  }

  /// We use this to open the DevTools page from the webview, so that we can
  /// hide the dev tools sections from a few seconds and still have the parent mounted
  /// (the URL dialog should not be the parent or it would be in the way!)
  void _openDevTools() async {
    int initialTabIndex = 0;
    bool shouldReopen = true;

    do {
      if (!mounted) return;
      if (!_webViewProvider.browserShowInForeground) return;
      if (_webViewProvider.openSplitDevTools(_tabUid)) return;

      final result = await Navigator.of(context).push(
        MaterialPageRoute(
          settings: const RouteSettings(name: 'dev_tools'),
          builder: (context) => DevToolsMainPage(tabUid: _tabUid, initialIndex: initialTabIndex),
        ),
      );

      if (result is List && result.length == 2 && result[0] is int && result[1] is int) {
        final int seconds = result[0];
        initialTabIndex = result[1];
        shouldReopen = true;

        await Future.delayed(Duration(seconds: seconds));
      } else {
        shouldReopen = false;
      }
    } while (shouldReopen && mounted);
  }

  void openCloseChainWidgetFromOutside() {
    _chainWidgetController.expanded ? _chainWidgetController.expanded = false : _chainWidgetController.expanded = true;
  }

  void _activateFindInPage(bool wasFullScreenActive) {
    setState(() {
      _findInPageActive = true;
    });
    _wasFullScreenActiveWhenFindActivated = wasFullScreenActive;
    _findFocus.requestFocus();
  }

  void _findAll() {
    if (_findInteractionController == null) return;
    if (_findController.text.isNotEmpty) {
      setState(() {
        _findFirstSubmitted = true;
      });
      _findInteractionController.findAll(find: _findController.text);
    }
  }

  void _findNext({required bool forward}) {
    if (_findInteractionController == null) return;
    _findInteractionController.findNext(forward: forward);
    if (_findFocus.hasFocus) _findFocus.unfocus();
  }

  void onFindInputTextChange() {
    if (_findController.text != _findPreviousText) {
      setState(() {
        _findFirstSubmitted = false;
      });
    }
  }

  // Background tabs load too
  bool get _tabShown =>
      mounted &&
      (!widget.useTabs ||
          (_webViewProvider.isTabUidVisible(_tabUid) &&
              (_webViewProvider.browserShowInForeground || _webViewProvider.webViewSplitActive)));

  // ASSESS GYM AND HUNTING WARNINGS FOR ENERGY
  Future assessGymAndHuntingEnergyWarning(String targetUrl) async {
    if (!_tabShown) return;

    if (_assessGymAndHuntingEnergyWarningTriggerTime != null &&
        DateTime.now().difference(_assessGymAndHuntingEnergyWarningTriggerTime!).inSeconds < 2) {
      return;
    }
    _assessGymAndHuntingEnergyWarningTriggerTime = DateTime.now();

    if (!_settingsProvider.warnAboutExcessEnergy && !_settingsProvider.warnAboutChains) return;

    final easyUrl = targetUrl.replaceAll('#', '');
    if (easyUrl.contains('www.torn.com/gym.php') || easyUrl.contains('index.php?page=hunting')) {
      final stats = await ApiCallsV1.getBarsAndPlayerStatus();
      if (stats is BarsStatusCooldownsModel) {
        var message = "";
        if (stats.chain!.current! > 10 && stats.chain!.cooldown == 0) {
          message = 'Caution: your faction is chaining!';
        } else if (stats.energy!.current! >= _settingsProvider.warnAboutExcessEnergyThreshold) {
          message = 'Caution: high energy detected, you might be stacking!';
        }

        if (message.isNotEmpty && _tabShown) {
          if (widget.useTabs) {
            // This avoid repeated BotToast messages if several tabs are open to the gym
            _webViewProvider.showEnergyWarningMessage(message, widget.key);
          } else {
            BotToast.showText(
              crossPage: false,
              text: message,
              align: Alignment.center,
              textStyle: const TextStyle(fontSize: 14, color: Colors.white),
              contentColor: Colors.blue,
              contentPadding: const EdgeInsets.all(10),
            );
          }
        }
      }
    }
  }

  // ASSESS GYM AND HUNTING WARNINGS FOR ENERGY
  Future assessTravelAgencyEnergyNerveLifeWarning(String targetUrl) async {
    if (!_tabShown) return;

    if (_assessTravelAgencyEnergyNerveLifeWarningTriggerTime != null &&
        DateTime.now().difference(_assessTravelAgencyEnergyNerveLifeWarningTriggerTime!).inSeconds < 30) {
      return;
    }

    final easyUrl = targetUrl.replaceAll('#', '');
    if (easyUrl.contains('www.torn.com/travelagency.php') || easyUrl.contains('page.php?sid=travel')) {
      // Set trigger time early to prevent concurrent calls from also proceeding
      // (onLoadStart can fire multiple times during page load/redirects)
      _assessTravelAgencyEnergyNerveLifeWarningTriggerTime = DateTime.now();

      // Verify the "Travel Agency" title is actually present on the page
      // to avoid activation while traveling or visiting a foreign country
      bool foundTravelAgency = false;
      try {
        for (int attempt = 0; attempt < 5; attempt++) {
          await Future.delayed(const Duration(milliseconds: 500));
          if (!mounted) return;
          final html = await webViewController?.getHtml();
          if (html == null) continue;
          final document = parse(html);
          final h4Elements = document.querySelectorAll('h4');
          foundTravelAgency = h4Elements.any((e) => e.text.trim() == 'Travel Agency');
          if (foundTravelAgency) break;
        }
        if (!foundTravelAgency) return;
      } catch (e) {
        return;
      }

      final ocCall = _settingsProvider.travelOrganizedCrimeWarning ? ApiCallsV2.getUserOC2Crime_v2() : null;
      final stats = await ApiCallsV1.getBarsAndPlayerStatus();
      if (stats is! BarsStatusCooldownsModel) return;

      // Avoid then traveling or abroad
      final playerState = stats.status?.state;
      if (isTraveling(state: playerState) ||
          countryCheck(state: playerState, description: stats.status?.description) != "Torn") {
        return;
      }

      late final ToastificationItem wasteToast;
      final List<Widget> warnRows = [];
      final List<Widget> cooldownRows = [];

      final energyCheck = _settingsProvider.travelEnergyExcessWarning;
      if (energyCheck) {
        final energyMin = _settingsProvider.travelEnergyRangeWarningThreshold.start ~/ 10 * 10;
        final energyMax = _settingsProvider.travelEnergyRangeWarningThreshold.end ~/ 10 * 10;

        final energyCurrent = stats.energy!.current!;
        final energyMaxUser = stats.energy!.maximum!;

        final isMaxOverThreshold = energyMax >= 110;

        final energyMinThreshold = (energyMin / 100) * energyMaxUser;
        final energyMaxThreshold = isMaxOverThreshold ? double.infinity : (energyMax / 100) * energyMaxUser;

        if (energyCurrent >= energyMinThreshold && energyCurrent <= energyMaxThreshold) {
          warnRows.add(
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Image.asset('images/icons/map/gym.png', width: 24),
                        const SizedBox(width: 20),
                        Flexible(
                          child: Text(
                            'Energy is too high '
                            '(${energyMax <= 100 ? "$energyMin% - $energyMax%" : "> $energyMin%"})!',
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    child: Image.asset('images/icons/map/gym.png', width: 24, color: _themeProvider.mainText),
                    onTap: () {
                      _loadUrl("https://www.torn.com/gym.php");
                      toastification.dismiss(wasteToast);
                    },
                  ),
                ],
              ),
            ),
          );
        }
      }

      final nerveCheck = _settingsProvider.travelNerveExcessWarning;
      if (nerveCheck) {
        final nerveUserSelectedThreshold = _settingsProvider.travelNerveExcessWarningThreshold ~/ 10 * 10;
        final nerveCurrent = stats.nerve!.current!;
        final nerveMax = stats.nerve!.maximum!;
        final nerveWarningOnlyWhenAboveMax = nerveUserSelectedThreshold > 100;
        final nerveThresholdPercentage = (nerveUserSelectedThreshold / 100) * nerveMax;

        if ((nerveWarningOnlyWhenAboveMax && nerveCurrent > nerveMax) ||
            (!nerveWarningOnlyWhenAboveMax && nerveCurrent >= nerveThresholdPercentage)) {
          warnRows.add(
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Image.asset('images/icons/home/crimes.png', width: 24, color: Colors.red),
                        const SizedBox(width: 20),
                        Flexible(
                          child: Text(
                            'Nerve is too high '
                            '(${nerveUserSelectedThreshold ~/ 10 * 10 <= 100 ? "$nerveUserSelectedThreshold%" : "> max"})!',
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    child: Image.asset('images/icons/home/crimes.png', width: 24, color: _themeProvider.mainText),
                    onTap: () {
                      _loadUrl("https://www.torn.com/page.php?sid=crimes");
                      toastification.dismiss(wasteToast);
                    },
                  ),
                ],
              ),
            ),
          );
        }
      }

      final lifeCheck = _settingsProvider.travelLifeExcessWarning;
      if (lifeCheck) {
        final lifeUserSelectedThreshold = _settingsProvider.travelLifeExcessWarningThreshold ~/ 10 * 10;
        final lifeCurrent = stats.life!.current!;
        final lifeMax = stats.life!.maximum!;
        final lifeWarningOnlyWhenAboveMax = lifeUserSelectedThreshold > 100;
        final lifeThresholdPercentage = (lifeUserSelectedThreshold / 100) * lifeMax;

        if ((lifeWarningOnlyWhenAboveMax && lifeCurrent > lifeMax) ||
            (!lifeWarningOnlyWhenAboveMax && lifeCurrent >= lifeThresholdPercentage)) {
          warnRows.add(
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Image.asset('images/icons/heart.png', width: 24, color: Colors.blue),
                        const SizedBox(width: 20),
                        Flexible(
                          child: Text(
                            'Life is too high '
                            '(${lifeUserSelectedThreshold ~/ 10 * 10 <= 100 ? "$lifeUserSelectedThreshold%" : "> max"})!',
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      GestureDetector(
                        child: Icon(Icons.inventory_2_outlined, size: 24, color: _themeProvider.mainText),
                        onTap: () {
                          _loadUrl("https://www.torn.com/item.php#medical-items");
                          toastification.dismiss(wasteToast);
                        },
                      ),
                      if (stats.faction?.factionId != 0)
                        Row(
                          children: [
                            const SizedBox(width: 10),
                            GestureDetector(
                              child: Image.asset('images/icons/faction.png', width: 20, color: _themeProvider.mainText),
                              onTap: () {
                                _loadUrl(
                                  "https://www.torn.com/factions.php?step=your&type=1#/tab=armoury&start=0&sub=medical",
                                );
                                toastification.dismiss(wasteToast);
                              },
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }
      }

      final drugsCooldownCheck = _settingsProvider.travelDrugCooldownWarning;
      if (drugsCooldownCheck) {
        final drugThresholdSeconds = _settingsProvider.travelDrugCooldownWarningThreshold * 3600;
        if (stats.cooldowns!.drug! <= drugThresholdSeconds) {
          String drugWarningText;
          if (stats.cooldowns!.drug == 0) {
            drugWarningText = 'No drugs cooldown!';
          } else {
            final hours = stats.cooldowns!.drug! ~/ 3600;
            final minutes = (stats.cooldowns!.drug! % 3600) ~/ 60;
            drugWarningText = 'Drug cooldown: ${hours}h ${minutes}m remaining!';
          }
          cooldownRows.add(
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Image.asset('images/icons/cooldowns/drug5.png', width: 24, color: Colors.grey),
                        const SizedBox(width: 20),
                        Flexible(child: Text(drugWarningText)),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      GestureDetector(
                        child: Icon(Icons.inventory_2_outlined, size: 24, color: _themeProvider.mainText),
                        onTap: () {
                          _loadUrl("https://www.torn.com/item.php#drugs-items");
                          toastification.dismiss(wasteToast);
                        },
                      ),
                      if (stats.faction?.factionId != 0)
                        Row(
                          children: [
                            const SizedBox(width: 10),
                            GestureDetector(
                              child: Image.asset('images/icons/faction.png', width: 20, color: _themeProvider.mainText),
                              onTap: () {
                                _loadUrl(
                                  "https://www.torn.com/factions.php?step=your&type=1#/tab=armoury&start=0&sub=drugs",
                                );
                                toastification.dismiss(wasteToast);
                              },
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }
      }

      final boosterCooldownCheck = _settingsProvider.travelBoosterCooldownWarning;
      if (boosterCooldownCheck) {
        final thresholdSeconds = _settingsProvider.travelBoosterCooldownWarningThreshold * 3600;
        if (stats.cooldowns!.booster! <= thresholdSeconds) {
          String warningText;
          if (stats.cooldowns!.booster == 0) {
            warningText = 'No booster cooldown!';
          } else {
            final hours = stats.cooldowns!.booster! ~/ 3600;
            final minutes = (stats.cooldowns!.booster! % 3600) ~/ 60;
            warningText = 'Booster cooldown: ${hours}h ${minutes}m remaining!';
          }
          cooldownRows.add(
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Image.asset('images/icons/cooldowns/booster5.png', width: 24, color: Colors.grey),
                        const SizedBox(width: 20),
                        Flexible(child: Text(warningText)),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      GestureDetector(
                        child: Icon(Icons.inventory_2_outlined, size: 24, color: _themeProvider.mainText),
                        onTap: () {
                          _loadUrl("https://www.torn.com/item.php");
                          toastification.dismiss(wasteToast);
                        },
                      ),
                      if (stats.faction?.factionId != 0)
                        Row(
                          children: [
                            const SizedBox(width: 10),
                            GestureDetector(
                              child: Image.asset('images/icons/faction.png', width: 20, color: _themeProvider.mainText),
                              onTap: () {
                                _loadUrl("https://www.torn.com/factions.php?step=your&type=1#/tab=armoury&start=0");
                                toastification.dismiss(wasteToast);
                              },
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }
      }

      final walletMoneyCheck = _settingsProvider.travelWalletMoneyWarning;
      if (walletMoneyCheck) {
        if (stats.moneyOnhand != null && stats.moneyOnhand! < _settingsProvider.travelWalletMoneyWarningThreshold) {
          // Format threshold to show in the message
          final cash = formatBigNumbers(_settingsProvider.travelWalletMoneyWarningThreshold);
          warnRows.add(
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Icon(Icons.money, size: 24, color: Colors.green),
                        const SizedBox(width: 20),
                        Flexible(child: Text('Low on cash! (< $cash)')),
                      ],
                    ),
                  ),
                  if (stats.vaultAmount != null && stats.vaultAmount! > 0)
                    GestureDetector(
                      child: Icon(MdiIcons.safe, size: 24, color: _themeProvider.mainText),
                      onTap: () {
                        _loadUrl("https://www.torn.com/properties.php#/p=options&tab=vault");
                        toastification.dismiss(wasteToast);
                      },
                    ),
                ],
              ),
            ),
          );
        }
      }

      if (ocCall != null) {
        final ocResponse = await ocCall;
        final oc = checkOcBeforeTravel(
          crime: ocResponse?.organizedCrime,
          playerId: UserHelper.playerId,
          now: DateTime.now(),
          ticket: _settingsProvider.travelTicket ?? TravelTicket.private,
          reductionPercent: _settingsProvider.travelTimeReduction,
        );
        if (oc != null) {
          final hours = oc.untilReady.inHours;
          final minutes = oc.untilReady.inMinutes % 60;
          final readyText = oc.untilReady == Duration.zero
              ? "OC '${oc.name}' is ready, traveling now delays it!"
              : "OC '${oc.name}' ${oc.incomplete ? "could be ready" : "ready"} in ${hours}h ${minutes}m!";
          final fitsText = oc.fits.isEmpty
              ? "No round trip is back in time"
              : "Back in time: ${oc.fits.map(CountryHelper.getFullName).join(", ")}";
          warnRows.add(
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Icon(MdiIcons.accountGroup, size: 24, color: Colors.orange),
                        const SizedBox(width: 20),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(readyText),
                              if (oc.untilReady > Duration.zero)
                                Text(fitsText, style: const TextStyle(fontSize: 12)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  GestureDetector(
                    child: Icon(MdiIcons.accountGroup, size: 24, color: _themeProvider.mainText),
                    onTap: () {
                      _loadUrl("https://www.torn.com/factions.php?step=your#/tab=crimes");
                      toastification.dismiss(wasteToast);
                    },
                  ),
                ],
              ),
            ),
          );
        }
      }

      if (!_tabShown) {
        _assessTravelAgencyEnergyNerveLifeWarningTriggerTime = null;
        return;
      }
      if (warnRows.isNotEmpty || cooldownRows.isNotEmpty) {
        wasteToast = toastification.showCustom(
          autoCloseDuration: const Duration(seconds: 8),
          alignment: Alignment.center,
          builder: (BuildContext context, ToastificationItem holder) {
            return GestureDetector(
              onTap: () {
                toastification.dismiss(holder);
              },
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: _themeProvider.cardColor,
                  border: Border.all(color: Colors.orange.shade800, width: 2),
                ),
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    const Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            'This could be a waste!',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    ...warnRows,
                    if (warnRows.isNotEmpty && cooldownRows.isNotEmpty) const SizedBox(width: 50, child: Divider()),
                    ...cooldownRows,
                    const SizedBox(height: 20),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisSize: MainAxisSize.max,
                      children: [
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              TextButton(
                                onPressed: () {
                                  toastification.dismiss(holder);
                                },
                                child: Text("CLOSE", style: TextStyle(color: _themeProvider.mainText, fontSize: 10)),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12.0),
                                    side: BorderSide(color: _themeProvider.mainText, width: 1.0),
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  toastification.dismiss(holder);
                                  _settingsProvider.travelEnergyExcessWarning = false;
                                  _settingsProvider.travelNerveExcessWarning = false;
                                  _settingsProvider.travelLifeExcessWarning = false;
                                  _settingsProvider.travelDrugCooldownWarning = false;
                                  _settingsProvider.travelBoosterCooldownWarning = false;
                                  _settingsProvider.travelWalletMoneyWarning = false;
                                  _settingsProvider.travelOrganizedCrimeWarning = false;
                                },
                                child: Text("DISABLE", style: TextStyle(color: _themeProvider.mainText, fontSize: 10)),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12.0),
                                    side: BorderSide(color: _themeProvider.mainText, width: 1.0),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      }
    }
  }

  // JAIL
  void _assessJail(dom.Document doc) {
    // If it's the first time we enter (we have no jailModel) or if we are reentering (expandable is empty), we call
    // the widget and get values from shared preferences.
    if (_jailModel == null || _jailExpandable is! JailWidget) {
      setState(() {
        _jailExpandable = JailWidget(
          webview: webViewController,
          fireScriptCallback: _fireJailScriptCallback,
          playerName: UserHelper.playerName.toUpperCase(),
        );
      });
    }
    // Otherwise, we are changing pages or reloading. We just need to fire the script. Any changes in the script
    // while the widget is shown will be handled by the callback (which also triggers the script)
    else {
      _fireJailScriptCallback(_jailModel);
    }
  }

  void _fireJailScriptCallback(JailModel? jailModel) {
    if (jailModel == null) return;

    _jailModel = jailModel;
    webViewController!.evaluateJavascript(
      source: jailJS(
        filtersEnabled: _jailModel!.filtersEnabled,
        levelMin: _jailModel!.levelMin,
        levelMax: _jailModel!.levelMax,
        timeMin: _jailModel!.timeMin,
        timeMax: _jailModel!.timeMax,
        scoreMin: _jailModel!.scoreMin,
        scoreMax: _jailModel!.scoreMax,
        bailTicked: _jailModel!.bailTicked,
        bustTicked: _jailModel!.bustTicked,
        excludeSelf: _jailModel!.excludeSelf,
        excludeName: _jailModel!.excludeName,
      ),
    );
  }

  // BOUNTIES
  void _assessBounties(dom.Document doc) {
    // If it's the first time we enter (we have no bountiesModel) or if we are reentering (expandable is empty), we call
    // the widget and get values from shared preferences.
    if (_bountiesModel == null || _bountiesExpandable is! BountiesWidget) {
      setState(() {
        _bountiesExpandable = BountiesWidget(
          webview: webViewController,
          fireScriptCallback: _fireBountiesScriptCallback,
        );
      });
    }
    // Otherwise, we are changing pages or reloading. We just need to fire the script. Any changes in the script
    // while the widget is shown will be handled by the callback (which also triggers the script)
    else {
      _fireBountiesScriptCallback(_bountiesModel);
    }
  }

  void _fireBountiesScriptCallback(BountiesModel? bountiesModel) {
    if (bountiesModel == null) return;

    _bountiesModel = bountiesModel;
    webViewController!.evaluateJavascript(
      source: bountiesJS(levelMax: _bountiesModel!.levelMax, removeNotAvailable: _bountiesModel!.removeRed),
    );
  }

  // ORGANIZED CRIMES NNB
  Future<void> _assessOCnnb(String calledUrl) async {
    if (_settingsProvider.playerInOCv2) return;

    if (_settingsProvider.naturalNerveBarSource == NaturalNerveBarSource.off) return;

    if (!calledUrl.contains("factions.php?step=your") || !calledUrl.contains("/tab=crimes")) {
      if (_ocNnbTriggered) _ocNnbTriggered = false;
      if (_ocNnbController.expanded) {
        setState(() {
          _ocNnbController.expanded = false;
        });
      }
      return;
    }

    // API are protected by timing, and NNB script is protected by saved variable
    // But we also double check here to avoid several activations (prob. not necessary)
    if (_nnbTriggeredTime != null && DateTime.now().difference(_nnbTriggeredTime!).inSeconds < 2) return;
    _nnbTriggeredTime = DateTime.now();

    log(DateTime.now().toString());

    _ocNnbTriggered = true;
    setState(() {
      _ocNnbController.expanded = true;
    });

    String membersString = "{";
    try {
      if (_settingsProvider.naturalNerveBarSource == NaturalNerveBarSource.yata) {
        _ocSource = "YATA";

        YataMembersModel yataMembers;
        final t = await Prefs().getNaturalNerveYataTime();
        _yataTriggeredTime = DateTime.fromMillisecondsSinceEpoch(t);
        if (DateTime.now().difference(_yataTriggeredTime).inHours < 2) {
          final yataSaved = await Prefs().getNaturalNerveYataModel();
          yataMembers = yataMembersModelFromJson(yataSaved);
          log("Using saved YATA members for NNB");
        } else {
          log("Fetching new YATA members for NNB");
          final String yataUrl = 'https://yata.yt/api/v1/faction/members/?key=${_u.alternativeYataKey}';
          final yataOCjson = await http.get(WebUri(yataUrl)).timeout(const Duration(seconds: 15));
          yataMembers = yataMembersModelFromJson(yataOCjson.body);
          Prefs().setNaturalNerveYataModel(yataMembersModelToJson(yataMembers));
          Prefs().setNaturalNerveYataTime(DateTime.now().millisecondsSinceEpoch);
        }

        yataMembers.members!.forEach((key, value) {
          if (value.nnbShare == 1) {
            membersString += '"${value.id}":"${value.nnb}",';
          } else {
            membersString += '"${value.id}":"unk",';
          }
        });
      } else if (_settingsProvider.naturalNerveBarSource == NaturalNerveBarSource.tornStats) {
        _ocSource = "Torn Stats";

        TornStatsMembersModel tsMembers;
        final t = await Prefs().getNaturalNerveTornStatsTime();
        _tsTriggeredTime = DateTime.fromMillisecondsSinceEpoch(t);

        if (DateTime.now().difference(_tsTriggeredTime).inHours < 2) {
          final tsSaved = await Prefs().getNaturalNerveTornStatsModel();
          tsMembers = tornStatsMembersModelFromJson(tsSaved);
          log("Using saved YATA members for NNB");
        } else {
          log("Fetching new TS members for NNB");
          final String tsUrl = 'https://www.tornstats.com/api/v2/${_u.alternativeTornStatsKey}/faction/crimes';
          final tsOCjson = await http.get(WebUri(tsUrl)).timeout(const Duration(seconds: 15));
          tsMembers = tornStatsMembersModelFromJson(tsOCjson.body);

          if (!tsMembers.status!) {
            BotToast.showText(
              text: "Could not load NNB from TornStats: ${tsMembers.message}",
              clickClose: true,
              textStyle: const TextStyle(fontSize: 14, color: Colors.white),
              contentColor: Colors.red[900]!,
              duration: const Duration(seconds: 5),
              contentPadding: const EdgeInsets.all(10),
            );
            return;
          }

          Prefs().setNaturalNerveTornStatsModel(tornStatsMembersModelToJson(tsMembers));
          Prefs().setNaturalNerveTornStatsTime(DateTime.now().millisecondsSinceEpoch);
        }

        tsMembers.members!.forEach((key, value) {
          // No need to account for unknown in TS, as the member won't be in the JSON (the script assigns 'unk')
          membersString += '"$key":"${value.naturalNerve}",';
        });
      }

      membersString += "}";

      // On iOS, when using the new menu icon for OC, the html doc does not respond for some reason
      // We just wait a second and then add the script (should not be noticeable)
      await Future.delayed(const Duration(milliseconds: 1000));
      webViewController!.evaluateJavascript(
        source: ocNNB(members: membersString, playerID: _u.playerId),
      );
    } catch (e) {
      BotToast.showText(
        text: "Could not load NNB from $_ocSource: $e",
        clickClose: true,
        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
        contentColor: Colors.red[900]!,
        duration: const Duration(seconds: 5),
        contentPadding: const EdgeInsets.all(10),
      );
    }
  }

  // Called from parent though GlobalKey state
  void loadFromExterior({required String? url, required bool omitHistory}) {
    _dropPark();
    _omitTabHistory = omitHistory;
    _loadUrl(url);
  }

  void _dropPark() {
    if (!_isParked) return;
    _isParked = false;
    _parkedUrl = null;
    try {
      webViewController?.resume();
    } catch (_) {}
  }

  // Called from parent though GlobalKey state
  void convertToChainingBrowser({required ChainingPayload chainingPayload}) {
    _isChainingBrowser = true;
    _attackNumber = 0;
    _chainingPayload = chainingPayload;
    _w ??= Get.find<WarController>();
    String? title = chainingPayload.attackNameList[0];
    _pageTitle = title;
    _chainStatusProvider = Get.find<ChainStatusController>();
    if (_chainStatusProvider.watcherActive) {
      _chainWidgetController.expanded = true;
    }
    _targetsProvider = Provider.of<TargetsProvider>(context, listen: false);
    if (chainingPayload.war) {
      _lastAttackedMembers.clear();
      _lastAttackedMembers.add(chainingPayload.attackIdList[0]);
    } else {
      _lastAttackedTargets.clear();
      _lastAttackedTargets.add(chainingPayload.attackIdList[0]);
    }
  }

  /// Called from parent though GlobalKey state
  /// Do not call this directly, do it through the webview provider to ensure that the tab is also updated
  Future<void> cancelChainingBrowser() async {
    final html = await webViewController!.getHtml();
    final dom.Document document = parse(html);
    _pageTitle = await _getPageTitle(document);
    // Reports page title so that tab names are updated immediately
    // (otherwise, the last target remains as page title)
    _webViewProvider.reportTabPageTitle(widget.key, _pageTitle);
    setState(() {
      _isChainingBrowser = false;
    });
  }

  /// Note: it is not possible to use pauseTimers in iOS
  /// since it will always pause the current webview
  void pauseThisWebview() {
    if (Platform.isAndroid) {
      webViewController?.pause();
    }
  }

  /// Frees this tab's page while the app is minimized
  Future<bool> parkWebview() async {
    if (!Platform.isAndroid || _isParked) return false;
    final InAppWebViewController? controller = webViewController;
    if (controller == null || _currentUrl.isEmpty || _currentUrl == _blankUrl) return false;

    _parkedUrl = _currentUrl;
    _isParked = true;

    try {
      controller.resume();
      await controller.loadUrl(urlRequest: URLRequest(url: WebUri(_blankUrl)));
      await Future.delayed(const Duration(milliseconds: 700));
    } catch (e, trace) {
      FirebaseCrashlytics.instance.recordError(e, trace, reason: "PDA: parked tab park failed");
    }

    // The user might have come back and opened this very tab while the blank page was loading
    if (!mounted || _webViewProvider.isTabUidVisible(_tabUid)) {
      await wakeFromPark();
      return false;
    }

    FirebaseCrashlytics.instance.log("Parked tab $_tabUid");
    _pauseQuietly(controller);
    return true;
  }

  void _pauseQuietly(InAppWebViewController controller) {
    try {
      controller.pause();
    } catch (_) {}
  }

  /// Returns a parked tab to its page
  Future<void> wakeFromPark() async {
    if (!_isParked || _wakingFromPark) return;
    final InAppWebViewController? controller = webViewController;
    if (controller == null) return;
    final String? target = _parkedUrl;

    _wakingFromPark = true;
    // False = _isParked is still true and a retry can rescue the tab; true = it was
    // already cleared, so a failure below leaves the tab on the blank page
    var parkCleared = false;
    try {
      controller.resume();

      // Before navigating: going back does not trigger shouldOverrideUrlLoading on Android
      await _ensureHandlersInjected();
      if (target != null && target.isNotEmpty) {
        await _addUserScriptsAvoidDuplicates(
          _userScriptsProvider.getCondSources(url: target, pdaApiKey: UserHelper.apiKey, time: UserScriptTime.start),
        );
      }

      final Uri? current = await controller.getUrl();
      if (!_isParked) return;

      _scrollAfterLoad = true;
      _isParked = false;
      parkCleared = true;

      // A fresh document needs the city widgets injected again (as [_reload] does)
      if (_cityTriggered) _cityTriggered = false;

      if (current?.toString() == _blankUrl && await controller.canGoBack()) {
        await controller.goBack();
      } else if (target != null && target.isNotEmpty) {
        await controller.loadUrl(urlRequest: URLRequest(url: WebUri(target)));
      }

      FirebaseCrashlytics.instance.log("Woke tab $_tabUid from park");
    } catch (e, trace) {
      FirebaseCrashlytics.instance.recordError(
        e,
        trace,
        reason: "PDA: parked tab wake failed (parkCleared: $parkCleared, hadTarget: ${target?.isNotEmpty == true})",
      );
    } finally {
      _wakingFromPark = false;
    }
  }

  Future<void> resumeThisWebview({bool publish = true}) async {
    if (Platform.isAndroid) {
      webViewController?.resume();
    } else if (Platform.isIOS) {
      webViewController?.resumeTimers();
    }

    // WkWebView on iOS might fail and return null after heavy load (memory, tabs, etc)
    if (!initialLoadPending) {
      try {
        Uri? resumedUrl = await webViewController?.getUrl();
        if (resumedUrl == null) {
          log("Reviving webView!");
          _webViewProvider.reviveUrl();
        }
      } catch (e) {
        _webViewProvider.reviveUrl();
      }
    }

    if (publish) {
      await publishTabState();
    }
    showPendingChat();

    // Restore native focus on tab show
    await _restoreNativeWebViewFocus();
  }

  /// Restores native focus on tab show so hasFocus()/focus events fire without a tap (#467)
  Future<void> _restoreNativeWebViewFocus() async {
    if (Platform.isWindows) return;
    if (!mounted || webViewController == null) return;
    if (!_settingsProvider.browserRestoreWebViewFocusRemoteConfigAllowed) return;

    bool eligible() {
      if (!mounted || webViewController == null) return false;
      if (!_webViewProvider.browserShowInForeground) return false;
      if (_webViewProvider.webViewSplitActive) return false;
      if (!_webViewProvider.isTabUidActive(_tabUid)) return false;
      if (_findFocus.hasFocus) return false; // a Flutter field owns input
      return true;
    }

    if (!eligible()) return;

    Future<void> tryFocus() async {
      if (!eligible()) return;
      try {
        await webViewController?.requestFocus();
      } catch (_) {}
    }

    // After the frame, so the shown tab is on stage
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await tryFocus();
      // iOS needs a retry; the view isn't ready on the first frame
      if (Platform.isIOS) {
        await Future.delayed(const Duration(milliseconds: 250));
        await tryFocus();
      }
    });
  }

  void publishTabStateIfOnScreenChanged() {
    if (_publishedOnScreen != null && _publishedOnScreen != _webViewProvider.isTabUidOnScreen(_tabUid)) {
      publishTabState();
    }
  }

  Future<void> publishTabState({bool? isActiveTab, bool? isWebViewVisible}) async {
    if (!mounted) return;

    // Recover a black or blank tab when it becomes visible without a tab switch, which is the only
    // case activateTab misses (foreground, split screen, rotation)
    final bool showingThisTab =
        ((isActiveTab ?? _webViewProvider.isTabUidActive(_tabUid)) ||
            (_webViewProvider.splitBrowsersActive && _webViewProvider.isTabUidVisible(_tabUid))) &&
        (isWebViewVisible ?? (_webViewProvider.browserShowInForeground || _webViewProvider.webViewSplitActive));
    if (showingThisTab) {
      final TabDetails? shownTab = _webViewProvider.getTabByUid(_tabUid);
      if (shownTab != null && shownTab.needsReloadAfterRendererGone) {
        _webViewProvider.rebuildUnresponsiveWebView(
          tabUid: _tabUid,
          isChainingBrowser: _isChainingBrowser,
          chainingPayload: _chainingPayload,
        );
        return;
      }
      if (_isParked) wakeFromPark();
      _scheduleBlankTabCheck();
      _watchInitialLoad();
    }

    if (webViewController == null) return;

    final bool webViewVisible = isWebViewVisible ?? _webViewProvider.browserShowInForeground;
    _publishedOnScreen = webViewVisible && _webViewProvider.isTabUidVisible(_tabUid);
    final payload = {
      'uid': _tabUid,
      'isActiveTab': isActiveTab ?? _webViewProvider.isTabUidActive(_tabUid),
      'isWebViewVisible': webViewVisible,
      'isOnScreen': _publishedOnScreen,
    };

    final payloadJson = jsonEncode(payload);
    final uidJson = jsonEncode(_tabUid);

    // When this tab becomes active+visible, nudge scripts that listen for focus (RC-gated, pairs
    // with the activeTabFocus handler) so e.g. OpenMarket re-runs without needing a physical tap
    final bool focusReady =
        _settingsProvider.browserRestoreWebViewFocusRemoteConfigAllowed &&
        ((payload['isActiveTab'] as bool?) ?? false) &&
        ((payload['isWebViewVisible'] as bool?) ?? false);
    final String focusDispatch = focusReady ? "try { window.dispatchEvent(new Event('focus')); } catch (_) {}" : "";

    try {
      await webViewController!.evaluateJavascript(
        source:
            '''
          (function() {
            const root = (window.__tornpda = window.__tornpda || {});
            root.tab = root.tab || {};
            if (root.tab.uid !== $uidJson) {
              try {
                Object.defineProperty(root.tab, 'uid', { value: $uidJson, writable: false, configurable: false });
              } catch (_) {
                root.tab.uid = $uidJson;
              }
            }
            root.tab.state = $payloadJson;
            ${chainWebShown(_publishedOnScreen == true && _chainWebAllowed)}
            try {
              window.dispatchEvent(new CustomEvent('tornpda:tabState', { detail: $payloadJson }));
            } catch (_) {}
            $focusDispatch
          })();
        ''',
      );
    } catch (_) {}

    // Focus changes don't go through resumeThisWebview
    if (isActiveTab == true && _webViewProvider.splitBrowsersActive) await _restoreNativeWebViewFocus();
  }

  /// Checks if [url] is a userscript (.user.js) and, if so, opens the add/edit dialog.
  /// Returns true if the URL was intercepted.
  bool _interceptUserScriptUrl(String url) {
    if (!url.endsWith(".user.js")) return false;

    final existingScript = _userScriptsProvider.userScriptList.firstWhereOrNull((s) => s.url == url);
    late String message;
    if (existingScript != null) {
      message = "UserScript already exists, redirecting!";
      showDialog(
        context: context,
        builder: (_) =>
            UserScriptsAddDialog(editingExistingScript: true, scriptBeingEdited: existingScript, defaultPage: 1),
      );
    } else {
      message = "UserScript detected, redirecting!";
      showDialog(
        builder: (_) => UserScriptsAddDialog(editingExistingScript: false, defaultUrl: url, defaultPage: 1),
        context: context,
      );
    }
    BotToast.showText(
      text: message,
      textStyle: const TextStyle(fontSize: 14, color: Colors.white),
      contentColor: Colors.blue,
      duration: const Duration(seconds: 3),
      contentPadding: const EdgeInsets.all(10),
      clickClose: true,
    );
    return true;
  }

  Future _loadUrl(String? inputUrl) async {
    if (webViewController == null) {
      return;
    }

    // Something wants this parked tab to load a URL (a notification, the URL dialog...), so the
    // parking is cancelled: a wake in progress must not undo this load, and clearing the last
    // reported URL stops the "same URL" shortcut below from reloading the blank page instead
    if (_isParked) {
      _isParked = false;
      _lastReportedUrl = '';
      _latestUrl = null;
      webViewController!.resume();
    }

    // If the input URL is invalid, we will see if there was one saved as _currentUrl
    // http and https are valid because we'll change them later
    if (inputUrl == null || inputUrl.isEmpty) {
      if (_currentUrl.isNotEmpty && _currentUrl.contains("http")) {
        inputUrl = _currentUrl;
      } else {
        return;
      }
    }

    inputUrl.replaceAll("http://", "https://");

    if (initialLoadPending) {
      _urlBeforeInitialLoad = inputUrl;
      _watchInitialLoad();
      return;
    }

    if (Platform.isAndroid || ((Platform.isIOS || Platform.isWindows) && _windowId == null)) {
      // Loads userscripts that are not triggered in shouldOverrideUrlLoading
      // (e.g.: when reloading a page or navigating back/forward)
      await _removeStaleUserScripts(inputUrl);
      UnmodifiableListView<UserScript> scriptsToAdd = _userScriptsProvider.getCondSources(
        url: inputUrl,
        pdaApiKey: UserHelper.apiKey,
        time: UserScriptTime.start,
      );
      await _addUserScriptsAvoidDuplicates(scriptsToAdd);

      // DEBUG
      if (_debugScriptsInjection) {
        final addList = [];
        for (final s in scriptsToAdd) {
          addList.add(s.groupName);
        }
        log("Added scripts in _loadUrl: $addList");
      }
    }

    final uri = WebUri(inputUrl);

    // On Android, certain short cuts will revert to the main section (e.g. market search)
    // If we want to load the same URL again, we need to reload instead of loadUrl
    if (inputUrl == _lastReportedUrl) {
      webViewController!.reload();
      return;
    }

    webViewController!.loadUrl(urlRequest: URLRequest(url: uri));
  }

  String reportCurrentUrl() {
    return _currentUrl;
  }

  void _recordBrowserFailure(String kind, String detail, {WebUri? url}) {
    if (Platform.isWindows) return;
    if (!_webViewProvider.browserFailuresReported.add("$kind:$detail")) return;
    final int ms = _loadStartedAt == null ? -1 : DateTime.now().difference(_loadStartedAt!).inMilliseconds;
    try {
      FirebaseCrashlytics.instance.recordError(
        "Browser $kind ($detail) host=${url?.host ?? "none"} path=${url?.path ?? ""} ms=$ms "
        "tabs=${_webViewProvider.tabList.length}",
        null,
        reason: "Browser failure",
        fatal: false,
      );
    } catch (_) {}
  }

  void _scheduleBlankTabCheck() {
    if (_webViewProvider.blankTabReported || Platform.isWindows) return;
    _blankTabCheckTimer?.cancel();
    _blankTabCheckTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted || _webViewProvider.blankTabReported || _isParked) return;
      if (!_webViewProvider.isTabUidVisible(_tabUid)) return;
      final String current = _currentUrl.trim();
      final bool dead = current.isEmpty || current == _blankUrl || current == "null";
      if (!dead) return;
      _webViewProvider.blankTabReported = true;
      try {
        FirebaseCrashlytics.instance.recordError(
          "Blank tab shown to the user: url=${current.isEmpty ? "<empty>" : current} "
          "isWindow=${widget.windowId != null} tabs=${_webViewProvider.tabList.length}",
          null,
          reason: "Browser tab visible with no page",
          fatal: false,
        );
      } catch (_) {}
    });
  }

  String? reportCurrentTitle() {
    return _pageTitle;
  }

  /// #2843 watchdog
  void _startWebViewCreatedWatchdog() {
    if (!Platform.isAndroid) return;

    _webViewCreatedWatchdog = Timer(const Duration(milliseconds: 2500), () async {
      if (!mounted || _webViewCreatedFired || webViewController != null) return;
      // Rebuilt webview took over
      if (_webViewProvider.getTabByUid(_tabUid)?.webViewKey != widget.key) return;

      final webViewPackage = await currentWebViewPackage();

      // Re-check after the async gap
      if (!mounted || _webViewCreatedFired || webViewController != null) return;

      final tab = _webViewProvider.getTabByUid(_tabUid);
      final int retries = tab?.webviewCreationRetries ?? 0;

      try {
        final crashlytics = FirebaseCrashlytics.instance;
        crashlytics.setCustomKey("wv_webview_package", webViewPackage);
        crashlytics.setCustomKey("wv_restored_tabs", _webViewProvider.tabList.length);
        crashlytics.setCustomKey("wv_tab_uid", _tabUid);
        crashlytics.setCustomKey("wv_is_window", widget.windowId != null);
        crashlytics.setCustomKey("wv_recovery_retries", retries);
        crashlytics.recordError(
          "WebViewNeverCreated: onWebViewCreated did not fire within 2.5s (controller still null): "
          "webview=$webViewPackage tabs=${_webViewProvider.tabList.length} retries=$retries",
          null,
          reason: "flutter_inappwebview #2843 Android release cold-start webview drop",
          fatal: false,
        );
      } catch (_) {}

      final bool canRebuild =
          _settingsProvider.browserWebViewRecoveryRemoteConfigAllowed &&
          tab != null &&
          _webViewProvider.isTabUidVisible(_tabUid) &&
          retries < 2;

      logToUser(
        canRebuild
            ? "⚠️ Webview not created in 2.5s — rebuilding (try ${retries + 1}/2)\n$webViewPackage (ref #2843)"
            : "⚠️ Webview not created in 2.5s — NOT rebuilding (retries=$retries)\n$webViewPackage (ref #2843)",
        duration: 6,
      );

      if (canRebuild) {
        tab.webviewCreationRetries = retries + 1;
        _webViewProvider.rebuildUnresponsiveWebView(
          tabUid: _tabUid,
          isChainingBrowser: _isChainingBrowser,
          chainingPayload: _chainingPayload,
          reason: "webview_never_created",
          loadWhenHidden: widget.loadWhenHidden && !_webViewProvider.browserShowInForeground,
        );
      }
    });
  }

  Future<void> _revertTransparentBackground() async {
    if (_firstLoadRevertBackground) {
      await webViewController!.updateSettings((settings) => settings.transparentBackground = false);
      if (Platform.isAndroid) {
        try {
          await webViewController!.setBackgroundColor(color: _themeProvider.canvas.toARGB32());
        } catch (_) {}
      }
      _firstLoadRevertBackground = false;
    }
  }

  Future<void> _revertDownloads() async {
    if (_firstLoadRestoreDownloads) {
      await webViewController!.updateSettings((settings) => settings.useOnDownloadStart = true);
      _firstLoadRestoreDownloads = false;
    }
  }

  Future<void> setBrowserTextZoom(int value) async {
    await webViewController!.updateSettings((settings) => settings.textZoom = value);
  }

  Rect? get _splitPanelRect {
    if (_webViewProvider.splitRightSlot == null) return null;
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _showLongPressCard(String? src, Uri? url) {
    final Rect? panelRect = _splitPanelRect;

    BotToast.showCustomText(
      clickClose: true,
      crossPage: false,
      align: null,
      useSafeArea: panelRect == null,
      duration: const Duration(seconds: 5),
      toastBuilder: (textCancel) {
        Widget option(String text, EdgeInsets padding, GestureTapCallback onTap) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: padding.add(const EdgeInsets.symmetric(horizontal: 20)),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.white),
            ),
          ),
        );
        const Widget divider = Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: SizedBox(width: 150, child: Divider(color: Colors.white)),
        );

        final Widget card = Card(
          color: Colors.grey[700],
          child: IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                option("Copy link", const EdgeInsets.fromLTRB(0, 20, 0, 5), () {
                  final open = url?.toString() ?? src;
                  if (open == null) return;
                  Clipboard.setData(ClipboardData(text: open));
                  BotToast.showText(
                    text: "Link copied to the clipboard: $open",
                    textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                    contentColor: Colors.grey[700]!,
                    contentPadding: const EdgeInsets.all(10),
                  );
                }),
                if (src != null) ...[
                  divider,
                  option("Open image in new tab", const EdgeInsets.fromLTRB(0, 5, 0, 5), () async {
                    // If we are using tabs, add a tab
                    final String u = src.replaceAll("http:", "https:");
                    _webViewProvider.addTab(
                      url: u,
                      allowDownloads: Platform.isIOS ? false : true,
                      openerTabUid: _tabUid,
                    );
                    _webViewProvider.activateTab(_webViewProvider.tabList.length - 1);
                    textCancel();
                  }),
                  divider,
                  option("Download image", const EdgeInsets.fromLTRB(0, 5, 0, 5), () async {
                    await _downloadRequest(dialogCancel: textCancel, manualSource: src);
                  }),
                ],
                if (_settingsProvider.useTabsFullBrowser) ...[
                  divider,
                  option("Open link in new tab", const EdgeInsets.fromLTRB(0, 5, 0, 5), () {
                    // If we are using tabs, add a tab
                    final String u = url.toString().replaceAll("http:", "https:");
                    _webViewProvider.addTab(url: u, allowDownloads: false, openerTabUid: _tabUid);
                    if (_webViewProvider.automaticChangeToNewTabFromURL) {
                      _webViewProvider.activateTab(_webViewProvider.tabList.length - 1);
                    }

                    textCancel();
                  }),
                ],
                divider,
                option("Add as shortcut", const EdgeInsets.fromLTRB(0, 5, 0, 5), () async {
                  String? open = url?.toString() ?? src;

                  bool error = false;
                  if (open == null) error = true;
                  if (open != null) {
                    if (!open.contains("http")) {
                      error = true;
                    }
                  }

                  if (!error) {
                    final String u = open!.replaceAll("http:", "https:");
                    return showWebviewDialog<void>(
                      context: context,
                      barrierDismissible: false,
                      builder: (BuildContext context) {
                        return CustomShortcutDialog(themeProvider: _themeProvider, title: "", url: u);
                      },
                    );
                  } else {
                    BotToast.showText(
                      text: "URL error!",
                      textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                      contentColor: Colors.orange[800]!,
                      contentPadding: const EdgeInsets.all(10),
                    );
                  }
                  textCancel();
                }),
                divider,
                option("External browser", const EdgeInsets.fromLTRB(0, 5, 0, 20), () async {
                  String? open = url?.toString() ?? src;
                  if (open != null) {
                    if (await canLaunchUrl(Uri.parse(open))) {
                      await launchUrl(Uri.parse(open), mode: LaunchMode.externalApplication);
                    }
                  }
                }),
              ],
            ),
          ),
        );

        if (panelRect == null) return Center(child: card);
        return Stack(
          children: [
            Positioned.fill(
              child: Listener(behavior: HitTestBehavior.opaque, onPointerDown: (_) => textCancel()),
            ),
            Positioned.fromRect(
              rect: panelRect,
              child: Center(child: card),
            ),
          ],
        );
      },
    );
  }

  Future<String> _getDownloadFilePath(String fileName) async {
    if (Platform.isAndroid) {
      // If we share, use temporary directory (we will delete this upon every webview provider initialisation)
      if (_settingsProvider.downloadActionShare) {
        return "${(await getTemporaryDirectory()).path}/downloads/$fileName";
      } else {
        // If we save, use downloads directory unless it can't be found in Android (else, use the temp one)
        var temp = await getDownloadsDirectory();
        if (temp != null) {
          return "${temp.path}/$fileName";
        } else {
          return "${(await getTemporaryDirectory()).path}/downloads/$fileName";
        }
      }
    } else if (Platform.isIOS) {
      // iOS uses either the temp directory or the documents directory (which should always exist)
      if (_settingsProvider.downloadActionShare) {
        return "${(await getTemporaryDirectory()).path}/downloads/$fileName";
      } else {
        return "${(await getApplicationDocumentsDirectory()).path}/$fileName";
      }
    }
    return "";
  }

  Future<void> _downloadRequest({
    CancelFunc? dialogCancel,
    String? manualSource,
    DownloadStartRequest? autoRequest,
  }) async {
    final progressStream = StreamController<int>();
    final cancelToken = CancelToken();
    CancelFunc? cancelToastCallback;

    try {
      if (dialogCancel != null) {
        dialogCancel();
      }

      String url = "";
      String fileName = "";

      // If we come from the download dialog
      if (manualSource != null) {
        url = manualSource.replaceAll("http:", "https:");
        var uri = Uri.parse(url);
        String path = uri.path;
        fileName = path.substring(path.lastIndexOf('/') + 1);
      }
      // If we come from the onDownloadRequest
      else if (autoRequest != null) {
        url = autoRequest.url.toString().replaceAll("http:", "https:");
        fileName = autoRequest.suggestedFilename ?? "file";
      }

      // Get the correct path based on device
      String fileSavePath = await _getDownloadFilePath(fileName);

      cancelToastCallback = BotToast.showCustomText(
        clickClose: false,
        crossPage: false,
        duration: null,
        toastBuilder: (hideToast) {
          return DownloadProgressToast(
            fileName: fileName,
            progress: progressStream.stream,
            cancelToken: cancelToken,
            cancelFunc: hideToast,
          );
        },
      );

      await Dio().download(
        url,
        fileSavePath,
        options: Options(headers: await _downloadHeaders(url)),
        onReceiveProgress: (received, total) {
          int progress = ((received / total) * 100).toInt();
          progressStream.add(progress);
        },
        cancelToken: cancelToken,
      );

      // When the download is complete or an error occurs, dismiss and close the stream
      progressStream.close();
      cancelToastCallback();
      cancelToastCallback = null;

      // Share the file
      if (_settingsProvider.downloadActionShare) {
        final shareParams = ShareParams(
          text: fileName,
          files: [XFile(fileSavePath)],
          sharePositionOrigin: Rect.fromLTWH(
            0,
            0,
            MediaQuery.of(context).size.width,
            MediaQuery.of(context).size.height / 2,
          ),
        );
        await SharePlus.instance.share(shareParams);
      }

      if (!_settingsProvider.downloadActionShare) {
        BotToast.showText(
          text: Platform.isIOS ? "Downloaded in app folder as $fileName" : "Downloaded as $fileSavePath",
          clickClose: true,
          textStyle: const TextStyle(fontSize: 14, color: Colors.white),
          duration: const Duration(seconds: 5),
          contentColor: Colors.blue[800]!,
          contentPadding: const EdgeInsets.all(10),
        );
      }
    } catch (e) {
      if (!progressStream.isClosed) progressStream.close();
      cancelToastCallback?.call();
      _showDownloadError(e, retryUrl: manualSource ?? autoRequest?.url.toString());
    }
  }

  Future<Map<String, String>> _downloadHeaders(String url) async {
    final headers = <String, String>{};
    try {
      final agent = await webViewController
          ?.evaluateJavascript(source: "navigator.userAgent")
          .timeout(const Duration(seconds: 2));
      if (agent is String && agent.isNotEmpty) headers["User-Agent"] = agent;
      final cookies = await cm.getCookies(url: WebUri(url));
      final cookie = cookieHeaderFor(
        Uri.parse(url).host,
        cookies.map((c) => (name: c.name, value: c.value?.toString() ?? "", domain: c.domain)),
      );
      if (cookie != null) headers["Cookie"] = cookie;
    } catch (_) {}
    final referer = downloadReferer(_currentUrl, url);
    if (referer != null) headers["Referer"] = referer;
    return headers;
  }

  void _showDownloadError(Object error, {String? retryUrl}) {
    final failure = describeDownloadError(error);
    final uri = retryUrl == null ? null : Uri.tryParse(retryUrl);
    if (failure.blocked && uri != null) {
      chatToast(
        failure.message,
        seconds: 8,
        action: "Open in browser",
        onAction: () => launchUrl(uri, mode: LaunchMode.externalApplication),
      );
      return;
    }
    BotToast.showText(
      text: failure.message,
      textStyle: const TextStyle(fontSize: 14, color: Colors.white),
      contentColor: Colors.orange[800]!,
      contentPadding: const EdgeInsets.all(10),
    );
  }

  Future<void> _downloadData(String data, {String? fileName}) async {
    try {
      final downloadPath = await _getDownloadFilePath(fileName ?? "file.txt");
      log("Downloading file ${fileName ?? "unnamed file"} to $downloadPath");
      final file = await File(downloadPath).create(recursive: true);
      await file.writeAsString(data);
      if (_settingsProvider.downloadActionShare) {
        final shareParams = ShareParams(
          text: fileName,
          files: [XFile(file.path)],
          sharePositionOrigin: Rect.fromLTWH(
            0,
            0,
            MediaQuery.of(context).size.width,
            MediaQuery.of(context).size.height / 2,
          ),
        );
        await SharePlus.instance.share(shareParams);
      } else {
        BotToast.showText(
          text: Platform.isIOS ? "Downloaded in app folder as $fileName" : "Downloaded as $downloadPath",
          clickClose: true,
          textStyle: const TextStyle(fontSize: 14, color: Colors.white),
          duration: const Duration(seconds: 5),
          contentColor: Colors.blue[800]!,
          contentPadding: const EdgeInsets.all(10),
        );
      }
    } catch (e) {
      _showDownloadError(e);
    }
  }

  // Chaining menu
  List<Widget> _chainingActionButtons() {
    List<Widget> myButtons = [];

    //myButtons.add(_quickItemsMenuIcon());

    final Widget hideChatIcon = _chatIconShown ? _hideChatIcon() : const SizedBox.shrink();
    myButtons.add(hideChatIcon);

    myButtons.add(_reloadIcon());

    myButtons.add(
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: GestureDetector(
          child: const Icon(MdiIcons.linkVariant),
          onTap: () {
            _chainWidgetController.expanded
                ? _chainWidgetController.expanded = false
                : _chainWidgetController.expanded = true;
          },
        ),
      ),
    );

    myButtons.add(_medicalActionButton());

    if (_attackNumber < _chainingPayload!.attackIdList.length - 1) {
      myButtons.add(_nextAttackActionButton());
    } else {
      myButtons.add(_endAttackButton());
    }

    return myButtons;
  }

  Widget _nextAttackActionButton() {
    return Showcase(
      key: _showCasePlayPauseChain,
      title: 'Chain Forward/Stop!',
      description:
          '\nYou can now continue your chain even if you close the browser.\n\n'
          'If you would like to stop your chain at some point, long-press this button '
          'to revert to a standard browser tab!',
      targetPadding: const EdgeInsets.all(10),
      disableMovingAnimation: true,
      textColor: _themeProvider.mainText,
      tooltipBackgroundColor: _themeProvider.secondBackground,
      descTextStyle: const TextStyle(fontSize: 13),
      tooltipPadding: const EdgeInsets.all(20),
      child: Padding(
        padding: const EdgeInsets.only(right: 10),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            customBorder: const CircleBorder(),
            splashColor: Colors.orange,
            child: const Icon(MdiIcons.playPause, color: Colors.white),
            onTap: _nextButtonPressed ? null : nextChainAttack,
            onLongPress: () => _webViewProvider.cancelChainingBrowser(tabUid: _tabUid),
          ),
        ),
      ),
    );
  }

  Widget _endAttackButton() {
    return IconButton(
      icon: const Icon(MdiIcons.stop, color: Colors.white),
      onPressed: () {
        _webViewProvider.cancelChainingBrowser(tabUid: _tabUid);
      },
    );
  }

  Widget _medicalActionButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: PopupMenuButton<HealingPages>(
        icon: const Icon(Icons.healing, color: Colors.white),
        onSelected: openHealingPage,
        itemBuilder: (BuildContext context) {
          return chainingAidPopupChoices.map((HealingPages choice) {
            return PopupMenuItem<HealingPages>(value: choice, child: Text(choice.description!));
          }).toList();
        },
      ),
    );
  }

  Future<void> openHealingPage(HealingPages choice) async {
    String? goBackTitle = _pageTitle;
    // Check if the proper page loads (e.g. if we have started an attack, it won't let us change to another page!).
    // Note: this is something that can't be done from one target to another,
    // but only between different sections (not sure why).
    await _loadUrl('${choice.url}');
    await Future.delayed(const Duration(seconds: 1), () {});
    if (goBackTitle != _currentUrl) {
      setState(() {
        _pageTitle = 'Items';
        _backButtonPopsContext = false;
      });
    }
  }

  Future<void> _assessFirstTargetsOnLaunch() async {
    if (_chainingPayload!.panic || (_settingsProvider.targetSkippingAll && _settingsProvider.targetSkippingFirst)) {
      // Counters for target skipping
      int targetsSkipped = 0;
      final originalPosition = _attackNumber;
      bool reachedEnd = false;
      final skippedNames = [];

      // We'll skip maximum of 10 targets
      for (var i = 0; i < 10; i++) {
        // Get the status of our next target
        final nextTarget = await ApiCallsV1.getTarget(playerId: _chainingPayload!.attackIdList[i]);

        if (nextTarget is TargetModel) {
          // If in hospital or jail (even in a different country), we skip
          if (nextTarget.status!.color == "red") {
            targetsSkipped++;
            skippedNames.add(nextTarget.name);
            _attackNumber++;
          }
          // If flying, we need to see if he is in a different country (if we are in the same
          // place, we can attack him)
          else if (nextTarget.status!.color == "blue") {
            final user = await ApiCallsV1.getTarget(playerId: UserHelper.playerId.toString());
            if (user is TargetModel) {
              if (user.status!.description != nextTarget.status!.description) {
                targetsSkipped++;
                skippedNames.add(nextTarget.name);
                _attackNumber++;
              }
            }
          }
          // If we found a good target, we break here. But before, we gather
          // some more details if option is enabled
          else {
            if (_chainingPayload!.showOnlineFactionWarning) {
              _factionName = nextTarget.faction!.factionName;
              _lastOnline = nextTarget.lastAction!.timestamp;
            }
            break;
          }
          // If after looping we are over the target limit, it means we have reached the end
          // in which case we reset the position to the last target we attacked, and break
          if (_attackNumber >= _chainingPayload!.attackIdList.length) {
            _attackNumber = originalPosition;
            reachedEnd = true;
            break;
          }
        }
        // If there is an error getting a target, don't skip
        else {
          _factionName = "";
          _lastOnline = 0;
          break;
        }
      }

      if (targetsSkipped > 0 && !reachedEnd) {
        BotToast.showText(
          text:
              "Skipped ${skippedNames.join(", ")}, either in jail, hospital or in a different "
              "country",
          textStyle: const TextStyle(fontSize: 14, color: Colors.white),
          contentColor: Colors.grey[600]!,
          duration: const Duration(seconds: 5),
          contentPadding: const EdgeInsets.all(10),
        );

        const nextBaseUrl = 'https://www.torn.com/page.php?sid=attack&user2ID=';
        if (!mounted) return;
        await _loadUrl('$nextBaseUrl${_chainingPayload!.attackIdList[_attackNumber]}');
        if (_chainingPayload!.war) {
          _lastAttackedMembers.add(_chainingPayload!.attackIdList[_attackNumber]);
        } else {
          _lastAttackedTargets.add(_chainingPayload!.attackIdList[_attackNumber]);
        }

        setState(() {
          _pageTitle = '${_chainingPayload!.attackNameList[_attackNumber]}';
        });

        // Show note for next target
        if (_chainingPayload!.showNotes) {
          _showNoteToast();
        }

        return;
      }

      if (targetsSkipped > 0 && reachedEnd) {
        BotToast.showText(
          text:
              "No more targets, all remaining are either in jail, hospital or in a different "
              "country (${skippedNames.join(", ")})\n\nPress and hold the play/pause button to stop the chaining mode",
          textStyle: const TextStyle(fontSize: 14, color: Colors.white),
          contentColor: Colors.grey[600]!,
          duration: const Duration(seconds: 5),
          contentPadding: const EdgeInsets.all(10),
        );

        return;
      }
    }

    // This will show the note of the first target, if applicable
    if (_chainingPayload!.showNotes) {
      if (_chainingPayload!.showOnlineFactionWarning) {
        final nextTarget = await ApiCallsV1.getTarget(playerId: _chainingPayload!.attackIdList[0]);
        if (nextTarget is TargetModel) {
          _factionName = nextTarget.faction!.factionName;
          _lastOnline = nextTarget.lastAction!.timestamp;
        }
      }
      _showNoteToast();
    }
  }

  /// Not to be used right after launch
  void nextChainAttack() {
    _launchNextAttack();

    if (_webViewProvider.webViewSplitActive) {
      _checkIfTargetsAttackedAndRevertChaining(split: true);
    }
  }

  /// Not to be used right after launch
  Future<void> _launchNextAttack() async {
    const nextBaseUrl = 'https://www.torn.com/page.php?sid=attack&user2ID=';
    // Turn button grey
    setState(() {
      _nextButtonPressed = true;
    });

    if (_chainingPayload!.panic || _settingsProvider.targetSkippingAll) {
      // Counters for target skipping
      int targetsSkipped = 0;
      final originalPosition = _attackNumber;
      bool reachedEnd = false;
      final skippedNames = [];

      // We'll skip maximum of 8 targets
      for (var i = 0; i < 3; i++) {
        // Get the status of our next target
        final nextTarget = await ApiCallsV1.getTarget(playerId: _chainingPayload!.attackIdList[_attackNumber + 1]);

        if (nextTarget is TargetModel) {
          // If in hospital or jail (even in a different country), we skip
          if (nextTarget.status!.color == "red") {
            targetsSkipped++;
            skippedNames.add(nextTarget.name);
            _attackNumber++;
          }
          // If flying, we need to see if he is in a different country (if we are in the same
          // place, we can attack him)
          else if (nextTarget.status!.color == "blue") {
            final user = await ApiCallsV1.getTarget(playerId: UserHelper.playerId.toString());
            if (user is TargetModel) {
              if (user.status!.description != nextTarget.status!.description) {
                targetsSkipped++;
                skippedNames.add(nextTarget.name);
                _attackNumber++;
              }
            }
          }
          // If we found a good target, we break here. But before, we gather
          // some more details if option is enabled
          else {
            if (_chainingPayload!.showOnlineFactionWarning) {
              _factionName = nextTarget.faction!.factionName;
              _lastOnline = nextTarget.lastAction!.timestamp;
            }
            break;
          }
          // If after looping we are over the target limit, it means we have reached the end
          // in which case we reset the position to the last target we attacked, and break
          if (_attackNumber >= _chainingPayload!.attackIdList.length - 1) {
            _attackNumber = originalPosition;
            reachedEnd = true;
            break;
          }
        }
        // If there is an error getting a target, don't skip
        else {
          _factionName = "";
          _lastOnline = 0;
          break;
        }
      }

      if (targetsSkipped > 0 && !reachedEnd) {
        BotToast.showText(
          text:
              "Skipped ${skippedNames.join(", ")}, either in jail, hospital or in a different "
              "country",
          textStyle: const TextStyle(fontSize: 14, color: Colors.white),
          contentColor: Colors.grey[600]!,
          duration: const Duration(seconds: 5),
          contentPadding: const EdgeInsets.all(10),
        );
      }

      if (targetsSkipped > 0 && reachedEnd) {
        BotToast.showText(
          text:
              "No more targets, all remaining are either in jail, hospital or in a different "
              "country (${skippedNames.join(", ")})\n\nPress and hold the play/pause button to stop the chaining mode",
          textStyle: const TextStyle(fontSize: 14, color: Colors.white),
          contentColor: Colors.grey[600]!,
          duration: const Duration(seconds: 5),
          contentPadding: const EdgeInsets.all(10),
        );

        setState(() {
          _nextButtonPressed = false;
        });
        return;
      }
    }
    // If skipping is disabled but notes are not, we still get information
    // from the API
    else {
      if (_chainingPayload!.showOnlineFactionWarning) {
        final nextTarget = await ApiCallsV1.getTarget(playerId: _chainingPayload!.attackIdList[_attackNumber + 1]);

        if (nextTarget is TargetModel) {
          _factionName = nextTarget.faction!.factionName;
          _lastOnline = nextTarget.lastAction!.timestamp;
        } else {
          _factionName = "";
          _lastOnline = 0;
        }
      }
    }

    _attackNumber++;
    if (!mounted) return;
    await _loadUrl('$nextBaseUrl${_chainingPayload!.attackIdList[_attackNumber]}');
    if (_chainingPayload!.war) {
      _lastAttackedMembers.add(_chainingPayload!.attackIdList[_attackNumber]);
    } else {
      _lastAttackedTargets.add(_chainingPayload!.attackIdList[_attackNumber]);
    }
    setState(() {
      _pageTitle = '${_chainingPayload!.attackNameList[_attackNumber]}';
    });
    _backButtonPopsContext = true;

    // Turn button back to usable
    setState(() {
      _nextButtonPressed = false;
    });

    // Show note for next target
    if (_chainingPayload!.showNotes) {
      _showNoteToast();
    }
  }

  /// Use [onlyOne] when we want to get rid of several notes (e.g. to skip the very first target(s)
  /// without showing the notes for the ones skipped)
  void _showNoteToast() {
    Color? cardColor;
    switch (_chainingPayload!.attackNotesColorList[_attackNumber]) {
      case PlayerNoteColor.none:
        cardColor = Colors.grey[700];
      case 'green':
        cardColor = Colors.green[900];
      case 'orange':
        cardColor = Colors.orange[900];
      case 'red':
        cardColor = Colors.red[900];
      default:
        cardColor = Colors.grey[700];
    }

    String extraInfo = "";
    if (_lastOnline! > 0 && !_chainingPayload!.war) {
      final now = DateTime.now();
      final lastOnlineDiff = now.difference(DateTime.fromMillisecondsSinceEpoch(_lastOnline! * 1000));
      if (lastOnlineDiff.inDays < 7) {
        if ((_chainingPayload!.attackNotesList[_attackNumber] ?? '').isNotEmpty) {
          extraInfo += "\n\n";
        }
        if (lastOnlineDiff.inHours < 1) {
          extraInfo += "Online less than an hour ago!";
        } else if (lastOnlineDiff.inHours == 1) {
          extraInfo += "Online 1 hour ago!";
        } else if (lastOnlineDiff.inHours > 1 && lastOnlineDiff.inHours < 24) {
          extraInfo += "Online ${lastOnlineDiff.inHours} hours ago!";
        } else if (lastOnlineDiff.inDays == 1) {
          extraInfo += "Online yesterday!";
        } else if (lastOnlineDiff.inDays > 1) {
          extraInfo += "Online ${lastOnlineDiff.inDays} days ago!";
        }
        if (_factionName != "None" && _factionName != "") {
          extraInfo += "\nBelongs to faction $_factionName";
        }
      }
    }

    // Do nothing if note is empty
    if ((_chainingPayload!.attackNotesList[_attackNumber] ?? '').isEmpty &&
        !_chainingPayload!.showBlankNotes &&
        extraInfo.isEmpty) {
      return;
    }

    final Rect? panelRect = _splitPanelRect;
    BotToast.showCustomText(
      clickClose: true,
      ignoreContentClick: true,
      align: null,
      useSafeArea: panelRect == null,
      duration: const Duration(seconds: 8),
      toastBuilder: (textCancel) {
        final Widget note = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Card(
            color: cardColor,
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if ((_chainingPayload!.attackNotesList[_attackNumber] ?? '').isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(MdiIcons.notebookOutline, color: Colors.white, size: 16),
                        const SizedBox(width: 5),
                        Text(
                          'Note for ${_chainingPayload!.attackNameList[_attackNumber]}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  if ((_chainingPayload!.attackNotesList[_attackNumber] ?? '').isNotEmpty) const SizedBox(height: 12),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          '${_chainingPayload!.attackNotesList[_attackNumber] ?? ''}$extraInfo',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        if (panelRect == null) return Align(child: note);
        return Stack(
          children: [
            Positioned.fromRect(
              rect: panelRect,
              child: Center(child: note),
            ),
          ],
        );
      },
    );
  }

  Future<void> clearCacheAndReload() async {
    if (!Platform.isWindows) {
      await InAppWebViewController.clearAllCache();
    }
    CookieManager cookieManager = CookieManager.instance();
    await cookieManager.deleteAllCookies();
    NativeChat.recheckSession();
    webViewController!.evaluateJavascript(
      source: '''
        localStorage.clear();
        console.log("Cleared cache and local storage!");
      ''',
    );
    webViewController!.loadUrl(urlRequest: URLRequest(url: WebUri("https://www.torn.com")));
  }

  void _requestTornThemeChange({required bool dark}) {
    webViewController!.evaluateJavascript(
      source:
          '''
        var event = new CustomEvent("onChangeTornMode", {
          detail: { checked: $dark }
        });
        window.dispatchEvent(event);
      ''',
    );
  }

  Future<void> updatePullToRefresh(BrowserRefreshSetting? value) async {
    if (value == BrowserRefreshSetting.pull || value == BrowserRefreshSetting.both) {
      _pullToRefreshController!.setEnabled(true);
    } else {
      _pullToRefreshController!.setEnabled(false);
    }
  }

  bool _fullScreenAndWidgetHide() {
    return _webViewProvider.currentUiMode == UiMode.fullScreen && _settingsProvider.fullScreenRemovesWidgets;
  }

  Future<void> closeBrowserFromOutside() async {
    if (_browserExitRefused) {
      _exitBrowserToApp();
      return;
    }
    _webViewProvider.setCurrentUiMode(UiMode.window, context);
    await Future.delayed(const Duration(milliseconds: 150));
    if (mounted) {
      if (_exitBrowserToApp() || _webViewProvider.webViewSplitActive) _checkIfTargetsAttackedAndRevertChaining();
    }
  }

  bool get _browserExitRefused =>
      _webViewProvider.splitBrowsersActive &&
      !_webViewProvider.webViewSplitActive &&
      !_webViewProvider.splitBrowserCanExitToApp;

  bool _exitBrowserToApp() {
    if (_webViewProvider.webViewSplitActive) return false;
    if (_browserExitRefused) {
      _webViewProvider.closeSplitDevTools();
      BotToast.showText(
        text: "Close the empty panel first",
        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
        contentColor: Colors.grey[800]!,
        duration: const Duration(seconds: 2),
        contentPadding: const EdgeInsets.all(10),
      );
      return false;
    }
    if (!_webViewProvider.splitBrowsersActive) {
      _webViewProvider.browserShowInForeground = false;
      return true;
    }
    final SplitGroup group = _webViewProvider.getTabByUid(_tabUid)?.group ?? SplitGroup.main;
    return _webViewProvider.exitBrowserSlotToApp(_webViewProvider.slotOfGroup(group));
  }

  void _exitFullScreenFromJS() {
    log('[_exitFullScreenFromJS] Called');
    // Only exit fullscreen if we are currently in fullscreen mode
    if (_webViewProvider.currentUiMode == UiMode.fullScreen) {
      log('[_exitFullScreenFromJS] Currently in fullscreen, exiting');
      _webViewProvider.setCurrentUiMode(UiMode.window, context);
    } else {
      log('[_exitFullScreenFromJS] Not in fullscreen mode, current mode: ${_webViewProvider.currentUiMode}');
    }
  }

  /// Updates attacked targets if we are in a chaining browser and then cancels the chain
  void _checkIfTargetsAttackedAndRevertChaining({bool split = false}) {
    String message = "";
    if (_isChainingBrowser && !(_chainingPayload?.skipAutoUpdate ?? false)) {
      if (_chainingPayload!.war && _lastAttackedMembers.isNotEmpty) {
        message = split
            ? 'Updating member'
            : '${_lastAttackedMembers.length} attacked targets will auto update in a few seconds!';
        _w!.updateSomeMembersAfterAttack(lastAttackedMembers: _lastAttackedMembers);
        _lastAttackedMembers.clear();
      } else if (!_chainingPayload!.war && _lastAttackedTargets.isNotEmpty) {
        message = split
            ? 'Updating target'
            : '${_lastAttackedTargets.length} attacked targets will auto update in a few seconds!';
        _targetsProvider.updateTargetsAfterAttacks(lastAttackedTargets: _lastAttackedTargets);
        _lastAttackedTargets.clear();
      }
    }

    if (message.isNotEmpty) {
      BotToast.showText(
        text: message,
        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
        contentColor: Colors.grey[800]!,
        duration: Duration(seconds: split ? 1 : 4),
        contentPadding: const EdgeInsets.all(10),
      );
    }
  }

  Future<void> _assessNotificationPermissions() async {
    if (Platform.isAndroid) {
      await assessExactAlarmsPermissionsAndroid(context, _settingsProvider);
    }
  }

  void _onProgressAnimationUpdate() {
    if (mounted) _animatedProgress.value = _progressAnimation.value;
  }

  void _animateProgressTo(double newProgress) {
    if (!mounted) return;

    final currentProgress = _animatedProgress.value;
    final targetProgress = newProgress;

    if (targetProgress < currentProgress && currentProgress > 0.1) return;

    if (_settingsProvider.loadBarBrowser && _webViewProvider.isTabUidOnScreen(_tabUid)) {
      _progressAnimation.removeListener(_onProgressAnimationUpdate);
      _progressAnimation = Tween<double>(
        begin: currentProgress,
        end: targetProgress,
      ).animate(CurvedAnimation(parent: _progressController, curve: Curves.easeOut));
      _progressAnimation.addListener(_onProgressAnimationUpdate);

      _progressController.reset();
      _progressController.forward();
    } else {
      _progressController.stop();
      _animatedProgress.value = targetProgress;
    }

    if (targetProgress >= 1.0) {
      Future.delayed(const Duration(milliseconds: 400), () {
        if (mounted && _progress >= 1.0) {
          setState(() {
            _animatedProgress.value = 1.0;
          });
        }
      });
    }
  }
}

class DownloadProgressToast extends StatefulWidget {
  final String fileName;
  final Stream<int> progress;
  final CancelToken cancelToken;
  final VoidCallback cancelFunc;

  DownloadProgressToast({
    required this.fileName,
    required this.progress,
    required this.cancelToken,
    required this.cancelFunc,
  });

  @override
  DownloadProgressToastState createState() => DownloadProgressToastState();
}

class DownloadProgressToastState extends State<DownloadProgressToast> {
  late StreamSubscription<int> _subscription;
  int last = 0;

  @override
  void initState() {
    super.initState();
    _subscription = widget.progress.listen((data) {
      setState(() {
        last = data;
      });
    });
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }

  void hideToast() {
    widget.cancelFunc();
  }

  void cancelDownload() {
    widget.cancelToken.cancel("User canceled download");
  }

  @override
  Widget build(BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width - 80;

    return Material(
      type: MaterialType.transparency,
      child: Container(
        width: screenWidth,
        padding: const EdgeInsets.fromLTRB(8.0, 4.0, 8.0, 4.0),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: Colors.grey[700]),
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 5),
              Text(widget.fileName, style: const TextStyle(color: Colors.white)),
              const SizedBox(height: 5),
              LinearProgressIndicator(
                value: last / 100,
                backgroundColor: Colors.grey[300],
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.green),
                minHeight: 10,
                borderRadius: BorderRadius.circular(10),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    child: const Text("Hide", style: TextStyle(color: Colors.white)),
                    onPressed: hideToast,
                  ),
                  const SizedBox(width: 10),
                  TextButton(
                    child: const Text("Cancel", style: TextStyle(color: Colors.white)),
                    onPressed: cancelDownload,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
