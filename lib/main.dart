// Dart imports:
import 'dart:async';
import 'dart:developer';
import 'dart:io';
import 'dart:ui';

// Package imports:
import 'package:accessibility_tools/accessibility_tools.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:bot_toast/bot_toast.dart';
import 'package:cloud_functions/cloud_functions.dart';
// Useful for functions debugging
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
// Flutter imports:
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kProfileMode;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:home_widget/home_widget.dart';
import 'package:provider/provider.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:toastification/toastification.dart';

// Project imports:
import 'package:torn_pda/drawer.dart';
import 'package:torn_pda/firebase_options.dart';
import 'package:torn_pda/models/backup/prefs_backup_model.dart';
import 'package:torn_pda/pages/travel/foreign_stock_page.dart';
import 'package:torn_pda/providers/api/api_caller.dart';
import 'package:torn_pda/providers/attacks_provider.dart';
import 'package:torn_pda/providers/audio_controller.dart';
import 'package:torn_pda/providers/awards_provider.dart';
import 'package:torn_pda/providers/chain_status_controller.dart';
import 'package:torn_pda/providers/chat/pda_chat_hosts.dart';
import 'package:torn_pda/providers/profile_api_calls_controller.dart';
import 'package:torn_pda/providers/pip_controller.dart';
import 'package:torn_pda/providers/crimes_provider.dart';
import 'package:torn_pda/providers/feedback_account_controller.dart';
import 'package:torn_pda/providers/feedback_controller.dart';
import 'package:torn_pda/providers/friends_provider.dart';
import 'package:torn_pda/providers/inventory_provider.dart';
import 'package:torn_pda/providers/periodic_execution_controller.dart';
import 'package:torn_pda/providers/player_notes_controller.dart';
import 'package:torn_pda/providers/player_search_controller.dart';
import 'package:torn_pda/providers/quick_items_faction_provider.dart';
import 'package:torn_pda/providers/quick_items_provider.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/shortcuts_provider.dart';
import 'package:torn_pda/providers/spies_controller.dart';
import 'package:torn_pda/providers/stakeouts_controller.dart';
import 'package:torn_pda/providers/targets_provider.dart';
import 'package:torn_pda/providers/terminal_provider.dart';
import 'package:torn_pda/providers/notification_permission_controller.dart';
import 'package:torn_pda/providers/restock_widget_topics_controller.dart';
import 'package:torn_pda/providers/squawk_controller.dart';
import 'package:torn_pda/providers/territory_alerts_controller.dart';
import 'package:torn_pda/providers/territory_history_controller.dart';
import 'package:torn_pda/providers/territory_map_controller.dart';
import 'package:torn_pda/providers/territory_map_usage.dart';
import 'package:torn_pda/providers/territory_share_controller.dart';
import 'package:torn_pda/providers/territory_wars_controller.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/trades_provider.dart';
import 'package:torn_pda/providers/user_controller.dart';
import 'package:torn_pda/providers/userscripts_provider.dart';
import 'package:torn_pda/providers/ffscouter_activity_controller.dart';
import 'package:torn_pda/providers/ffscouter_cache_controller.dart';
import 'package:torn_pda/providers/ffscouter_flights_controller.dart';
import 'package:torn_pda/providers/ffscouter_hit_calling_controller.dart';
import 'package:torn_pda/providers/ffscouter_notes_controller.dart';
import 'package:torn_pda/providers/ffscouter_premium_controller.dart';
import 'package:torn_pda/providers/map_hosts_controller.dart';
import 'package:torn_pda/providers/war_controller.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/torn-pda-native/auth/native_auth_provider.dart';
import 'package:torn_pda/torn-pda-native/auth/native_user_provider.dart';
import 'package:torn_pda/torn-pda-native/stats/stats_controller.dart';
import 'package:torn_pda/torn-pda-native/stats/usage_counters.dart';
import 'package:torn_pda/utils/app_icon_menu.dart';
import 'package:torn_pda/utils/appwidget/pda_widget.dart';
import 'package:torn_pda/utils/background_inbox.dart';
import 'package:torn_pda/utils/background_prefs.dart';
import 'package:torn_pda/utils/chat_notifications.dart';
import 'package:torn_pda/utils/connectivity/connectivity_handler.dart';
import 'package:torn_pda/utils/crashlytics_identity.dart';
import 'package:torn_pda/utils/exit_info.dart';
import 'package:torn_pda/utils/http_overrides.dart';
import 'package:torn_pda/utils/live_activities/live_activity_bridge.dart';
import 'package:torn_pda/utils/live_activities/live_activity_racing_controller.dart';
import 'package:torn_pda/utils/live_activities/live_activity_travel_controller.dart';
import 'package:torn_pda/utils/notification.dart';
import 'package:torn_pda/utils/sembast_db.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/shared_prefs_backup.dart';
import 'package:torn_pda/widgets/chaining/chain_mini_window.dart';
import 'package:torn_pda/widgets/chat/chat_overlay.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';
import 'package:torn_pda/widgets/pip/pip_player_picker.dart';
import 'package:torn_pda/widgets/pip/pip_view.dart';
import 'package:torn_pda/widgets/webviews/browser_engine_prewarm.dart';
import 'package:torn_pda/widgets/webviews/dev_tools/dev_tools_main.dart';
import 'package:torn_pda/widgets/webviews/split_divider.dart';
import 'package:torn_pda/widgets/webviews/webview_tabslist.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:workmanager/workmanager.dart';

// TODO (App release)
const String appVersion = '4.1.2';
const String androidCompilation = '737';
const String iosCompilation = '737';

/// All Firestore fields related to alerts configuration
/// Used for auth recovery and local backup restoration
/// (add new alert fields here when implementing new alerts)
// In sync with RECOVERY_FIELDS in players.ts
const List<String> kAlertFirestoreFields = [
  "discrete",
  "vibration",
  "travelNotification",
  "travelStocksInNotification",
  "foreignRestockNotification",
  "foreignRestockNotificationOnlyCurrentCountry",
  "foreignRestockNotificationOnlyLanded",
  "foreignRestockNotificationSellout",
  "cityShopRestockNotification",
  "cityShopOnlyConfirmed",
  "cityShopOnlyInTorn",
  "cityShopHoursEnabled",
  "cityShopHoursFrom",
  "cityShopHoursTo",
  "abroadStayNotification",
  "abroadStayIntervals",
  "abroadStayIncludeHospital",
  "energyNotification",
  "nerveNotification",
  "lifeNotification",
  "hospitalNotification",
  "drugsNotification",
  "medicalNotification",
  "boosterNotification",
  "racingNotification",
  "messagesNotification",
  "eventsNotification",
  "eventsFilter",
  "refillsNotification",
  "refillsTime",
  "refillsRequested",
  "stockMarketNotification",
  "stockMarketShares",
  "factionAssistMessage",
  "retalsNotification",
  "retalsNotificationHost",
  "retalsNotificationDonor",
  "factionHeadlinesNotification",
  "forumsSubscriptionsNotification",
  "lootAlerts",
  "lootRangersNotification",
  "lootAlertAheadSeconds",
  "lootRangersAheadSeconds",
  "workStatsNotification",
  "workStatsManualLaborTarget",
  "workStatsIntelligenceTarget",
  "workStatsEnduranceTarget",
];

bool appHasBeenUpdated = false;
bool appIsFirstRun = false;

// TODO (App release)
// Note: if using Windows and calling HTTP functions, we need to change the URL in [firebase_functions.dart]
const bool pointFunctionsEmulatorToLocal = false;

// TODO (App release)
const bool enableWakelockForDebug = true;

const enableAccessibilityTools = false;

bool logAndShowToUser = false;

final FirebaseAnalytics? analytics = Platform.isWindows ? null : FirebaseAnalytics.instance;
final FirebaseRemoteConfig remoteConfig = FirebaseRemoteConfig.instance;

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

final StreamController<ReceivedNotification> didReceiveLocalNotificationStream =
    StreamController<ReceivedNotification>.broadcast();

final StreamController<String?> selectNotificationStream = StreamController<String?>.broadcast();

bool exactAlarmsPermissionAndroid = false;

bool syncTheme = false;

Future? mainSettingsLoaded;

bool justImportedFromLocalBackup = false;

bool isStatusBarShown = false;

double kSdkIos = 0;
int kSdkAndroid = 0;

bool _isFirebaseInitialized = false;

class ReceivedNotification {
  ReceivedNotification({required this.id, required this.title, required this.body, required this.payload});

  final int id;
  final String title;
  final String body;
  final String payload;
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();

  await PrefsDatabase.waitUntilReadable();

  // Drain FCM inboxes saved in background (e.g., stock alerts) into Prefs so we can show them on launch
  await drainFcmInbox();

  // Sync background-safe preferences
  Object? syncPrefsError;
  StackTrace? syncPrefsStack;
  try {
    await Prefs().syncBackgroundPrefs();
  } catch (e, stackTrace) {
    log("Error syncing background prefs: $e");
    syncPrefsError = e;
    syncPrefsStack = stackTrace;
  }

  try {
    for (final key in (await PrefsDatabase.getKeys()).where(isOldChatKey)) {
      await PrefsDatabase.remove(key);
    }
  } catch (_) {}

  if (Platform.isAndroid && await Prefs().getBrowserRemoteDebugging()) {
    try {
      await InAppWebViewController.setWebContentsDebuggingEnabled(true);
    } catch (_) {}
  }

  // Core initialization
  Object? compilationError;
  StackTrace? compilationStack;
  try {
    await _initializeAppCompilation();
  } catch (e, stackTrace) {
    log("Error initializing app compilation: $e");
    compilationError = e;
    compilationStack = stackTrace;
  }
  await _initializePlatformSpecifics();
  await _initializeBackupAndTheme(widgetsBinding);
  _startDebugWakelock();
  await _initializeFirebase();
  if (syncPrefsError != null) {
    logErrorToCrashlytics(
      "Error syncing background prefs",
      "Background prefs sync failed: $syncPrefsError",
      syncPrefsStack,
    );
  }
  final prefsRepair = await PrefsDatabase.getString(PrefsDatabase.repairKey, '');
  if (prefsRepair.isNotEmpty) {
    logErrorToCrashlytics("Damaged prefs file", "Damaged prefs file: $prefsRepair", StackTrace.current);
  }
  if (compilationError != null) {
    logErrorToCrashlytics(
      "Error initializing app compilation",
      "App compilation init failed: $compilationError",
      compilationStack,
    );
  }
  if (_isFirebaseInitialized) {
    unawaited(ExitInfo.reportPreviousExits());
    unawaited(StatsController.chat.flush());
    unawaited(UsageCounters.flush());
  }
  await _initializeWorkManager();
  await _initializeHomeWidget();
  await _initializeGetXControllers();
  await _initializeNotifications();
  await _initializePlatformPlugins();
  await _initializeAudioAndConnectivity();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<TargetsProvider>(create: (context) => TargetsProvider()),
        ChangeNotifierProvider<AttacksProvider>(create: (context) => AttacksProvider()),
        ChangeNotifierProvider<ThemeProvider>(create: (context) => ThemeProvider()),
        ChangeNotifierProvider<SettingsProvider>(create: (context) => SettingsProvider()),
        ChangeNotifierProvider<FriendsProvider>(create: (context) => FriendsProvider()),
        ChangeNotifierProvider<CrimesProvider>(create: (context) => CrimesProvider()),
        ChangeNotifierProvider<QuickItemsProvider>(create: (context) => QuickItemsProvider()),
        ChangeNotifierProvider<InventoryProvider>(create: (context) => InventoryProvider()),
        ChangeNotifierProvider<QuickItemsProviderFaction>(create: (context) => QuickItemsProviderFaction()),
        ChangeNotifierProvider<TradesProvider>(create: (context) => TradesProvider()),
        ChangeNotifierProvider<ShortcutsProvider>(create: (context) => ShortcutsProvider()),
        ChangeNotifierProvider<AwardsProvider>(create: (context) => AwardsProvider()),
        ChangeNotifierProvider<TerminalProvider>(create: (context) => TerminalProvider()),
        ChangeNotifierProvider<WebViewProvider>(create: (context) => WebViewProvider()),
        ChangeNotifierProvider<UserScriptsProvider>(create: (context) => UserScriptsProvider()),
        ChangeNotifierProvider<NativeAuthProvider>(create: (context) => NativeAuthProvider()),
        ChangeNotifierProvider<NativeUserProvider>(create: (context) => NativeUserProvider()),
        ChangeNotifierProvider<TerritoryMapController>(create: (context) => TerritoryMapController()),
        ChangeNotifierProvider<SquawkController>(create: (context) => SquawkController()),
        ChangeNotifierProvider<TerritoryWarsController>(create: (context) => TerritoryWarsController()),
        ChangeNotifierProvider<TerritoryAlertsController>(create: (context) => TerritoryAlertsController()),
        Provider<RestockWidgetTopicsController>(create: (context) => RestockWidgetTopicsController()),
        ChangeNotifierProvider<NotificationPermissionController>(
          create: (context) => NotificationPermissionController(),
        ),
        ChangeNotifierProvider<ForeignStockCountryController>(create: (context) => ForeignStockCountryController()),
        ChangeNotifierProvider<TerritoryHistoryController>(create: (context) => TerritoryHistoryController()),
        ChangeNotifierProvider<TerritoryShareController>(create: (context) => TerritoryShareController()),
        Provider<TerritoryMapUsage>(create: (context) => TerritoryMapUsage()),
      ],
      child: ChatScope(chat: pdaChat(), child: MyApp()),
    ),
  );

  if (Platform.isAndroid) {
    unawaited(
      widgetsBinding.waitUntilFirstFrameRasterized
          // Covers the prewarm webview too
          .then((_) => Future.delayed(const Duration(seconds: 10)))
          .then((_) => const MethodChannel('tornpda.channel').invokeMethod("confirmHcppLaunch"))
          .catchError((_) {}),
    );
  }
}

class MyApp extends StatefulWidget {
  @override
  State<MyApp> createState() => MyAppState();
}

class MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late ThemeProvider _themeProvider;
  late WebViewProvider _webViewProvider;

  late Future _mainBrowserPreferencesLoaded;

  late Widget _mainBrowser;
  final GlobalKey _mainBrowserKey = GlobalKey();
  final GlobalKey _homeDrawerKey = GlobalKey();
  final List<NavigatorObserver> _homeObservers = [
    pdaChat().windows.homeWatch,
    if (_isFirebaseInitialized && analytics != null) Get.find<StatsController>().homeObserver,
  ];
  final GlobalKey _devToolsKey = GlobalKey();
  final FocusNode _devToolsFocusNode = FocusNode(canRequestFocus: false, skipTraversal: true);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    pdaChat().session.start(login: PdaChatLogin(context.read<NativeUserProvider>()));

    _mainBrowserPreferencesLoaded = _loadMainBrowserPreferences();

    ever(Get.find<PipController>().inPip, (bool active) {
      // Skipped in background, after the X
      final state = WidgetsBinding.instance.lifecycleState;
      if (!active && mounted && state != AppLifecycleState.paused && state != AppLifecycleState.hidden) {
        _setSplitScreenPosition();
      }
    });

    // Callback to force the browser back to full screen if there is a system request to revert
    // Might happen when app is on the background or when only the top is being extended
    SystemChrome.setSystemUIChangeCallback((systemOverlaysAreVisible) async {
      if (_webViewProvider.currentUiMode == UiMode.fullScreen && systemOverlaysAreVisible) {
        _webViewProvider.setCurrentUiMode(UiMode.fullScreen, context);
      }
    });

    // Keeps the webviews across layout changes
    _mainBrowser = Consumer<WebViewProvider>(
      key: _mainBrowserKey,
      builder: (context, w, child) {
        return Visibility(
          maintainState: true,
          visible: w.browserShowInForeground || w.webViewSplitActive,
          child: w.stackView,
        );
      },
    );
  }

  @override
  void didChangeMetrics() async {
    // Assess the split screen condition after the device or window metrics change
    if (!Get.find<PipController>().inPip.value) _setSplitScreenPosition();

    isStatusBarShown = MediaQuery.of(context).padding.top > 0;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isFirebaseInitialized) {
      StatsController.chat.flush();
      UsageCounters.flush();
    }
  }

  @override
  void didHaveMemoryPressure() {
    // Free background tabs' native WebViews under memory pressure so Android is less likely to kill
    // the shared renderer (which is seen as a spontaneous tab reload)
    //
    // Only while the app is in use: Android delivers TRIM_MEMORY_UI_HIDDEN every single time the
    // app is minimised and Flutter forwards it here with no level attached
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;

    try {
      _webViewProvider.hibernateInactiveTabs();
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _devToolsFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _themeProvider = Provider.of<ThemeProvider>(context);

    // https://github.com/flutter/flutter/issues/126585
    MediaQuery.viewInsetsOf(context).bottom;

    final ThemeData theme = ThemeData(
      cardColor: _themeProvider.cardColor,
      cardTheme: CardThemeData(
        // Material 3 overrides
        surfaceTintColor: _themeProvider.cardSurfaceTintColor,
        color: _themeProvider.cardColor,
      ),
      appBarTheme: AppBarTheme(
        systemOverlayStyle: SystemUiOverlayStyle.light,
        surfaceTintColor: _themeProvider.currentTheme == AppTheme.extraDark ? Colors.black : null,
        backgroundColor: _themeProvider.statusBar,
      ),
      primarySwatch: Colors.blueGrey,
      useMaterial3: _themeProvider.useMaterial3,
      brightness: _themeProvider.currentTheme == AppTheme.light ? Brightness.light : Brightness.dark,
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: _themeProvider.accesibilityNoTextColors
              ? WidgetStateProperty.all(_themeProvider.mainText)
              : null,
        ),
      ),
    );

    // Inside of Navigator so that even if DrawerPage is replaced (we push another route), the
    // reference to this widget is not lost. Key prevents unnecessary rebuilds.
    final homeDrawer = Navigator(
      key: _homeDrawerKey,
      observers: _homeObservers,
      onGenerateRoute: (settings) {
        return MaterialPageRoute(settings: settings, builder: (BuildContext _) => DrawerPage());
      },
    );

    return ToastificationWrapper(
      child: MaterialApp(
        title: 'Torn PDA',
        navigatorKey: navigatorKey,
        theme: theme,
        debugShowCheckedModeBanner: false,
        builder: (context, child) {
          final Widget content = (enableAccessibilityTools && kDebugMode)
              ? AccessibilityTools(
                  // Set to null to disable tap area checking
                  minimumTapAreas: null,
                  // Check for semantic labels
                  checkSemanticLabels: true,
                  // Check for flex overflows
                  checkFontOverflows: false,
                  // Check for image labels
                  checkImageLabels: false,
                  // Set how much info about issues is printed
                  logLevel: LogLevel.verbose,
                  // Set where the buttons are placed
                  buttonsAlignment: ButtonsAlignment.bottomRight,
                  // Enable or disable draging the buttons around
                  enableButtonsDrag: true,
                  child: child!,
                )
              : child!;

          // Warm the Android WebView engine offstage (1x1, behind content, non-blocking) to avoid the
          // #2843 cold-start onWebViewCreated drop. Can be changed via RC
          // Notices above the chat windows
          return BotToastInit()(
            context,
            Stack(
              alignment: Alignment.topLeft,
              children: [
                const BrowserEnginePrewarm(),
                PipHost(child: content),
                if (pdaChat().session.engineEnabled)
                  ValueListenableBuilder(
                    valueListenable: pdaChat().session.remoteEnabled,
                    builder: (_, on, _) => on ? ChatOverlay(navigatorKey: navigatorKey) : const SizedBox.shrink(),
                  ),
                const ChainMiniHost(),
              ],
            ),
          );
        },
        navigatorObservers: [
          BotToastNavigatorObserver(),
          pdaChat().windows.rootWatch,
          if (_isFirebaseInitialized && analytics != null) Get.find<StatsController>().rootObserver,
        ],
        scrollBehavior: !Platform.isWindows
            ? null
            : const MaterialScrollBehavior().copyWith(
                dragDevices: {
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.touch,
                  PointerDeviceKind.stylus,
                  PointerDeviceKind.unknown,
                },
              ),
        home: FutureBuilder(
          future: _mainBrowserPreferencesLoaded,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return Container(color: _themeProvider.secondBackground);
            }

            return Consumer2<SettingsProvider, WebViewProvider>(
              builder: (context, sProvider, wProvider, child) {
                final homeDrawerWidget = child!;
                Widget home;

                // Use IndexedStack for normal mode (non-split screen)
                if (!wProvider.webViewSplitActive && wProvider.splitDevToolsSlot == null) {
                  // IndexedStack: drawer at index 0, browser placeholder at index 1
                  home = IndexedStack(
                    index: wProvider.browserShowInForeground ? 1 : 0,
                    children: [
                      // Index 0: Drawer visible
                      Stack(children: [homeDrawerWidget, const AppBorder()]),
                      // Index 1: Browser mode - drawer hidden but maintains state
                      Stack(children: [_mainBrowser, const AppBorder()]),
                    ],
                  );
                } else {
                  // Split screen mode: normal rendering (both widgets visible)
                  final bool appLeft =
                      wProvider.splitRightSlot != null && wProvider.splitLeftSlot == SplitSlotContent.app;
                  final bool appRight = wProvider.splitRightSlot == SplitSlotContent.app;
                  final bool devToolsLeft = wProvider.splitLeftSlot == SplitSlotContent.devTools;
                  final bool devToolsRight = wProvider.splitRightSlot == SplitSlotContent.devTools;
                  final Widget appInSlot = Stack(
                    fit: StackFit.expand,
                    children: [
                      Offstage(
                        offstage: devToolsLeft || devToolsRight,
                        child: MediaQuery.removePadding(
                          context: context,
                          removeLeft: appRight,
                          removeRight: appLeft,
                          child: homeDrawerWidget,
                        ),
                      ),
                      if (devToolsLeft || devToolsRight)
                        Focus(
                          focusNode: _devToolsFocusNode,
                          child: DevToolsMainPage(key: _devToolsKey, initialIndex: wProvider.splitDevToolsTabIndex),
                        ),
                      const Positioned.fill(child: TabDropZone(label: "Open here")),
                    ],
                  );
                  // Keyboard only shrinks the DevTools
                  final Widget browserInSlot = ListenableBuilder(
                    listenable: _devToolsFocusNode,
                    builder: (context, child) => MediaQuery.removeViewInsets(
                      context: context,
                      removeBottom: (devToolsLeft || devToolsRight) && _devToolsFocusNode.hasFocus,
                      child: child!,
                    ),
                    child: _mainBrowser,
                  );
                  if (appLeft || appRight || devToolsLeft || devToolsRight) {
                    final EdgeInsets screenPadding = MediaQuery.paddingOf(context);
                    home = Stack(
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            return Row(
                              children: [
                                SizedBox(
                                  width: splitLeftSlotWidth(
                                    constraints.maxWidth,
                                    wProvider.splitScreenRatio,
                                    leftInset: screenPadding.left,
                                    rightInset: screenPadding.right,
                                  ),
                                  child: appLeft || devToolsLeft ? appInSlot : browserInSlot,
                                ),
                                SplitDivider(
                                  width: constraints.maxWidth,
                                  ratio: wProvider.splitScreenRatio,
                                  onRatioChanged: (ratio) => wProvider.splitScreenRatio = ratio,
                                  leftInset: screenPadding.left,
                                  rightInset: screenPadding.right,
                                ),
                                Expanded(child: appLeft || devToolsLeft ? browserInSlot : appInSlot),
                              ],
                            );
                          },
                        ),
                        const AppBorder(),
                      ],
                    );
                  } else {
                    // Fallback to normal stack if split screen conditions not met
                    home = Stack(children: [homeDrawerWidget, _mainBrowser, const AppBorder()]);
                  }
                }

                return PopScope(
                  // Only exit app if user allows and we are not in the browser
                  canPop: sProvider.onBackButtonAppExit == "exit" && !wProvider.browserShowInForeground,
                  onPopInvokedWithResult: (didPop, result) async {
                    if (didPop) return;
                    // If we can't pop, decide if we open the drawer or go backwards in the browser
                    final WebViewProvider w = Provider.of<WebViewProvider>(context, listen: false);
                    if (w.browserShowInForeground) {
                      // Browser is in front, delegate the call
                      w.tryGoBack();
                    } else if (!Get.isRegistered<PipController>() || !Get.find<PipController>().cancelPick()) {
                      _openDrawerIfPossible();
                    }
                  },
                  child: PipSelectionBackGuard(child: home),
                );
              },
              child: homeDrawer,
            );
          },
        ),
      ),
    );
  }

  Future<void> _openDrawerIfPossible() async {
    final SettingsProvider s = Provider.of<SettingsProvider>(context, listen: false);
    if (routeWithDrawer) {
      // Open drawer instead
      s.willPopShouldOpenDrawerStream.add(true);
    } else {
      s.willPopShouldGoBackStream.add(true);
    }
  }

  void _setSplitScreenPosition() {
    // Not post-frame, avoids a stale split
    _webViewProvider.updateSplitScreenWidth(MediaQueryData.fromView(View.of(context)).size.width);

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: _themeProvider.statusBar,
        systemNavigationBarColor: _themeProvider.statusBar,
        systemNavigationBarIconBrightness: Brightness.light,
        statusBarIconBrightness: Brightness.light,

        // iOS
        statusBarBrightness: Brightness.dark,
      ),
    );
  }

  /// This is mostly needed in case we start the app with split screen or directly with the browser as main view
  Future _loadMainBrowserPreferences() async {
    _webViewProvider = Provider.of<WebViewProvider>(context, listen: false);
    Get.find<StatsController>().webViews = _webViewProvider;
    await _webViewProvider.restorePreferences();

    /// DOC
    ///
    /// Before initializing the WebView, call the WebViewEnvironment.getAvailableVersion() static method to
    /// check whether the required WebView2 Runtime is installed or not on the user system.
    ///
    /// TODO: alert users?
    ///
    /// WebView2 Runtime is ship in box with Windows 11, but it may not be installed on Windows 10 devices.
    ///
    /// If it isn't installed, the method will return null, so consider how to distribute the WebView2 Runtime.
    ///
    /// Option 1: tell user to install WebView2 Runtime from this page:
    /// https://developer.microsoft.com/en-us/microsoft-edge/webview2/?form=MA13LH
    ///
    /// Option 2: choose one of the distribution method described in detail here:
    /// https://docs.microsoft.com/en-us/microsoft-edge/webview2/concepts/distribution
    ///
    /// Also, on Windows Platform, we should create a WebViewEnvironment with a custom user data folder, as
    /// the default one is where the .exe goes (which is read-only).
    if (Platform.isWindows) {
      final localAppData = Platform.environment['APPDATA'];
      _webViewProvider.webViewEnvironment = await WebViewEnvironment.create(
        settings: WebViewEnvironmentSettings(userDataFolder: '$localAppData\\com.manuito\\torn_pda\\webview_windows'),
      );
    }

    // Assess the split screen condition right after launch, in case the device is already in wide screen
    // position (needed for Android & Windows). This is also needed if the screen is splitted in order to avoid
    // loading the Drawer and disposing it immediately while its prefs are being retrieved
    _setSplitScreenPosition();

    // Native user status check and auth time check
    final NativeUserProvider nativeUser = context.read<NativeUserProvider>();
    final NativeAuthProvider nativeAuth = context.read<NativeAuthProvider>();
    await nativeUser.loadPreferences();
    await nativeAuth.loadPreferences();
  }
}

/// Initialize app compilation and detect updates
Future<void> _initializeAppCompilation() async {
  final String currentCompilation = Platform.isAndroid ? androidCompilation : iosCompilation;
  String lastSavedAppCompilation = await Prefs().getAppCompilation();

  if (lastSavedAppCompilation.isNotEmpty && lastSavedAppCompilation != currentCompilation) {
    // App has been updated
    appHasBeenUpdated = true;
    log("📜 App updated: $lastSavedAppCompilation → $currentCompilation");
    await Prefs().setPreviousAppCompilation(lastSavedAppCompilation);
    await Prefs().setAppCompilation(currentCompilation);
  } else if (lastSavedAppCompilation.isEmpty) {
    // First app run
    appIsFirstRun = true;
    await Prefs().setAppCompilation(currentCompilation);
    log("📜 First app run, saved compilation: $currentCompilation");
  }
}

Future<void> handleNotificationResponse(NotificationResponse notificationResponse) async {
  try {
    final payload = notificationResponse.payload;

    final chatTap = await handleTornChatResponse(notificationResponse);
    if (chatTap != null) {
      selectNotificationStream.add(pdaChat().session.dmTapPayload(chatTap.$1, chatTap.$2));
      return;
    }

    if (payload != null) {
      log('Notification payload: $payload');
      selectNotificationStream.add(payload);
    }
  } catch (e, stackTrace) {
    log("Error handling notification response: $e");
    logErrorToCrashlytics(
      "Error handling notification response",
      "Notification response handler failed: $e",
      stackTrace,
    );
  }
}

Future<void> _initializePlatformSpecifics() async {
  try {
    if (Platform.isIOS) {
      final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
      final IosDeviceInfo iosInfo = await deviceInfo.iosInfo;
      kSdkIos = double.tryParse(iosInfo.systemVersion.split('.').take(2).join('.')) ?? 99;
      log("iOS SDK Version: $kSdkIos");

      // Workaround for Flutter bug on iPadOS 26.x: FlutterViewController sends fake touch
      // events at (0,0) to signal status bar taps, which inadvertently dismiss overlays
      // (dialogs, popups, bottom sheets, drawers). Cancel any pointer events at Offset.zero.
      // Only applied on iPads to preserve scroll-to-top on iPhones.
      // See: https://github.com/flutter/flutter/issues/177992
      // TODO: remove once Flutter stable includes the fix from PR #179643
      if (iosInfo.model.toLowerCase().contains('ipad')) {
        GestureBinding.instance.pointerRouter.addGlobalRoute((PointerEvent event) {
          if (event.position == Offset.zero) {
            GestureBinding.instance.cancelPointer(event.pointer);
          }
        });
        log("iPadOS overlay dismiss workaround installed");
      }
    } else if (Platform.isAndroid) {
      final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
      final AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;
      kSdkAndroid = androidInfo.version.sdkInt;
      log("Android SDK Version: $kSdkAndroid");
    }
  } catch (e, stackTrace) {
    log("Error initializing platform specifics: $e");
    logErrorToCrashlytics(
      "Error initializing platform specifics",
      "Platform specifics initialization failed: $e",
      stackTrace,
    );
  }
}

Future<void> _initializeBackupAndTheme(WidgetsBinding widgetsBinding) async {
  try {
    justImportedFromLocalBackup = await PrefsBackupService.importIfScheduled();
    await _shouldSyncDeviceTheme(widgetsBinding);
  } catch (e, stackTrace) {
    log("Error initializing backup and theme: $e");
    logErrorToCrashlytics(
      "Error initializing backup and theme",
      "Backup and theme initialization failed: $e",
      stackTrace,
    );
  }
}

void _startDebugWakelock() {
  try {
    if ((kDebugMode || kProfileMode) && enableWakelockForDebug) {
      log("########################################################");
      log("####### WAKELOCK ENABLED FOR DEBUGGING PURPOSES #######");
      log("########################################################");
      WakelockPlus.enable();
    }
  } catch (e, stackTrace) {
    log("Error setting up debug features: $e");
    logErrorToCrashlytics("Error setting up debug features", "Debug features setup failed: $e", stackTrace);
  }
}

Future<void> _initializeWorkManager() async {
  try {
    Workmanager().initialize(widgetBackgroundTaskDispatcher);
  } catch (e, stackTrace) {
    log("Error initializing WorkManager: $e");
    logErrorToCrashlytics("Error initializing WorkManager", "WorkManager initialization failed: $e", stackTrace);
  }
}

Future<void> _initializeHomeWidget() async {
  try {
    if (Platform.isAndroid) {
      HomeWidget.setAppGroupId('torn_pda');
    } else if (Platform.isIOS) {
      HomeWidget.setAppGroupId('group.com.manuito.tornpda');
    }
    final bool widgetInteractivitySupported = Platform.isAndroid || (Platform.isIOS && kSdkIos >= 17.0);

    if (widgetInteractivitySupported) {
      await HomeWidget.registerInteractivityCallback(onWidgetInteractivityCallback);
    } else {
      log("HomeWidget interactivity requires iOS 17.0; skipping registration (kSdkIos=$kSdkIos)");
    }

    await syncBackgroundRefreshWithWidgetInstallation();
  } catch (e, stackTrace) {
    log("Error initializing HomeWidget: $e");
    logErrorToCrashlytics("Error initializing HomeWidget", "HomeWidget initialization failed: $e", stackTrace);
  }
}

Future<void> _initializeGetXControllers() async {
  try {
    Get.put(StatsController(), permanent: true);
    Get.put(MapHostsController(), permanent: true);
    Get.put(AppIconMenuController(), permanent: true);
    Get.put(UserController(), permanent: true);
    Get.put(AudioController(), permanent: true);
    Get.put(SpiesController(), permanent: true);
    Get.put(ApiCallerController(), permanent: true);
    Get.put(WarController(), permanent: true);
    Get.put(FFScouterCacheController(), permanent: true);
    Get.put(FFScouterPremiumController(), permanent: true);
    Get.put(FFScouterFlightsController(), permanent: true);
    Get.put(FFScouterActivityController(), permanent: true);
    Get.put(FFScouterNotesController(), permanent: true);
    Get.put(FeedbackAccountController(), permanent: true);
    Get.put(FeedbackController(), permanent: true);
    Get.put(FFScouterHitCallingController(), permanent: true);
    Get.put(StakeoutsController(), permanent: true);
    Get.put(PlayerNotesController(), permanent: true);
    Get.put(PlayerSearchController(), permanent: true);
    Get.put(PeriodicExecutionController(), permanent: true);
    Get.put(ChainStatusController(), permanent: true);
    Get.put(ProfileApiCallsController(), permanent: true);
    Get.put(PipController(), permanent: true);
    pdaChat();

    final bool enableLiveUpdateBridge = Platform.isAndroid || (Platform.isIOS && kSdkIos >= 16.2);
    if (enableLiveUpdateBridge) {
      Get.put(LiveActivityBridgeController(), permanent: true);
    }
    if ((Platform.isIOS && kSdkIos >= 16.2) || (Platform.isAndroid && kSdkAndroid >= 26)) {
      Get.put(LiveActivityTravelController(), permanent: true);
    }
    if ((Platform.isIOS && kSdkIos >= 16.2) || (Platform.isAndroid && kSdkAndroid >= 26)) {
      Get.put(LiveActivityRacingController(), permanent: true);
    }
  } catch (e, stackTrace) {
    log("Error initializing GetX controllers: $e");
    logErrorToCrashlytics(
      "Error initializing GetX controllers",
      "GetX controllers initialization failed: $e",
      stackTrace,
    );
  }
}

Future<void> _initializeNotifications() async {
  try {
    tz.initializeTimeZones();

    if (Platform.isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin androidImplementation = flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()!;
      await androidImplementation.requestNotificationsPermission();
      exactAlarmsPermissionAndroid = await androidImplementation.canScheduleExactNotifications() ?? false;
    }

    const initializationSettingsAndroid = AndroidInitializationSettings('app_icon');
    final initializationSettingsIOS = DarwinInitializationSettings(
      notificationCategories: darwinNotificationCategories(reply: await BackgroundPrefs().getNativeChatReplyEnabled()),
    );
    const initizationSettingsWindows = WindowsInitializationSettings(
      appName: 'Torn PDA',
      appUserModelId: 'com.manuito.tornpda',
      guid: 'fdf9adab-cc5d-4660-aec3-f9b7e4b3e355',
    );

    final initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
      windows: initizationSettingsWindows,
    );

    await flutterLocalNotificationsPlugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: handleNotificationResponse,
      onDidReceiveBackgroundNotificationResponse: tornChatBackgroundResponse,
    );
    if (Platform.isIOS) listenTornChatReplies();

    final notificationAppLaunchDetails = await flutterLocalNotificationsPlugin.getNotificationAppLaunchDetails();
    if (notificationAppLaunchDetails?.didNotificationLaunchApp ?? false) {
      await Prefs().setBringBrowserForwardOnStart(true);
      Future.delayed(const Duration(seconds: 3)).then((value) {
        handleNotificationTap(notificationAppLaunchDetails!.notificationResponse);
      });
    }
  } catch (e, stackTrace) {
    log("Error initializing notifications: $e");
    logErrorToCrashlytics("Error initializing notifications", "Notifications initialization failed: $e", stackTrace);
  }
}

Future<void> _initializeFirebase() async {
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    _isFirebaseInitialized = true;

    if (!Platform.isWindows) {
      unawaited(_activateAppCheck());
      FirebaseMessaging.onBackgroundMessage(messagingBackgroundHandler);

      // Before the rest of the startup, which is where the fatals we cannot attribute happen
      await seedCrashlyticsIdentityFromStorage();
      if (Platform.isAndroid) {
        unawaited(
          HybridAndroidViewController.checkIfSupported()
              .then((active) => FirebaseCrashlytics.instance.setCustomKey("webview_hcpp", active))
              .catchError((_) {}),
        );
        unawaited(
          const MethodChannel('tornpda.channel')
              .invokeMethod<bool>("hcppTripped")
              .then((tripped) {
                if (tripped != true) return;
                FirebaseCrashlytics.instance.setCustomKey("webview_hcpp_tripped", true);
                FirebaseCrashlytics.instance.log("HCPP turned off after two launches without a frame");
              })
              .catchError((_) {}),
        );
        unawaited(
          const MethodChannel('tornpda.channel')
              .invokeMethod<int>("takeHcppTripEvent")
              .then((build) {
                if (build != null) analytics?.logEvent(name: "hcpp_tripped", parameters: {"build_number": build});
              })
              .catchError((_) {}),
        );
      }

      if (kDebugMode) {
        if (pointFunctionsEmulatorToLocal) {
          FirebaseFunctions.instanceFor(region: 'us-east4').useFunctionsEmulator('192.168.1.172', 5001);
        }
        await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(false);
      }

      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: false);
        return false;
      };

      FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterError;
    }
  } catch (e) {
    log("Error initializing Firebase: $e");
    _isFirebaseInitialized = false;
  }
}

// Silent on failure, not enforced yet
Future<void> _activateAppCheck() async {
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode ? const AndroidDebugProvider() : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode ? const AppleDebugProvider() : const AppleDeviceCheckProvider(),
    );
    await FirebaseAppCheck.instance.setTokenAutoRefreshEnabled(true);
  } catch (e) {
    log("Error activating App Check: $e");
  }
}

Future<void> _initializePlatformPlugins() async {
  try {
    HttpOverrides.global = MyHttpOverrides();
  } catch (e, stackTrace) {
    log("Error initializing platform plugins: $e");
    logErrorToCrashlytics(
      "Error initializing platform plugins",
      "Platform plugins initialization failed: $e",
      stackTrace,
    );
  }
}

Future<void> _initializeAudioAndConnectivity() async {
  try {
    AudioPlayer.global.setAudioContext(
      AudioContext(android: const AudioContextAndroid(audioFocus: AndroidAudioFocus.gainTransientMayDuck)),
    );

    if (await Prefs().getPdaConnectivityCheckRC()) {
      ConnectivityHandler.instance.initialize();
      ConnectivityHandler.instance.connectivityCheckEnabled = true;
    } else {
      ConnectivityHandler.instance.connectivityCheckEnabled = false;
    }
  } catch (e, stackTrace) {
    log("Error initializing audio and connectivity: $e");
    logErrorToCrashlytics(
      "Error initializing audio and connectivity",
      "Audio and connectivity initialization failed: $e",
      stackTrace,
    );
  }
}

/// Retrieves and changes Prefs() data directly (as providers have not yet been started)
/// to manage device theme sync with the app directly from the splash screen
/// (so that we avoid unintended light/dark containers as providers load in Drawer)
Future<void> _shouldSyncDeviceTheme(WidgetsBinding widgetsBinding) async {
  try {
    syncTheme = await Prefs().getSyncDeviceTheme();
    if (syncTheme) {
      final brightness = widgetsBinding.platformDispatcher.platformBrightness;
      if (brightness == Brightness.dark) {
        String whatDarkToSync = await Prefs().getDarkThemeToSync();

        switch (whatDarkToSync) {
          case "dark":
            await Prefs().setAppTheme("dark");
            break;
          case "extraDark":
            await Prefs().setAppTheme("extraDark");
            break;
        }
      } else if (brightness == Brightness.light) {
        await Prefs().setAppTheme("light");
      }
    }
  } catch (e) {
    log("Error initializing Prefs for theme sync: $e");
    return;
  }
}

void logToUser(String? message, {int duration = 3, Color? textColor, Color? backgroundcolor, Color? borderColor}) {
  log(message.toString());
  if (message == null) return;
  backgroundcolor ??= Colors.red.shade600;
  borderColor ??= Colors.red.shade800;
  textColor ??= Colors.white;
  if (logAndShowToUser) {
    toastification.showCustom(
      autoCloseDuration: Duration(seconds: duration),
      alignment: Alignment.bottomCenter,
      builder: (BuildContext context, ToastificationItem holder) {
        return Center(
          child: GestureDetector(
            onTap: () => toastification.dismiss(holder),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: backgroundcolor,
                border: Border.all(color: borderColor!, width: 2),
              ),
              padding: const EdgeInsets.all(8),
              margin: const EdgeInsets.all(2),
              child: Column(
                children: [
                  Text(
                    "Debug Message\n",
                    style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
                  ),
                  Text(message.toString(), maxLines: 10, style: TextStyle(color: textColor)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

void logErrorToCrashlytics(String message, dynamic error, StackTrace? stackTrace) {
  if (!Platform.isWindows && _isFirebaseInitialized) {
    try {
      FirebaseCrashlytics.instance.log(message);
      FirebaseCrashlytics.instance.recordError(error, stackTrace);
    } catch (e) {
      log("Failed to log to Crashlytics: $e");
    }
  }
}

class AppBorder extends StatefulWidget {
  const AppBorder({super.key});

  @override
  AppBorderState createState() => AppBorderState();
}

class AppBorderState extends State<AppBorder> {
  @override
  Widget build(BuildContext context) {
    return GetBuilder<ChainStatusController>(
      builder: (chainP) {
        return IgnorePointer(
          child: Column(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(width: chainP.watcherActive ? 3 : 0, color: chainP.borderColor),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
