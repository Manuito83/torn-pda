// Dart imports:

import 'dart:async';
import 'dart:developer';
import 'dart:io';
import 'dart:math' as math;

// Package imports:
import 'package:app_links/app_links.dart';
import 'package:bot_toast/bot_toast.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
// Flutter imports:
import 'package:material_ui/material_ui.dart' hide Intent;
import 'package:flutter/services.dart';
import 'package:app_badge_plus/app_badge_plus.dart';
import 'package:flutter_font_icons/flutter_font_icons.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:provider/provider.dart';
import 'package:quick_actions/quick_actions.dart';
import 'package:receive_intent/receive_intent.dart';
// Project imports:
import 'package:torn_pda/main.dart';
import 'package:torn_pda/models/app_orientations.dart';
import 'package:torn_pda/models/cityshops/city_shop_item_model.dart';
import 'package:torn_pda/models/faction/faction_attacks_model.dart';
import 'package:torn_pda/models/feedback/feedback_input.dart';
import 'package:torn_pda/models/profile/own_profile_basic.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart';
import 'package:torn_pda/models/profile/own_stats_model.dart';
import 'package:torn_pda/models/drawer_section.dart';
import 'package:torn_pda/models/territory_map/alert_subscriptions.dart';
import 'package:torn_pda/models/territory_map/map_share.dart';
import 'package:torn_pda/models/userscript_model.dart';
import 'package:torn_pda/models/remote_announcement.dart';
import 'package:torn_pda/pages/about.dart';
import 'package:torn_pda/pages/alerts.dart';
import 'package:torn_pda/pages/alerts/stockmarket_alerts_page.dart';
import 'package:torn_pda/pages/alerts_windows.dart';
import 'package:torn_pda/pages/awards_page.dart';
import 'package:torn_pda/torn-pda-native/auth/native_user_provider.dart';
import 'package:torn_pda/pages/chaining/ranked_wars_page.dart';
import 'package:torn_pda/pages/territory_map/territory_map_page.dart';
import 'package:torn_pda/pages/chaining_page.dart';
import 'package:torn_pda/pages/feedback/feedback_page.dart';
import 'package:torn_pda/pages/friends_page.dart';
import 'package:torn_pda/pages/items_page.dart';
import 'package:torn_pda/pages/loot.dart';
import 'package:torn_pda/pages/profile/shortcuts_page.dart';
import 'package:torn_pda/pages/profile_page.dart';
import 'package:torn_pda/utils/app_icon_menu.dart';
import 'package:torn_pda/pages/settings/settings_browser.dart';
import 'package:torn_pda/pages/settings/userscripts_page.dart';
import 'package:torn_pda/pages/settings_page.dart';
import 'package:torn_pda/pages/stakeouts_page.dart';
import 'package:torn_pda/pages/tips_page.dart';
import 'package:torn_pda/pages/travel/foreign_stock_page.dart';
import 'package:torn_pda/pages/travel_page.dart';
import 'package:torn_pda/providers/api/api_caller.dart';
import 'package:torn_pda/providers/api/api_v1_calls.dart';
import 'package:torn_pda/providers/api/api_v2_calls.dart';
import 'package:torn_pda/providers/chain_status_controller.dart';
import 'package:torn_pda/providers/feedback_controller.dart';
import 'package:torn_pda/providers/ffscouter_cache_controller.dart';
import 'package:torn_pda/providers/ffscouter_hit_calling_controller.dart';
import 'package:torn_pda/providers/ffscouter_notes_controller.dart';
import 'package:torn_pda/providers/periodic_execution_controller.dart';
import 'package:torn_pda/providers/player_notes_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/stakeouts_controller.dart';
import 'package:torn_pda/providers/territory_alerts_controller.dart';
import 'package:torn_pda/providers/flights_sharing.dart';
import 'package:torn_pda/providers/territory_map_usage.dart';
import 'package:torn_pda/providers/territory_share_controller.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/user_controller.dart';
import 'package:torn_pda/providers/userscripts_provider.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/utils/alarm_kit_service_ios.dart';
import 'package:torn_pda/torn-pda-native/chat/chat_push.dart';
import 'package:torn_pda/torn-pda-native/stats/stats_controller.dart';
import 'package:torn_pda/utils/appwidget/appwidget_explanation.dart';
import 'package:torn_pda/utils/appwidget/installed_widgets_info.dart';
import 'package:torn_pda/utils/appwidget/pda_widget.dart';
import 'package:torn_pda/utils/changelog.dart';
import 'package:torn_pda/utils/connectivity/connectivity_handler.dart';
import 'package:torn_pda/utils/firebase_auth.dart';
import 'package:torn_pda/utils/firebase_firestore.dart';
import 'package:torn_pda/utils/http_overrides.dart';
import 'package:torn_pda/utils/live_activities/live_activity_bridge.dart';
import 'package:torn_pda/utils/live_activities/live_activity_racing_controller.dart';
import 'package:torn_pda/utils/live_activities/live_activity_travel_controller.dart';
import 'package:torn_pda/utils/js_snippets/remote_snippets.dart';
import 'package:torn_pda/utils/chat_notifications.dart';
import 'package:torn_pda/utils/notification.dart';
import 'package:torn_pda/widgets/chat/chat_logo_bubble.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';
import 'package:torn_pda/widgets/settings/backup_local/prefs_backup_after_import_dialog.dart';
import 'package:torn_pda/widgets/settings/backup_local/prefs_backup_from_file_dialog.dart';
import 'package:torn_pda/widgets/settings/backup_local/backup_reminder_dialog.dart';
import 'package:torn_pda/widgets/drawer/connectivity_ui.dart';
import 'package:torn_pda/widgets/auth/auth_recovery_widget.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/user_helper.dart';
import 'utils/dialog_queue.dart';
import 'package:torn_pda/widgets/drawer/bugs_announcement_dialog.dart';
import 'package:torn_pda/widgets/drawer/memory_widget_drawer.dart';
import 'package:torn_pda/widgets/drawer/stats_announcement_dialog.dart';
import 'package:torn_pda/widgets/drawer/pda_update_dialog.dart';
import 'package:torn_pda/widgets/drawer/remote_announcement_dialog.dart';
import 'package:torn_pda/widgets/drawer/wiki_menu.dart';
import 'package:torn_pda/widgets/segmented_toggle.dart';
import 'package:torn_pda/widgets/tct_clock.dart';
import 'package:torn_pda/widgets/chaining/chain_attack.dart';
import 'package:torn_pda/widgets/webviews/webview_stackview.dart';
import 'package:url_launcher/url_launcher.dart';

bool routeWithDrawer = true;
String routeName = "drawer";

class DrawerPage extends StatefulWidget {
  @override
  DrawerPageState createState() => DrawerPageState();
}

class DrawerPageState extends State<DrawerPage> with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  var _allowSectionsWithoutKey = <DrawerSection>[];

  final StatsController _statsController = Get.find<StatsController>();

  ThemeProvider? _themeProvider;

  late SettingsProvider _settingsProvider;
  late UserScriptsProvider _userScriptsProvider;
  late WebViewProvider _webViewProvider;
  final StakeoutsController _s = Get.find<StakeoutsController>();
  final ApiCallerController _apiController = Get.find<ApiCallerController>();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  DateTime? _deepLinkSubTriggeredTime;
  bool _deepLinkInitOnce = false;
  bool _openingForeignStocksExternally = false;

  // Used to avoid racing condition with browser launch from notifications (not included in the FutureBuilder), as
  // preferences take time to load
  final Completer _preferencesCompleter = Completer();
  // Fires as soon as local preferences are read, before the connectivity check and the
  // profile API refresh. AuthRecoveryWidget waits on this one so it doesn't time out
  final Completer _localPreferencesCompleter = Completer();
  // Used for the main UI loading (FutureBuilder)
  Future? _finishedWithPreferencesAndDialogs;

  DrawerSection _activeDrawerIndex = DrawerSection.profile;
  DrawerSection _selected = DrawerSection.profile;

  bool _forceFireUserReload = false;

  bool _retalsRedirection = false;

  // Rebuilds Chaining on the saved tab
  int _chainingOpens = 0;

  // Tracks the enqueued PDA update version to avoid duplicate dialogs in a session
  int? _pdaUpdateDialogEnqueuedVersion;

  String? _announcementEnqueuedId;

  bool _drawerUserChecked = false;
  bool _authRecoveryEnabledRC = true;

  // Completer to gate DialogQueue until auth recovery completes
  final Completer<void> _authGateCompleter = Completer<void>();

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // Allows to space alerts when app is on the foreground
  late DateTime _lastMessageReceived;
  String? _lastBody;
  int concurrent = 0;
  // Assigns different ids to alerts when the app is on the foreground
  int notId = 900;

  // Platform channel with MainActivity.java
  MethodChannel? platformAndroid = Platform.isAndroid ? const MethodChannel('tornpda.channel') : null;

  // Intent receiver subscription
  StreamSubscription? _intentListenerSub;

  // Deep links
  late AppLinks _appLinks;
  StreamSubscription<Uri>? _deepLinkSubscription;
  late Stream _willPopShouldOpenDrawer;
  StreamSubscription? _willPopSubscription;

  // Connectivity delay tracking
  bool _hasWaitedInitialDelay = false;

  // Script updates check rate limiting (1 hour between checks)
  DateTime _lastScriptUpdateCheck = DateTime.now().subtract(const Duration(hours: 2));
  DateTime _lastPushTokenRegister = DateTime.now();

  // DEBUG ## DEBUG
  // Force all dialogs to show during development
  static const bool _debugShowAllDialogs = kDebugMode && false;
  // Force PDA update dialog for testing
  static const bool _debugForcePdaUpdateDialog = kDebugMode && false;
  // Force Firebase auth restoration to fail for testing
  static const bool _debugForceFirebaseAuthMissing = kDebugMode && false;
  // DEBUG ## DEBUG

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _settingsProvider = Provider.of<SettingsProvider>(context, listen: false);
    _userScriptsProvider = Provider.of<UserScriptsProvider>(context, listen: false);
    _webViewProvider = Provider.of<WebViewProvider>(context, listen: false);

    _initializeStats();
    _initializeQuickActions();
    _initializePlayerNotesMigration();
    _initializeConfig();
    _initializeLiveActivities();
    _initializeDeepLinks();
    _initializeNotifications();
    _initializeFirebaseMessaging();
    _initializeBackgroundNotifications();
    _initializeIntentListeners();
    _initializeRemoteConfigInit();
    _initializeChainStatus();
    _initializeBrowserPreferences();
    _initializeConnectivity();
  }

  void _initializeStats() {
    try {
      _statsController.logCheckIn();
    } catch (e, stackTrace) {
      log("Error initializing stats: $e");
      logErrorToCrashlytics("Error initializing stats", e, stackTrace);
    }
  }

  void _initializeQuickActions() {
    try {
      const QuickActions quickActions = QuickActions();

      quickActions.initialize((String shortcutType) async {
        if (shortcutType == 'open_torn') {
          await _preferencesCompleter.future;
          context.read<WebViewProvider>().openBrowserPreference(
            context: context,
            url: "https://www.torn.com",
            browserTapType: BrowserTapType.quickItem,
          );
        } else if (shortcutType == 'open_gym') {
          await _preferencesCompleter.future;
          context.read<WebViewProvider>().openBrowserPreference(
            context: context,
            url: "https://www.torn.com/gym.php",
            browserTapType: BrowserTapType.quickItem,
          );
        } else if (shortcutType == 'open_crimes') {
          await _preferencesCompleter.future;
          context.read<WebViewProvider>().openBrowserPreference(
            context: context,
            url: "https://www.torn.com/crimes.php",
            browserTapType: BrowserTapType.quickItem,
          );
        } else if (shortcutType == 'open_travel') {
          await _preferencesCompleter.future;
          context.read<WebViewProvider>().openBrowserPreference(
            context: context,
            url: "https://www.torn.com/travelagency.php",
            browserTapType: BrowserTapType.quickItem,
          );
        } else if (shortcutType.startsWith(NativeChat.shortcutPrefix)) {
          await _preferencesCompleter.future;
          selectNotificationStream.add(NativeChat.tapPayload(shortcutType.substring(NativeChat.shortcutPrefix.length)));
        }
      });

      // The chat start publishes the menu
      if (!NativeChat.compiled) Get.find<AppIconMenuController>().publish();
    } catch (e, stackTrace) {
      log("Error initializing quick actions: $e");
      logErrorToCrashlytics("Error initializing quick actions", e, stackTrace);
    }
  }

  void _initializePlayerNotesMigration() {
    try {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          final playerNotesController = Get.find<PlayerNotesController>();
          playerNotesController.initializeMigration();
        } catch (e) {
          log('Could not initialize player notes migration: $e');
        }
      });
    } catch (e, stackTrace) {
      log("Error initializing player notes migration: $e");
      logErrorToCrashlytics("Error initializing player notes migration", e, stackTrace);
    }
  }

  void _initializeConfig() {
    try {
      _allowSectionsWithoutKey = [DrawerSection.settings, DrawerSection.about];

      _finishedWithPreferencesAndDialogs = _loadPreferencesAndDialogs();
    } catch (e, stackTrace) {
      log("Error initializing config: $e");
      logErrorToCrashlytics("Error initializing config", e, stackTrace);
    }
  }

  void _initializeLiveActivities() {
    try {
      // Live Updates are supported on both platforms; the bridge init already
      // guards by platform + SDK + user toggle, so call it unconditionally.
      _initialiseLiveActivitiesBridgeService();
    } catch (e, stackTrace) {
      log("Error initializing live activities: $e");
      logErrorToCrashlytics("Error initializing live activities", e, stackTrace);
    }
  }

  void _initializeDeepLinks() {
    try {
      _deepLinksInit();
    } catch (e, stackTrace) {
      log("Error initializing deep links: $e");
      logErrorToCrashlytics("Error initializing deep links", e, stackTrace);
    }
  }

  void _initializeNotifications() {
    try {
      _onForegroundNotification();

      if (Platform.isAndroid) {
        configureNotificationChannels();
      }

      if (Platform.isIOS) {
        _messaging.setForegroundNotificationPresentationOptions();

        // AlarmKit button taps back into the app stream on iOS
        AlarmKitServiceIos.isAvailable().then((available) {
          if (available) {
            AlarmKitServiceIos.registerAlarmTapHandler((payload) {
              selectNotificationStream.add(payload);
            });
          }
        });
      }
    } catch (e, stackTrace) {
      log("Error initializing notifications: $e");
      logErrorToCrashlytics("Error initializing notifications", e, stackTrace);
    }
  }

  void _initializeFirebaseMessaging() {
    try {
      _lastMessageReceived = DateTime.now();
      _lastBody = "";

      if (!Platform.isWindows) {
        _messaging.getInitialMessage().then((RemoteMessage? message) {
          if (message != null && message.data.isNotEmpty) {
            _onFirebaseBackgroundNotification(message.data);
          }
        });

        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) async {
          if (message.data.isNotEmpty) {
            _onFirebaseBackgroundNotification(message.data);
          }
        });

        FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
          if (await showTornChatNotification(message.data, foreground: true)) return;

          if (message.data.isEmpty) {
            message.data["title"] = message.notification!.title;
            message.data["body"] = message.notification!.body;
          }

          bool skip = false;
          if (DateTime.now().difference(_lastMessageReceived).inSeconds < 2) {
            if (message.data["body"] == _lastBody) {
              skip = true;
            } else {
              concurrent++;
              await Future.delayed(Duration(seconds: 8 * concurrent));
            }
          } else {
            concurrent = 0;
          }

          if (!skip) {
            _lastMessageReceived = DateTime.now();
            _lastBody = message.data["body"] as String?;
            notId++;
            if (notId > 990) notId = 900;
            showNotification(message.data, notId);
          } else {
            return;
          }
        });

        // Heal tokens that rotated before we listened
        FirestoreHelper().reconcileMessagingToken();
        final territoryAlerts = context.read<TerritoryAlertsController>();
        _preferencesCompleter.future.then((_) => territoryAlerts.resubscribe());
        _messaging.onTokenRefresh.listen((newToken) {
          FirestoreHelper().onMessagingTokenRefreshed(newToken);
          territoryAlerts.resubscribe();
        });
      }
    } catch (e, stackTrace) {
      log("Error initializing Firebase messaging: $e");
      logErrorToCrashlytics("Error initializing Firebase messaging", e, stackTrace);
    }
  }

  void _initializeBackgroundNotifications() {
    try {
      _getBackgroundNotificationSavedData();
      _removeExistingNotifications();
    } catch (e, stackTrace) {
      log("Error initializing background notifications: $e");
      logErrorToCrashlytics("Error initializing background notifications", e, stackTrace);
    }
  }

  void _initializeIntentListeners() {
    try {
      if (Platform.isAndroid) {
        _initIntentListenerSubscription();
        _initIntentReceiverOnLaunch();
      }
    } catch (e, stackTrace) {
      log("Error initializing intent listeners: $e");
      logErrorToCrashlytics("Error initializing intent listeners", e, stackTrace);
    }
  }

  void _initializeRemoteConfigInit() {
    try {
      if (!Platform.isWindows) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _initializeRemoteConfig();
        });
      }
    } catch (e, stackTrace) {
      log("Error initializing remote config: $e");
      logErrorToCrashlytics("Error initializing remote config", e, stackTrace);
    }
  }

  void _initializeChainStatus() {
    try {
      Get.find<ChainStatusController>().initialiseProvider();
    } catch (e, stackTrace) {
      log("Error initializing chain status: $e");
      logErrorToCrashlytics("Error initializing chain status", e, stackTrace);
    }
  }

  void _initializeBrowserPreferences() {
    try {
      _preferencesCompleter.future.whenComplete(() async {
        final fwd = await Prefs().getBringBrowserForwardOnStart();
        if (fwd) {
          _webViewProvider.browserShowInForeground = true;
          Prefs().setBringBrowserForwardOnStart(false);
        }
      });
    } catch (e, stackTrace) {
      log("Error initializing browser preferences: $e");
      logErrorToCrashlytics("Error initializing browser preferences", e, stackTrace);
    }
  }

  void _initializeConnectivity() {
    try {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        ConnectivityHandler.instance.hasConnection.addListener(() {
          if (mounted) {
            setState(() {});
          }
        });

        Future.delayed(const Duration(seconds: 1), () {
          if (mounted) {
            setState(() {
              _hasWaitedInitialDelay = true;
            });
          }
        });
      });
    } catch (e, stackTrace) {
      log("Error initializing connectivity: $e");
      logErrorToCrashlytics("Error initializing connectivity", e, stackTrace);
    }
  }

  Future<void> _loadPreferencesAndDialogs() async {
    // Load auth recovery flag FIRST, before anything else
    // This ensures AuthRecoveryWidget has the correct value before it starts
    _authRecoveryEnabledRC = await Prefs().getAuthRecoveryEnabledRC();

    // Register the gate before anything can complete it: AuthRecoveryWidget may finish
    // in a few hundred ms (e.g. no API key) and its completion must not be missed
    DialogQueue.setAuthGate(_authGateCompleter);

    // Local preferences first
    try {
      await _loadLocalPreferences();
    } finally {
      if (!_localPreferencesCompleter.isCompleted) {
        _localPreferencesCompleter.complete();
      }
    }

    // Wait for initial connectivity check to complete
    if (ConnectivityHandler.instance.connectivityCheckEnabled) {
      await _ensureConnectivity();
    }

    await _loadPreferencesAsync();

    if (mounted) {
      // Start collecting dialogs for 500ms before processing
      // This ensures proper priority ordering during app startup
      DialogQueue.startCollectingDialogs();

      // Set callback to launch WebView when all dialogs are done
      // if the user wants webview to show in foreground
      DialogQueue.setOnQueueEmptyCallback(() async {
        await _checkAndLaunchWebViewIfNeeded();
      });

      await _handleChangelogAndOtherDialogs();
    }
  }

  Future<void> _ensureConnectivity() async {
    await ConnectivityHandler.instance.initializationFuture;
    if (!ConnectivityHandler.instance.hasConnection.value) {
      try {
        await ConnectivityHandler.instance.waitForInternetConnection(timeout: const Duration(seconds: 10));
      } catch (e) {
        log(name: "CONNECTIVITY DRAWER", 'Connectivity time out or errored, continuing...');
      }
    }
  }

  Future<void> _loadPreferencesAsync() async {
    if (appHasBeenUpdated) {
      // Will trigger an extra upload to Firebase when version changes
      _forceFireUserReload = true;
    }

    // Reconfigure notification channels in case new sounds are added (e.g. v2.4.2)
    // Deletes current channels and create new ones
    //
    // NOTE: as this cleans all notifications when the app is launched from a killed state,
    // regardless of the user preference in Settings (in regards to clearing notifications),
    // we only do this when the app has been updated
    if (Platform.isAndroid && appHasBeenUpdated) {
      final vibration = await Prefs().getVibrationPattern();
      await reconfigureNotificationChannels(mod: vibration);
    }

    await _loadStartupNetworkTasks();

    if (!_preferencesCompleter.isCompleted) {
      _preferencesCompleter.complete();
    }

    // Configure high refresh rate based on user preferences
    _preferencesCompleter.future.whenComplete(() async {
      await _configureHighRefreshRate();
    });

    // Force OC2 check when changelog is shown
    // (we also do this once a day with [_updateLastActiveTime])
    // (we shouldn't need to check the completer, as it's checked in initState, but just in case)
    _preferencesCompleter.future.whenComplete(() async {
      _settingsProvider.checkIfUserIsOnOCv2();
    });
  }

  Future<void> _handleChangelogAndOtherDialogs() async {
    try {
      bool hasChangelog = appHasBeenUpdated || appIsFirstRun;

      // Enqueue the changelog first with highest priority
      if (hasChangelog) {
        DialogQueue.enqueue(
          dialogFunction: () async {
            await _showChangeLogDialog(context);
            return true;
          },
          dialogName: "Changelog",
          context: context,
          priority: 100,
        );
      }

      // Enqueue all other dialogs to be shown sequentially
      // NOTE: the update-available-dialog is in remote config with priority 90!

      // 1. Appwidget dialog - Priority 300
      if (Platform.isAndroid || Platform.isIOS) {
        if (_debugShowAllDialogs || !await Prefs().getAppwidgetExplanationShown()) {
          final widgets = await getInstalledWidgetsInfo();
          final bool explain = Platform.isIOS ? widgets.isPdaWidgetInstalled : widgets.anyWidgetInstalled;
          if (explain && mounted) {
            DialogQueue.enqueue(
              dialogFunction: () async {
                await _showAppwidgetExplanationDialog(context);
                if (!_debugShowAllDialogs) {
                  await Prefs().setAppwidgetExplanationShown(true);
                }
                return true;
              },
              dialogName: "Appwidget Explanation",
              context: context,
              priority: 3,
            );
          }
        }
      }

      // 2. Stats Announcement dialog - Priority 200
      if (mounted) {
        DialogQueue.enqueue(
          dialogFunction: () async {
            await _showAppStatsAnnouncementDialog();
            return true;
          },
          dialogName: "Stats Announcement",
          context: context,
          priority: 2,
        );
      }

      // 3. Bugs Announcement dialog - Priority 100
      if (mounted) {
        DialogQueue.enqueue(
          dialogFunction: () async {
            await _showBugsAnnouncementDialog();
            return true;
          },
          dialogName: "Bugs Announcement",
          context: context,
          priority: 1,
        );
      }

      // 4. Backup reminder dialog - Priority 5
      if (mounted) {
        DialogQueue.enqueue(
          dialogFunction: () async {
            await _showBackupReminderIfNeeded();
            return true;
          },
          dialogName: "Backup Reminder",
          context: context,
          priority: 5,
        );
      }

      // 5. Add new dialogs here with appropriate priorities
      // DialogQueue.enqueue(
      //   dialogFunction: () async {
      //     return await _showMyNewDialog();
      //   },
      //   dialogName: "My New Dialog",
      //   context: context,
      //   priority: 50,
      // );
    } catch (e, s) {
      log('Error enqueuing initial dialogs: $e', error: e, stackTrace: s);
    }
  }

  Future<void> _checkAndLaunchWebViewIfNeeded() async {
    if (!UserHelper.isApiKeyValid) return;

    String defaultSection = await Prefs().getDefaultSection();
    if (defaultSection == "browser" || defaultSection == "browser_full") {
      _webViewProvider.browserShowInForeground = true;

      if (defaultSection == "browser_full") {
        _webViewProvider.setCurrentUiMode(UiMode.fullScreen, context);
      }
    }
  }

  Future<void> _initializeRemoteConfig() async {
    try {
      // Remote Config settings
      remoteConfig.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(minutes: 30),
          minimumFetchInterval: const Duration(minutes: kDebugMode ? 0 : 60),
        ),
      );

      // Remote Config defaults
      remoteConfig.setDefaults(const {
        "ffscouter_enabled": true,
        "ffscouter_notes_enabled": true,
        "ffscouter_hitcalling_enabled": true,
        "ffscouter_bounties_enabled": true,
        "yata_stats_enabled": true,
        "yata_upload_enabled": true,
        "prometheus_upload_enabled": true,
        "prefs_backup_enabled": true,
        "tornexchange_enabled": true,
        "quick_items_inventory_check_enabled": true,
        "webview_dialog_recovery_enabled_ios": false,
        "use_browser_cache": "user", // user, on, off
        "dynamic_appIcon_enabled": "false",
        "browser_center_editing_text_field_allowed": true,
        "browser_extend_height_for_keyboard_allowed": true,
        "browser_restore_webview_focus_allowed": true,
        "browser_engine_prewarm_allowed": true,
        "browser_engine_prewarm_unmount_after_load": false,
        "browser_hidden_tab_load_allowed": true,
        "browser_hidden_tab_rebuild_allowed": true,
        "browser_torn_page_refresh_allowed": true,
        "browser_webview_recovery_allowed": true,
        "browser_render_process_gone_allowed": true,
        "browser_recovery_overlay_allowed": true,
        "browser_park_background_tabs_allowed": true,
        "browser_split_browsers_allowed": true,
        "chain_web_live_enabled": true,
        "chain_mini_window_enabled": true,
        // Default for the browser memory settings (can be overriden)
        "browser_park_background_tabs_default": false,
        "browser_webview_hardware_layer_mode": "default_on",
        "browser_torn_chat_cache_limit_mb": 0,
        "browser_localstorage_safety_mb": 3,
        "browser_tab_sleep_minutes_default": 720,
        "browser_max_live_tabs_default": 0,
        "browser_blank_detector_mode": 2,
        "auth_recovery_enabled": true,
        "native_chat_enabled": true,
        "native_chat_reply_enabled": false,
        "native_chat_rooms": "",
        "native_chat_tab_grace_seconds": 30,
        "chat_test_players": "",
        // Revives
        "revive_wolverines": "1 million or 1 Xanax",
        //"revive_hela": "1.8 million or 2 Xanax",
        "revive_midnight": "1.8 million or 2 Xanax",
        "revive_nuke": "1.8 million or 2 Xanax",
        "revive_uhc": "1.8 million or 2 Xanax",
        "revive_wtf": "1.8 million or 2 Xanax",
        "revive_combat_ready": "1.5 million or 2 Xanax",
        "revive_asclepius": "\$1M",
        // Torn API
        "apiV2LegacyRequests": "",
        // PDA Update Details
        "pda_update_details": "",
        "pda_announcement": "",
        // Connectivity check
        "pda_connectivity_check": false,
        "network_strict_mode": true,
        "scripts_early_http_allowed": true,
        "hcpp_enabled": true,
        "hcpp_default_on": true,
      });

      // Wait for preferences to be loaded before fetching Remote Config
      await _preferencesCompleter.future;

      // Last session's values if the fetch fails
      _settingsProvider.setHcppRemoteConfig(
        enabled: remoteConfig.getBool("hcpp_enabled"),
        defaultOn: remoteConfig.getBool("hcpp_default_on"),
      );

      // Initial fetch and activation
      await remoteConfig.fetchAndActivate();
      _updateRemoteConfigValues();

      // Check for PDA updates after initial Remote Config fetch
      _showPdaUpdateDialog();
      _showRemoteAnnouncement();

      // Dynamic App Icon depends on Remote Config
      if (Platform.isIOS) {
        _setDynamicAppIcon();
      }

      // Set up listener for live updates
      remoteConfig.onConfigUpdated.listen((event) async {
        try {
          await remoteConfig.activate();

          // Ensure all updates happen on the main thread
          if (mounted) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _updateRemoteConfigValues();

              // Check for PDA updates after Remote Config is updated
              _showPdaUpdateDialog();
              _showRemoteAnnouncement();
            });
          }
        } catch (e) {
          log('Error processing Remote Config update: $e');
        }
      });
    } catch (e) {
      log('Error initializing Remote Config: $e');
    }
  }

  void _updateRemoteConfigValues() {
    if (!mounted) return;

    try {
      _settingsProvider.ffScouterEnabledStatusRemoteConfig = remoteConfig.getBool("ffscouter_enabled");
      Get.find<FFScouterCacheController>().remoteConfigEnabled = _settingsProvider.ffScouterEnabledStatusRemoteConfig;
      Get.find<FFScouterNotesController>().remoteConfigEnabled = remoteConfig.getBool("ffscouter_notes_enabled");
      Get.find<FFScouterHitCallingController>().remoteConfigEnabled = remoteConfig.getBool(
        "ffscouter_hitcalling_enabled",
      );
      _settingsProvider.ffScouterBountiesEnabledRemoteConfig = remoteConfig.getBool("ffscouter_bounties_enabled");
      _settingsProvider.setHcppRemoteConfig(
        enabled: remoteConfig.getBool("hcpp_enabled"),
        defaultOn: remoteConfig.getBool("hcpp_default_on"),
      );
      _settingsProvider.yataStatsEnabledStatusRemoteConfig = remoteConfig.getBool("yata_stats_enabled");
      _settingsProvider.yataUploadEnabledRemoteConfig = remoteConfig.getBool("yata_upload_enabled");
      _settingsProvider.prometheusUploadEnabledRemoteConfig = remoteConfig.getBool("prometheus_upload_enabled");
      _settingsProvider.backupPrefsEnabledStatusRemoteConfig = remoteConfig.getBool("prefs_backup_enabled");
      _settingsProvider.tornExchangeEnabledStatusRemoteConfig = remoteConfig.getBool("tornexchange_enabled");
      _settingsProvider.quickItemsInventoryCheckEnabled = remoteConfig.getBool("quick_items_inventory_check_enabled");
      _webViewProvider.webviewDialogRecoveryEnabledIOS = remoteConfig.getBool("webview_dialog_recovery_enabled_ios");
      _settingsProvider.webviewCacheEnabledRemoteConfig = remoteConfig.getString("use_browser_cache");
      _settingsProvider.dynamicAppIconEnabledRemoteConfig = remoteConfig.getBool("dynamic_appIcon_enabled");
      _settingsProvider.browserCenterEditingTextFieldRemoteConfigAllowed = remoteConfig.getBool(
        "browser_center_editing_text_field_allowed",
      );
      _settingsProvider.browserExtendHeightForKeyboardRemoteConfigAllowed = remoteConfig.getBool(
        "browser_extend_height_for_keyboard_allowed",
      );
      _settingsProvider.browserRestoreWebViewFocusRemoteConfigAllowed = remoteConfig.getBool(
        "browser_restore_webview_focus_allowed",
      );
      _settingsProvider.browserEnginePrewarmRemoteConfigAllowed = remoteConfig.getBool(
        "browser_engine_prewarm_allowed",
      );
      _settingsProvider.browserEnginePrewarmUnmountAfterLoadRemoteConfigAllowed = remoteConfig.getBool(
        "browser_engine_prewarm_unmount_after_load",
      );
      _settingsProvider.browserWebViewRecoveryRemoteConfigAllowed = remoteConfig.getBool(
        "browser_webview_recovery_allowed",
      );
      _settingsProvider.browserRenderProcessGoneRemoteConfigAllowed = remoteConfig.getBool(
        "browser_render_process_gone_allowed",
      );
      _settingsProvider.browserRecoveryOverlayRemoteConfigAllowed = remoteConfig.getBool(
        "browser_recovery_overlay_allowed",
      );
      _webViewProvider.parkBackgroundTabsRemoteConfigAllowed = remoteConfig.getBool(
        "browser_park_background_tabs_allowed",
      );
      _webViewProvider.splitBrowsersAllowedRC = remoteConfig.getBool("browser_split_browsers_allowed");
      _webViewProvider.hiddenTabLoadAllowedRC = remoteConfig.getBool("browser_hidden_tab_load_allowed");
      _webViewProvider.hiddenTabRebuildAllowedRC = remoteConfig.getBool("browser_hidden_tab_rebuild_allowed");
      _webViewProvider.tornPageRefreshRC = remoteConfig.getBool("browser_torn_page_refresh_allowed");
      final bool chainWebLiveRC = remoteConfig.getBool("chain_web_live_enabled");
      Get.find<ChainStatusController>()
        ..webLiveAllowed = chainWebLiveRC
        ..setMiniRemote(mini: remoteConfig.getBool("chain_mini_window_enabled"), web: chainWebLiveRC);

      // Browser memory defaults (also persisted, so they are known before the fetch on next launch)
      _webViewProvider.parkBackgroundTabsDefaultRC = remoteConfig.getBool("browser_park_background_tabs_default");
      _webViewProvider.webViewHardwareLayerModeRC = remoteConfig.getString("browser_webview_hardware_layer_mode");
      _webViewProvider.tornChatCacheLimitRC = remoteConfig.getInt("browser_torn_chat_cache_limit_mb");
      _webViewProvider.localStorageSafetyMbRC = remoteConfig.getInt("browser_localstorage_safety_mb");
      final int tabSleepMinutesRC = remoteConfig.getInt("browser_tab_sleep_minutes_default");
      if (tabSleepMinutesRC > 0) {
        _webViewProvider.tabSleepMinutesDefaultRC = tabSleepMinutesRC;
      }
      final int maxLiveTabsRC = remoteConfig.getInt("browser_max_live_tabs_default");
      _webViewProvider.maxLiveTabsDefaultRC = maxLiveTabsRC > 0 ? math.max(maxLiveTabsRC, 4) : 0;
      final int blankDetectorModeRC = remoteConfig.getInt("browser_blank_detector_mode");
      _webViewProvider.blankDetectorModeRC =
          blankDetectorModeRC >= 0 && blankDetectorModeRC <= 2 ? blankDetectorModeRC : 2;

      // Chat sessions also need native_jwt_weblogin
      NativeChat.setRemoteEnabled(remoteConfig.getBool("native_chat_enabled"));
      NativeChat.prefs.setRemoteRooms(remoteConfig.getString("native_chat_rooms"));
      NativeChat.setReplyEnabled(remoteConfig.getBool("native_chat_reply_enabled"));
      NativeChat.setTabGrace(remoteConfig.getInt("native_chat_tab_grace_seconds"));
      NativeChat.prefs.setTesters(remoteConfig.getString("chat_test_players"));

      // Auth recovery (also persist to SharedPrefs for next app launch)
      _authRecoveryEnabledRC = remoteConfig.getBool("auth_recovery_enabled");
      Prefs().setAuthRecoveryEnabledRC(_authRecoveryEnabledRC);

      // Revives
      _settingsProvider.reviveWolverinesPrice = remoteConfig.getString("revive_wolverines");
      //_settingsProvider.reviveHelaPrice = remoteConfig.getString("revive_hela");
      _settingsProvider.reviveMidnightPrice = remoteConfig.getString("revive_midnight");
      _settingsProvider.reviveNukePrice = remoteConfig.getString("revive_nuke");
      _settingsProvider.reviveUhcPrice = remoteConfig.getString("revive_uhc");
      _settingsProvider.reviveWtfPrice = remoteConfig.getString("revive_wtf");
      _settingsProvider.reviveCombatReadyPrice = remoteConfig.getString("revive_combat_ready");
      _settingsProvider.reviveAsclepiusPrice = remoteConfig.getString("revive_asclepius");

      // Torn API
      apiV2LegacyRequests = remoteConfig.getString("apiV2LegacyRequests");

      // PDA Update Details
      _settingsProvider.pdaUpdateDetailsRC = remoteConfig.getString("pda_update_details");

      // Connectivity check
      Prefs().setPdaConnectivityCheck(remoteConfig.getBool("pda_connectivity_check"));

      final httpOverrides = HttpOverrides.current;
      if (httpOverrides is MyHttpOverrides) {
        httpOverrides.strictMode = remoteConfig.getBool("network_strict_mode");
      }

      _userScriptsProvider.earlyHttpAllowedRC = remoteConfig.getBool("scripts_early_http_allowed");

      // JS Snippets RC overrides: snippet_<id>_js (raw JS) + snippet_<id>_version
      for (final id in RemoteSnippets.ids) {
        RemoteSnippets.setOverride(
          id,
          remoteConfig.getString('snippet_${id}_version'),
          remoteConfig.getString('snippet_${id}_js'),
        );
      }
    } catch (e) {
      log('Error updating Remote Config values: $e');
    }
  }

  void _setDynamicAppIcon() {
    // Dynamic app icon
    _settingsProvider.appIconChangeBasedOnCondition();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    selectNotificationStream.close();
    _willPopSubscription?.cancel();
    _intentListenerSub?.cancel();
    _deepLinkSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    setState(() {
      // Note: orientation here is taken BEFORE the change
      SystemChrome.setSystemUIOverlayStyle(
        SystemUiOverlayStyle(
          statusBarColor: _themeProvider!.statusBar,
          systemNavigationBarColor: _themeProvider!.statusBar,
          systemNavigationBarIconBrightness: Brightness.light,
          statusBarIconBrightness: Brightness.light,

          // iOS
          statusBarBrightness: _webViewProvider.browserShowInForeground
              ? Brightness.dark
              : MediaQuery.orientationOf(context) == Orientation.landscape
              ? _themeProvider!.currentTheme == AppTheme.light
                    ? Brightness.light
                    : Brightness.dark
              : Brightness.dark,
        ),
      );
    });
  }

  @override
  Future<void> didChangeAppLifecycleState(AppLifecycleState state) async {
    // For Windows, just execute what's needed and return (other tasks are not compatible or make no sense)
    if (Platform.isWindows) {
      if (state == AppLifecycleState.resumed) {
        checkForScriptUpdates();
        _syncThemeWithDeviceSettings();
        Get.find<PeriodicExecutionController>().checkAndExecuteTasks();
      }
      return;
    }

    if (state == AppLifecycleState.paused) {
      // Park background tabs while we are still allowed to run (Android)
      _webViewProvider.onAppBackgrounded();

      // Stop stakeouts
      _s.stopTimer();
      log("Stakeouts stopped");

      // Stop stats counting
      _statsController.logCheckOut();

      // Refresh widget to have up to date info when we exit
      if (Platform.isIOS) refreshIosWidget();
      if ((await getInstalledHomeWidgets()).isNotEmpty) {
        startBackgroundRefresh();
      }
    } else if (state == AppLifecycleState.resumed) {
      // Update Firebase active parameter
      _updateLastActiveTime();
      unawaited(retryStopSharingFlights());
      FirestoreHelper().syncDiscreetScheduleOffset();
      FirestoreHelper().reconcileMessagingToken();

      // Execute periodic tasks
      Get.find<PeriodicExecutionController>().checkAndExecuteTasks();

      // Handle notifications
      _getBackgroundNotificationSavedData();
      _removeExistingNotifications();

      // Resume webviews if the browser is in foreground or split screen is active
      if (_webViewProvider.browserShowInForeground || _webViewProvider.webViewSplitActive) {
        _webViewProvider.resumeAllWebviews();
      }

      // Resume stakeouts
      _s.startTimer();
      log("Stakeouts resumed");

      // Resume stats counting
      _statsController.logCheckIn();

      // App widget - reset background updater
      syncBackgroundRefreshWithWidgetInstallation();

      checkForScriptUpdates();

      final nativeUserProvider = Provider.of<NativeUserProvider>(context, listen: false);
      if (nativeUserProvider.keychainAccessDenied) {
        nativeUserProvider.loadPreferences();
      }
      if (DateTime.now().difference(_lastPushTokenRegister).inMinutes >= 10) {
        _lastPushTokenRegister = DateTime.now();
        nativeUserProvider.registerPushToken();
      }

      _syncThemeWithDeviceSettings();
    }
  }

  // ## Intent Listener (for appWidget)
  Future<void> _initIntentReceiverOnLaunch() async {
    final intent = await ReceiveIntent.getInitialIntent();
    if (!mounted || intent!.data == null) return;
    await _assessWidgetLink(intent.data!);
  }

  Future<void> _initIntentListenerSubscription() async {
    _intentListenerSub = ReceiveIntent.receivedIntentStream.listen(
      (Intent? intent) async {
        if (!mounted || intent!.data == null) return;
        await _assessWidgetLink(intent.data!);
      },
      onError: (err) {
        log(err);
      },
    );
  }

  Future<void> _assessWidgetLink(String link) async {
    log("Widget link received: $link");

    bool launchBrowser = false;
    var browserUrl = "https://www.torn.com";
    if (link.contains("pdaWidget://energy:box:clicked")) {
      launchBrowser = true;
      browserUrl = "https://www.torn.com/gym.php";
    } else if (link.contains("pdaWidget://nerve:box:clicked")) {
      launchBrowser = true;
      browserUrl = "https://www.torn.com/crimes.php";
    } else if (link.contains("pdaWidget://happy:box:clicked")) {
      launchBrowser = true;
      browserUrl = "https://www.torn.com/item.php#candy-items";
    } else if (link.contains("pdaWidget://life:box:clicked")) {
      launchBrowser = true;
      browserUrl = "https://www.torn.com/item.php#medical-items";
    } else if (link.contains("pdaWidget://blue:status:clicked") ||
        link.contains("pdaWidget://blue:status:icon:clicked")) {
      launchBrowser = true;
      browserUrl = "https://www.torn.com";
    } else if (link.contains("pdaWidget://hospital:status:icon:clicked")) {
      launchBrowser = true;
      browserUrl = "https://www.torn.com/hospitalview.php";
    } else if (link.contains("pdaWidget://jail:status:icon:clicked")) {
      launchBrowser = true;
      browserUrl = "https://www.torn.com/jailview.php";
    } else if (link.contains("pdaWidget://messages:clicked")) {
      launchBrowser = true;
      browserUrl = "https://www.torn.com/messages.php";
    } else if (link.contains("pdaWidget://events:clicked")) {
      launchBrowser = true;
      browserUrl = "https://www.torn.com/events.php";
    } else if (link.contains("pdaWidget://shortcut:")) {
      final String shortcutUrl = link.split("pdaWidget://shortcut:")[1];
      launchBrowser = true;
      browserUrl = shortcutUrl;
    } else if (link.contains("pdaWidget://drug:clicked")) {
      launchBrowser = true;
      browserUrl = "https://www.torn.com/item.php#drugs-items";
      if (_settingsProvider.appwidgetCooldownTapOpenBrowserDestination == "faction") {
        browserUrl = "https://www.torn.com/factions.php?step=your&type=1#/tab=armoury&start=0&sub=drugs";
      }
    } else if (link.contains("pdaWidget://medical:clicked")) {
      launchBrowser = true;
      browserUrl = "https://www.torn.com/item.php#medical-items";
      if (_settingsProvider.appwidgetCooldownTapOpenBrowserDestination == "faction") {
        browserUrl = "https://www.torn.com/factions.php?step=your&type=1#/tab=armoury&start=0&sub=medical";
      }
    } else if (link.contains("pdaWidget://booster:clicked")) {
      launchBrowser = true;
      browserUrl = "https://www.torn.com/item.php#boosters-items";
      if (_settingsProvider.appwidgetCooldownTapOpenBrowserDestination == "faction") {
        browserUrl = "https://www.torn.com/factions.php?step=your&type=1#/tab=armoury&start=0&sub=boosters";
      }
    } else if (link.contains("pdaWidget://education:clicked")) {
      launchBrowser = true;
      browserUrl = "https://www.torn.com/education.php";
    } else if (link.contains("pdaWidget://bank:clicked")) {
      launchBrowser = true;
      browserUrl = "https://www.torn.com/bank.php";
    } else if (link.contains("pdaWidget://racing:clicked")) {
      launchBrowser = true;
      browserUrl = "https://www.torn.com/page.php?sid=racing";
    } else if (link.contains("pdaWidget://chain:box:clicked")) {
      _callSectionFromOutside(DrawerSection.chaining); // Chaining
      return;
    } else if (link.contains("pdaWidget://empty:shortcuts:clicked")) {
      if (!_webViewProvider.webViewSplitActive) {
        setState(() {
          _webViewProvider.browserShowInForeground = false;
        });
      }
      Navigator.of(context).push(
        MaterialPageRoute(
          settings: const RouteSettings(name: 'shortcuts'),
          builder: (BuildContext context) => ShortcutsPage(),
        ),
      );
      return;
    }

    if (launchBrowser) {
      _preferencesCompleter.future.whenComplete(() async {
        _webViewProvider.openBrowserPreference(
          context: context,
          url: browserUrl,
          browserTapType: BrowserTapType.notification,
        );
      });
    }
  }
  // ## END Intent Listener (for appWidget)

  // ## Deep links
  Future _deepLinksInit() async {
    if (_deepLinkInitOnce) return;
    _appLinks = AppLinks();
    _deepLinkInitOnce = true;

    try {
      // Check initial link if app was in cold state (terminated)
      final appLink = await _appLinks.getInitialLink();
      if (appLink != null) {
        log('getInitialAppLink: $appLink');
        _deepLinkHandle(appLink.toString());
      }

      // Handle link when app is in warm state (front or background)
      _deepLinkSubscription = _appLinks.uriLinkStream.listen((uri) {
        log('onAppLink: $uri');
        _deepLinkHandle(uri.toString());
      });
    } catch (e) {
      _deepLinkHandle(e.toString(), error: true);
    }
  }

  Future<void> _deepLinkHandle(String? link, {bool error = false}) async {
    if (((link ?? "").contains("file://") || (link ?? "").contains("content://"))) {
      try {
        final uri = Uri.parse(link!);
        if (Platform.isIOS) {
          final bytes = await File(uri.toFilePath()).readAsBytes();
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (_) => PreferencesImportDialog(bytes: bytes),
          );
          return;
        } else if (Platform.isAndroid) {
          final bytes = await platformAndroid!.invokeMethod<Uint8List>("readContentUri", {"uri": uri.toString()});

          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (_) => PreferencesImportDialog(bytes: bytes!),
          );
          return;
        }
      } catch (e) {
        log("Error reading file: $e");
      }
    }

    if (link != null && link.toLowerCase().startsWith("pdawidget://widget")) {
      if (_deepLinkSubTriggeredTime != null && DateTime.now().difference(_deepLinkSubTriggeredTime!).inSeconds < 3) {
        return;
      }
      _deepLinkSubTriggeredTime = DateTime.now();
      final action = Uri.parse(link).queryParameters["action"];
      if (action != null) await _assessWidgetLink(action);
      return;
    }

    if (link != null && link.startsWith("tornpda://travel/")) {
      if (_deepLinkSubTriggeredTime != null && DateTime.now().difference(_deepLinkSubTriggeredTime!).inSeconds < 3) {
        return;
      }
      _deepLinkSubTriggeredTime = DateTime.now();

      try {
        final uri = Uri.parse(link);
        final entryPoint = uri.pathSegments.isEmpty ? "" : uri.pathSegments.first;
        if (uri.host == "travel" && (entryPoint == "live" || entryPoint == "notification")) {
          final action = entryPoint == "live"
              ? _settingsProvider.travelLiveActivityTapAction
              : _settingsProvider.travelNotificationTapAction;

          if (await _handleTravelEntryAction(action: action)) {
            return;
          }

          _preferencesCompleter.future.whenComplete(() async {
            _webViewProvider.openBrowserPreference(
              context: context,
              url: "https://www.torn.com",
              browserTapType: BrowserTapType.deeplink,
            );
          });
          return;
        }
      } catch (e) {
        log("Error handling travel deep link: $e");
      }
    }

    final feedbackLinkId = link == null ? null : feedbackIdFromLink(link);
    if (feedbackLinkId != null) {
      if (_deepLinkSubTriggeredTime != null && DateTime.now().difference(_deepLinkSubTriggeredTime!).inSeconds < 3) {
        return;
      }
      _deepLinkSubTriggeredTime = DateTime.now();
      _openFeedbackFromOutside(feedbackLinkId);
      return;
    }

    // Territory map view shared by another player
    if (link != null && (link.startsWith("tornpda://map/") || link.startsWith("tornpda://map?"))) {
      if (_deepLinkSubTriggeredTime != null && DateTime.now().difference(_deepLinkSubTriggeredTime!).inSeconds < 3) {
        return;
      }
      _deepLinkSubTriggeredTime = DateTime.now();

      final view = readMapLink(link);
      if (view == null) {
        BotToast.showText(text: "Incorrect map link!", contentColor: Colors.orange[700]!);
        return;
      }
      _preferencesCompleter.future.whenComplete(() {
        if (_settingsProvider.disableTerritoryMap) {
          BotToast.showText(text: "The Territory Map is disabled in Settings", contentColor: Colors.orange[700]!);
          return;
        }
        context.read<TerritoryShareController>().receive(view);
        _callSectionFromOutside(DrawerSection.territoryMap);
      });
      return;
    }

    // Handle in-app settings deep links (e.g. tornpda://settings/browser?highlight=clear-cache)
    if (link != null && link.startsWith("tornpda://settings/")) {
      // Prevents double activation (same guard as browser deep links)
      if (_deepLinkSubTriggeredTime != null && DateTime.now().difference(_deepLinkSubTriggeredTime!).inSeconds < 3) {
        return;
      }
      _deepLinkSubTriggeredTime = DateTime.now();

      try {
        final uri = Uri.parse(link);
        final pathSegments = uri.pathSegments; // e.g. ["browser"]
        final highlight = uri.queryParameters['highlight'];

        _preferencesCompleter.future.whenComplete(() {
          _webViewProvider.closeSplitDevTools();
          // Close browser if it's in foreground
          if (!_webViewProvider.webViewSplitActive) {
            _webViewProvider.browserShowInForeground = false;
          }

          // Switch drawer to Settings
          _callSectionFromOutside(DrawerSection.settings);

          if (pathSegments.isNotEmpty && pathSegments[0] == "browser") {
            // Push Advanced Browser Settings with highlight
            WidgetsBinding.instance.addPostFrameCallback((_) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  settings: const RouteSettings(name: 'settings_browser'),
                  builder: (BuildContext context) => SettingsBrowserPage(highlightItem: highlight),
                ),
              );
            });
          }
        });
      } catch (e) {
        log("Error handling settings deep link: $e");
      }
      return;
    }

    try {
      bool showError = false;
      String? url = link;
      if (error) {
        showError = true;
      } else {
        url = url!.replaceAll("http://", "https://");
        // Double tornpda comes from href in website
        // <a href="intent://tornpda://www.cnn.com#Intent;package=com.manuito.tornpda;scheme=tornpda;end">test</a>
        url = url.replaceAll("tornpda://tornpda://", "https://");
        url = url.replaceAll("tornpda://", "https://");
        if (!url.contains("https://")) {
          showError = true;
        }
      }

      if (showError) {
        BotToast.showText(
          text: "Incorrect deep link!\n\n$url",
          textStyle: const TextStyle(fontSize: 14, color: Colors.white),
          contentColor: Colors.orange[700]!,
          duration: const Duration(seconds: 4),
          contentPadding: const EdgeInsets.all(10),
        );
        return;
      } else {
        // Prevents double activation
        if (_deepLinkSubTriggeredTime != null && DateTime.now().difference(_deepLinkSubTriggeredTime!).inSeconds < 3) {
          logToUser(
            "Deep link triggered return\n\n "
            "${DateTime.now().difference(_deepLinkSubTriggeredTime!).inSeconds} seconds",
            duration: 3,
          );
          return;
        }
        _deepLinkSubTriggeredTime = DateTime.now();
        _preferencesCompleter.future.whenComplete(() async {
          logToUser(
            "Deep link browser opens\n\n$url",
            duration: 3,
            backgroundcolor: Colors.blue.shade600,
            borderColor: Colors.blue.shade800,
          );

          _webViewProvider.openBrowserPreference(context: context, url: url, browserTapType: BrowserTapType.deeplink);
        });
      }
    } catch (e) {
      logToUser("Deep link catch\n\n$e", duration: 4);
    }
  }
  // ## END Deep links

  Future<void> _removeExistingNotifications() async {
    _preferencesCompleter.future.whenComplete(() async {
      // Get rid of iOS badge (notifications will be removed by the system)
      if (Platform.isIOS) {
        _clearBadge();
      }
      // Get rid of notifications in Android
      try {
        if (Platform.isAndroid && _settingsProvider.removeNotificationsOnLaunch) {
          // Gets the active (already shown) notifications
          final List<ActiveNotification> activeNotifications = (await flutterLocalNotificationsPlugin
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.getActiveNotifications())!;

          for (final not in activeNotifications) {
            if (not.id == null) continue;
            if (not.channelId == 'live_updates_travel' ||
                not.channelId == 'live_updates_racing' ||
                not.channelId == 'live_updates_script') {
              continue;
            }
            // Platform channel to cancel direct Firebase notifications (we can call
            // "cancelAll()" there without affecting scheduled notifications, which is
            // a problem with the local plugin)
            if (not.id == 0) {
              await platformAndroid!.invokeMethod('cancelNotifications');
            }
            // This cancels the Firebase alerts that have been triggered locally
            else {
              flutterLocalNotificationsPlugin.cancel(not.id!);
            }
          }
        }
      } catch (e) {
        // Not supported?
      }
    });
  }

  Future<void> _getBackgroundNotificationSavedData() async {
    // Get the save alerts
    Prefs().getDataStockMarket().then((stocks) {
      if (stocks.isNotEmpty) {
        Prefs().setDataStockMarket("");
        Future.delayed(const Duration(seconds: 1)).then((value) => _openBackgroundStockDialog(stocks));
      }
    });
  }

  Future<void> _onFirebaseBackgroundNotification(Map<String, dynamic> message) async {
    // Important: await preferences in case we need to use settings providers
    await _preferencesCompleter.future;

    final chatDm = ChatPush.fromData(message);
    if (chatDm != null) {
      selectNotificationStream.add(NativeChat.dmTapPayload(chatDm.senderId, chatDm.senderName));
      return;
    }

    if (isTerritoryAlert(message)) {
      _openTerritoryAlert(readAlertTap(message));
      return;
    }

    // Opens new tab in broser
    bool launchBrowserWithUrl = false;
    var browserUrl = "https://www.torn.com";

    // Shows browser but does not change URL
    bool showBrowserForeground = false;

    bool travel = false;
    bool hospital = false;
    bool restocks = false;
    bool cityShops = false;
    bool feedback = false;
    bool abroadStay = false;
    bool racing = false;
    bool messages = false;
    bool events = false;
    bool trades = false;
    bool nerve = false;
    bool life = false;
    bool energy = false;
    bool drugs = false;
    bool medical = false;
    bool booster = false;
    bool refills = false;
    bool stockMarket = false;
    bool assists = false;
    bool loot = false;
    bool retals = false;
    bool tornChat = false;
    bool forums = false;
    bool workStats = false;

    String? channel = '';
    String? messageId = '';
    String? tradeId = '';
    String? assistId = '';
    String? bulkDetails = '';
    String? cityShopId = '';
    String? feedbackId = '';

    if (Platform.isIOS) {
      channel = message["channelId"] as String?;
      messageId = message["tornMessageId"] as String?;
      tradeId = message["tornTradeId"] as String?;
      assistId = message["assistId"] as String?;
      bulkDetails = message["bulkDetails"] as String?;
      cityShopId = message["shopId"] as String?;
      feedbackId = message["feedbackId"] as String?;
    } else if (Platform.isAndroid) {
      channel = message["channelId"] as String?;
      messageId = message["tornMessageId"] as String?;
      tradeId = message["tornTradeId"] as String?;
      assistId = message["assistId"] as String?;
      bulkDetails = message["bulkDetails"] as String?;
      cityShopId = message["shopId"] as String?;
      feedbackId = message["feedbackId"] as String?;
    }

    if (channel!.contains("Alerts travel")) {
      travel = true;
    } else if (channel.contains("Alerts abroad stay")) {
      abroadStay = true;
    } else if (channel.contains("Alerts hospital")) {
      hospital = true;
    } else if (channel.contains("Alerts restocks")) {
      restocks = true;
    } else if (channel.contains("Alerts city shops")) {
      cityShops = true;
    } else if (channel.contains("Alerts feedback")) {
      feedback = true;
    } else if (channel.contains("Alerts racing")) {
      racing = true;
    } else if (channel.contains("Alerts messages")) {
      messages = true;
    } else if (channel.contains("Alerts events")) {
      events = true;
    } else if (channel.contains("Alerts trades")) {
      trades = true;
    } else if (channel.contains("Alerts nerve")) {
      nerve = true;
    } else if (channel.contains("Alerts life")) {
      life = true;
    } else if (channel.contains("Alerts energy")) {
      energy = true;
    } else if (channel.contains("Alerts drugs")) {
      drugs = true;
    } else if (channel.contains("Alerts medical")) {
      medical = true;
    } else if (channel.contains("Alerts booster")) {
      booster = true;
    } else if (channel.contains("Alerts refills")) {
      refills = true;
    } else if (channel.contains("Alerts stocks")) {
      stockMarket = true;
    } else if (channel.contains("Alerts assists")) {
      assists = true;
    } else if (channel.contains("Alerts loot")) {
      loot = true;
    } else if (channel.contains("Alerts retals")) {
      retals = true;
    } else if (channel.contains("Torn chat")) {
      tornChat = true;
    } else if (channel.contains("Alerts forums")) {
      forums = true;
    } else if (channel.contains("Alerts work stats")) {
      workStats = true;
    }

    if (travel) {
      if (await _handleTravelEntryAction(action: _settingsProvider.travelNotificationTapAction)) {
        return;
      }
      launchBrowserWithUrl = true;
      browserUrl = "https://www.torn.com";
    } else if (hospital) {
      launchBrowserWithUrl = true;
      browserUrl = "https://www.torn.com";
    } else if (restocks) {
      launchBrowserWithUrl = true;
      browserUrl = await _restockTapUrl();
    } else if (cityShops) {
      launchBrowserWithUrl = true;
      final firstShopId = int.tryParse((cityShopId ?? "").split(",").first);
      browserUrl = CityShopSlugs.urlForShop(firstShopId);
    } else if (feedback) {
      _openFeedbackFromOutside(feedbackId ?? '');
      return;
    } else if (abroadStay) {
      launchBrowserWithUrl = true;
      browserUrl = "https://www.torn.com";
    } else if (racing) {
      launchBrowserWithUrl = true;
      browserUrl = "https://www.torn.com/page.php?sid=racing";
    } else if (messages) {
      launchBrowserWithUrl = true;
      browserUrl = "https://www.torn.com/messages.php";
      if (messageId != "") {
        browserUrl =
            "https://www.torn.com/messages.php#/p=read&ID="
            "$messageId&suffix=inbox";
      }
    } else if (events) {
      launchBrowserWithUrl = true;
      browserUrl = "https://www.torn.com/events.php#/step=all";
    } else if (trades) {
      launchBrowserWithUrl = true;
      browserUrl = "https://www.torn.com/trade.php";
      if (tradeId != "") {
        browserUrl =
            "https://www.torn.com/trade.php#step=view&ID="
            "$tradeId";
      }
    } else if (nerve) {
      launchBrowserWithUrl = true;
      browserUrl = "https://www.torn.com/crimes.php";
    } else if (life) {
      if (_settingsProvider.lifeNotificationTapAction == "itemsOwn") {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com/item.php#medical-items';
      } else if (_settingsProvider.lifeNotificationTapAction == "itemsFaction") {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com/factions.php?step=your&type=1#/tab=armoury&start=0&sub=medical';
      } else if (_settingsProvider.lifeNotificationTapAction == "factionMain") {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com/factions.php';
      }
    } else if (energy) {
      launchBrowserWithUrl = true;
      browserUrl = "https://www.torn.com/gym.php";
    } else if (drugs) {
      if (_settingsProvider.drugsNotificationTapAction == "itemsOwn") {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com/item.php#drugs-items';
      } else if (_settingsProvider.drugsNotificationTapAction == "itemsFaction") {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com/factions.php?step=your&type=1#/tab=armoury&start=0&sub=drugs';
      }
    } else if (medical) {
      if (_settingsProvider.medicalNotificationTapAction == "itemsOwn") {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com/item.php#medical-items';
      } else if (_settingsProvider.medicalNotificationTapAction == "itemsFaction") {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com/factions.php?step=your&type=1#/tab=armoury&start=0&sub=medical';
      }
    } else if (booster) {
      if (_settingsProvider.boosterNotificationTapAction == "itemsOwn") {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com/item.php#boosters-items';
      } else if (_settingsProvider.boosterNotificationTapAction == "itemsFaction") {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com/factions.php?step=your&type=1#/tab=armoury&start=0&sub=boosters';
      }
    } else if (refills) {
      launchBrowserWithUrl = true;
      browserUrl = "https://www.torn.com/points.php";
    } else if (retals) {
      if (int.parse(bulkDetails!) == -1) {
        // No-host notification
        return;
      }
      // If we have the section manually deactivated
      // Or everything is OK but we elected to open the browser with just 1 target
      // >> Open browser

      if (!_settingsProvider.retaliationSectionEnabled ||
          (int.parse(bulkDetails) == 1 && _settingsProvider.singleRetaliationOpensBrowser)) {
        launchBrowserWithUrl = true;
        browserUrl = "https://www.torn.com/page.php?sid=attack&user2ID=$assistId";
      } else {
        // Even if we meet above requirements, call the API and assess whether the user
        // as API permits (if he does not, open the browser anyway as he can't use the retals section)
        final attacksResult = await ApiCallsV1.getFactionAttacks();
        if (attacksResult is! FactionAttacksModel) {
          launchBrowserWithUrl = true;
          browserUrl = "https://www.torn.com/page.php?sid=attack&user2ID=$assistId";
        } else {
          // If we pass all checks above, redirect to the retals section
          _retalsRedirection = true;
          _callSectionFromOutside(DrawerSection.chaining);
          Future.delayed(const Duration(seconds: 2)).then((_) {
            if (mounted) {
              _retalsRedirection = false;
            }
          });
        }
      }
    } else if (stockMarket) {
      // Not implemented (there is a box showing in _getBackGroundNotifications)
    } else if (assists) {
      launchBrowserWithUrl = true;
      browserUrl = "https://www.torn.com/page.php?sid=attack&user2ID=$assistId";

      Color? totalColor = Colors.grey[700];
      try {
        if (bulkDetails!.isNotEmpty) {
          final bulkList = bulkDetails.split("#");
          int? otherXanax = int.tryParse(bulkList[0].split("xanax:")[1]);
          int? otherRefills = int.tryParse(bulkList[1].split("refills:")[1]);
          int? otherDrinks = int.tryParse(bulkList[2].split("drinks:")[1]);

          final own = await ApiCallsV1.getOwnPersonalStats();
          if (own is OwnPersonalStatsModel) {
            final int xanaxComparison = otherXanax! - own.personalstats!.xantaken!;
            final int refillsComparison = otherRefills! - own.personalstats!.refills!;
            final int drinksComparison = otherDrinks! - own.personalstats!.energydrinkused!;

            final int otherTotals = otherXanax + otherRefills + otherDrinks;
            final int myTotals =
                own.personalstats!.xantaken! + own.personalstats!.refills! + own.personalstats!.energydrinkused!;

            if (otherTotals < myTotals - myTotals * 0.1) {
              totalColor = Colors.green[700];
            } else if (otherTotals >= myTotals - myTotals * 0.1 && otherTotals <= myTotals + myTotals * 0.1) {
              totalColor = Colors.orange[700];
            } else {
              totalColor = Colors.red[700];
            }

            String xanaxString = "";
            if (xanaxComparison < 0) {
              xanaxString = "\n- Xanax: ${xanaxComparison.abs()} LESS than you";
            } else if (xanaxComparison == 0) {
              xanaxString = "\n- Xanax: SAME as you";
            } else {
              xanaxString = "\n- Xanax: ${xanaxComparison.abs()} MORE than you";
            }

            String refillsString = "";
            if (refillsComparison < 0) {
              refillsString = "\n- Refills (E): ${refillsComparison.abs()} LESS than you";
            } else if (refillsComparison == 0) {
              refillsString = "\n- Refills (E): SAME as you";
            } else {
              refillsString = "\n- Refills (E): ${refillsComparison.abs()} MORE than you";
            }

            String drinksString = "";
            if (drinksComparison < 0) {
              drinksString = "\n- Drinks (E): ${drinksComparison.abs()} LESS than you";
            } else if (drinksComparison == 0) {
              drinksString = "\n- Drinks (E): SAME as you";
            } else {
              drinksString = "\n- Drinks (E): ${drinksComparison.abs()} MORE than you";
            }

            if (xanaxString.isNotEmpty && refillsString.isNotEmpty && drinksString.isNotEmpty) {
              message["body"] = message["body"].replaceAll("(tap to get a comparison with you)", "");
              int? begin = message["body"].indexOf("\n- Xanax");
              if (begin != -1) {
                // Preserve any lines after Drinks (e.g. FFS Battle Score, Fair Fight)
                String remaining = "";
                int drinksIdx = message["body"].indexOf("\n- Drinks (E):", begin);
                if (drinksIdx != -1) {
                  int afterDrinks = message["body"].indexOf("\n", drinksIdx + 1);
                  if (afterDrinks != -1) {
                    remaining = message["body"].substring(afterDrinks);
                  }
                }
                message["body"] = message["body"].substring(0, begin);
                message["body"] += xanaxString;
                message["body"] += refillsString;
                message["body"] += drinksString;
                message["body"] += remaining;
              }
            }
          }
        }
      } catch (e) {
        // Leave as it was
        debugPrint('Drawer notification parse error: $e');
      }

      BotToast.showText(
        align: const Alignment(0, 0),
        clickClose: true,
        text: message["body"],
        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
        contentColor: totalColor!,
        duration: const Duration(seconds: 10),
        contentPadding: const EdgeInsets.all(10),
      );
    } else if (loot) {
      final incomingIds = assistId!.split(",");
      if (incomingIds.length == 1 && !incomingIds[0].contains("[")) {
        // This is a standard loot alert for a single NPC
        launchBrowserWithUrl = true;
        browserUrl = "https://www.torn.com/page.php?sid=attack&user2ID=$assistId";
      } else if (incomingIds[0].contains("[")) {
        // This is a Loot Rangers alert for one or more NPCs
        final ids = <String>[];
        final names = <String>[];
        for (var i = 0; i < incomingIds.length; i++) {
          final parts = incomingIds[i].split("[");
          names.add(parts[0]);
          ids.add(parts[1].replaceAll("]", ""));
        }

        // Open chaining browser for Loot Rangers
        attackFromLootRangers(
          context,
          ids,
          names,
          "Attacks due to commence at $bulkDetails TCT!",
          fromNotification: true,
        );
      }
    } else if (tornChat) {
      showBrowserForeground = true;
    } else if (forums) {
      if (bulkDetails != null && bulkDetails.isNotEmpty) {
        launchBrowserWithUrl = true;
        browserUrl = bulkDetails;
      }
    } else if (workStats) {
      launchBrowserWithUrl = true;
      browserUrl = "https://www.torn.com/jobs.php";
    }

    if (launchBrowserWithUrl) {
      _preferencesCompleter.future.whenComplete(() async {
        _webViewProvider.openBrowserPreference(
          context: context,
          url: browserUrl,
          browserTapType: BrowserTapType.notification,
        );
      });
    } else if (showBrowserForeground) {
      _preferencesCompleter.future.whenComplete(() async {
        _webViewProvider.browserShowInForeground = true;
      });
    }
  }

  // Fires if notification from local_notifications package is tapped (i.e.:
  // when the app is open). Also for manual notifications when app is open.
  Future<void> _onForegroundNotification() async {
    selectNotificationStream.stream.listen((String? payload) async {
      if (payload == null) return;
      final tappedRoom = NativeChat.roomFromTap(payload);
      if (tappedRoom != null && !await NativeChat.tapsOpenChat()) payload = NativeChat.webChatPayload(tappedRoom);
      if (payload == NativeChat.settingsPayload) {
        _callSectionFromOutside(DrawerSection.settings);
        return;
      }
      if (payload == NativeChat.alertsPayload) {
        _callSectionFromOutside(DrawerSection.alerts);
        return;
      }
      if (isAlertTapPayload(payload)) {
        _openTerritoryAlert(readAlertTapPayload(payload));
        return;
      }
      final chainingTab = NativeChat.chainingTabOf(payload);
      if (chainingTab != null) {
        await Prefs().setChainingCurrentPage(chainingTab);
        _chainingOpens++;
        _callSectionFromOutside(DrawerSection.chaining);
        return;
      }

      // Opens new tab in broser
      bool launchBrowserWithUrl = false;
      var browserUrl = "https://www.torn.com";

      // Shows browser but does not change URL
      bool showBrowserForeground = false;
      String? webChatPeer;

      // ##-88-## comes in the payload for browser notifications (triggered from user scripts)
      // We put them first to ensure they are not overridden by other conditions
      if (payload.contains("##-88-##")) {
        final parts = payload.split("##-88-##");
        if (parts[1].isNotEmpty) {
          final String urlPart = parts[1];
          final uri = Uri.tryParse(urlPart);
          if (uri == null || !uri.hasScheme || !(uri.scheme == 'http' || uri.scheme == 'https')) {
            launchBrowserWithUrl = false;
          } else {
            final validatedUrl = (uri.scheme == 'http') ? uri.replace(scheme: 'https').toString() : urlPart;
            browserUrl = validatedUrl;
            launchBrowserWithUrl = true;
          }
        }
      } else if (payload == 'travel') {
        if (await _handleTravelEntryAction(action: _settingsProvider.travelNotificationTapAction)) {
          return;
        }
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com';
      } else if (payload == 'restocks') {
        launchBrowserWithUrl = true;
        browserUrl = await _restockTapUrl();
      } else if (payload.startsWith('cityShops:')) {
        launchBrowserWithUrl = true;
        final cityShopId = payload.substring('cityShops:'.length);
        final firstShopId = int.tryParse(cityShopId.split(",").first);
        browserUrl = CityShopSlugs.urlForShop(firstShopId);
      } else if (payload.startsWith('feedbackId:')) {
        _openFeedbackFromOutside(payload.substring('feedbackId:'.length));
        return;
      } else if (payload == 'abroadStay') {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com';
      } else if (payload.contains('energy')) {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com/gym.php';
      } else if (payload.contains('nerve')) {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com/crimes.php';
      } else if (payload.contains('life')) {
        if (_settingsProvider.lifeNotificationTapAction == "itemsOwn") {
          launchBrowserWithUrl = true;
          browserUrl = 'https://www.torn.com/item.php#medical-items';
        } else if (_settingsProvider.lifeNotificationTapAction == "itemsFaction") {
          launchBrowserWithUrl = true;
          browserUrl = 'https://www.torn.com/factions.php?step=your&type=1#/tab=armoury&start=0&sub=medical';
        } else if (_settingsProvider.lifeNotificationTapAction == "factionMain") {
          launchBrowserWithUrl = true;
          browserUrl = 'https://www.torn.com/factions.php';
        }
      } else if (payload.contains('drugs')) {
        if (_settingsProvider.drugsNotificationTapAction == "itemsOwn") {
          launchBrowserWithUrl = true;
          browserUrl = 'https://www.torn.com/item.php#drugs-items';
        } else if (_settingsProvider.drugsNotificationTapAction == "itemsFaction") {
          launchBrowserWithUrl = true;
          browserUrl = 'https://www.torn.com/factions.php?step=your&type=1#/tab=armoury&start=0&sub=drugs';
        }
      } else if (payload.contains('medical')) {
        if (_settingsProvider.medicalNotificationTapAction == "itemsOwn") {
          launchBrowserWithUrl = true;
          browserUrl = 'https://www.torn.com/item.php#medical-items';
        } else if (_settingsProvider.medicalNotificationTapAction == "itemsFaction") {
          launchBrowserWithUrl = true;
          browserUrl = 'https://www.torn.com/factions.php?step=your&type=1#/tab=armoury&start=0&sub=medical';
        }
      } else if (payload.contains('booster')) {
        if (_settingsProvider.boosterNotificationTapAction == "itemsOwn") {
          launchBrowserWithUrl = true;
          browserUrl = 'https://www.torn.com/item.php#boosters-items';
        } else if (_settingsProvider.boosterNotificationTapAction == "itemsFaction") {
          launchBrowserWithUrl = true;
          browserUrl = 'https://www.torn.com/factions.php?step=your&type=1#/tab=armoury&start=0&sub=boosters';
        }
      } else if (payload.contains('hospital')) {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com';
      } else if (payload.contains('racing') || payload.contains('race')) {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com/page.php?sid=racing';
      } else if (payload.contains("scriptupdate")) {
        setState(() {
          _webViewProvider.browserShowInForeground = false;
        });

        if (_userScriptsProvider.isInSafeMode) {
          _userScriptsProvider.showSafeModeWarning();
        } else {
          Navigator.of(context).push(
            MaterialPageRoute(
              settings: const RouteSettings(name: 'userscripts'),
              builder: (BuildContext context) => const UserScriptsPage(),
            ),
          );
        }
      } else if (payload.contains('400-')) {
        launchBrowserWithUrl = true;
        final npcId = payload.split('-')[1];
        browserUrl = 'https://www.torn.com/page.php?sid=attack&user2ID=$npcId';
      } else if (payload.contains('499-')) {
        // Loot Rangers payload is (split by -)
        // [0] 499
        // [1] id list
        // [2] name list
        // [3] timestamp

        final lootRangersNpcsIds = payload.split('-')[1].split(",");
        final lootRangersNpcsNames = payload.split('-')[2].split(",");
        final lootRangersTime = payload.split('-')[3];

        // Open chaining browser for Loot Rangers
        attackFromLootRangers(
          context,
          lootRangersNpcsIds,
          lootRangersNpcsNames,
          "Attacks due to commence at $lootRangersTime!",
          fromNotification: true,
        );

        browserUrl = 'https://www.torn.com/page.php?sid=attack&user2ID=$lootRangersNpcsIds';
      } else if (payload.contains('tornMessageId:')) {
        launchBrowserWithUrl = true;
        final messageId = payload.split(':');
        browserUrl = "https://www.torn.com/messages.php";
        if (messageId[1] != "0") {
          browserUrl =
              "https://www.torn.com/messages.php#/p=read&ID="
              "${messageId[1]}&suffix=inbox";
        }
      } else if (payload.contains('events')) {
        launchBrowserWithUrl = true;
        browserUrl = "https://www.torn.com/events.php#/step=all";
      } else if (payload.contains('tornTradeId:')) {
        launchBrowserWithUrl = true;
        final tradeId = payload.split(':');
        browserUrl = "https://www.torn.com/trade.php";
        if (tradeId[1] != "0") {
          browserUrl = "https://www.torn.com/trade.php#step=view&ID=${tradeId[1]}";
        }
      } else if (payload == '211') {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com/travelagency.php';
      } else if (payload.contains('refills') && (!payload.contains("Xanax"))) {
        launchBrowserWithUrl = true;
        browserUrl = 'https://www.torn.com/points.php';
      } else if (payload.contains('retals')) {
        final assistSplit = payload.split('###');
        final assistId = assistSplit[0].split(':')[1];
        final bulkDetails = assistSplit[1].split(':')[1];

        if (int.parse(bulkDetails) == -1) {
          // No-host notification
          return;
        }

        // If we have the section manually deactivated
        // Or everything is OK but we elected to open the browser with just 1 target
        // >> Open browser
        if (!_settingsProvider.retaliationSectionEnabled ||
            (int.parse(bulkDetails) == 1 && _settingsProvider.singleRetaliationOpensBrowser)) {
          launchBrowserWithUrl = true;
          browserUrl = "https://www.torn.com/page.php?sid=attack&user2ID=$assistId";
        } else {
          // Even if we meet above requirements, call the API and assess whether the user
          // as API permits (if he does not, open the browser anyway as he can't use the retals section)
          final attacksResult = await ApiCallsV1.getFactionAttacks();
          if (attacksResult is! FactionAttacksModel) {
            launchBrowserWithUrl = true;
            browserUrl = "https://www.torn.com/page.php?sid=attack&user2ID=$assistId";
          } else {
            // If we pass all checks above, redirect to the retals section
            _retalsRedirection = true;
            _callSectionFromOutside(DrawerSection.chaining);
            Future.delayed(const Duration(seconds: 2)).then((value) {
              _retalsRedirection = false;
            });
          }
        }
      } else if (payload.contains('stockMarket')) {
        // Not implemented (there is a box showing in _getBackGroundNotifications)
      } else if (payload.contains('assistId:')) {
        launchBrowserWithUrl = true;
        final assistSplit = payload.split('###');
        final assistId = assistSplit[0].split(':');
        final assistBody = assistSplit[1].split('assistDetails:');
        final bulkDetails = assistSplit[2].split('bulkDetails:');
        browserUrl = "https://www.torn.com/page.php?sid=attack&user2ID=${assistId[1]}";

        Color? totalColor = Colors.grey[700];
        try {
          if (bulkDetails[1].isNotEmpty) {
            final bulkList = bulkDetails[1].split("#");
            int? otherXanax = int.tryParse(bulkList[0].split("xanax:")[1]);
            int? otherRefills = int.tryParse(bulkList[1].split("refills:")[1]);
            int? otherDrinks = int.tryParse(bulkList[2].split("drinks:")[1]);

            final own = await ApiCallsV1.getOwnPersonalStats();
            if (own is OwnPersonalStatsModel) {
              final int xanaxComparison = otherXanax! - own.personalstats!.xantaken!;
              final int refillsComparison = otherRefills! - own.personalstats!.refills!;
              final int drinksComparison = otherDrinks! - own.personalstats!.energydrinkused!;

              final int otherTotals = otherXanax + otherRefills + otherDrinks;
              final int myTotals =
                  own.personalstats!.xantaken! + own.personalstats!.refills! + own.personalstats!.energydrinkused!;

              if (otherTotals < myTotals - myTotals * 0.1) {
                totalColor = Colors.green[700];
              } else if (otherTotals >= myTotals - myTotals * 0.1 && otherTotals <= myTotals + myTotals * 0.1) {
                totalColor = Colors.orange[700];
              } else {
                totalColor = Colors.red[700];
              }

              String xanaxString = "";
              if (xanaxComparison < 0) {
                xanaxString = "\n- Xanax: ${xanaxComparison.abs()} LESS than you";
              } else if (xanaxComparison == 0) {
                xanaxString = "\n- Xanax: SAME as you";
              } else {
                xanaxString = "\n- Xanax: ${xanaxComparison.abs()} MORE than you";
              }

              String refillsString = "";
              if (refillsComparison < 0) {
                refillsString = "\n- Refills (E): ${refillsComparison.abs()} LESS than you";
              } else if (refillsComparison == 0) {
                refillsString = "\n- Refills (E): SAME as you";
              } else {
                refillsString = "\n- Refills (E): ${refillsComparison.abs()} MORE than you";
              }

              String drinksString = "";
              if (drinksComparison < 0) {
                drinksString = "\n- Drinks (E): ${drinksComparison.abs()} LESS than you";
              } else if (drinksComparison == 0) {
                drinksString = "\n- Drinks (E): SAME as you";
              } else {
                drinksString = "\n- Drinks (E): ${drinksComparison.abs()} MORE than you";
              }

              if (xanaxString.isNotEmpty && refillsString.isNotEmpty && drinksString.isNotEmpty) {
                assistBody[1] = assistBody[1].replaceAll("(tap to get a comparison with you)", "");
                final int begin = assistBody[1].indexOf("\n- Xanax");
                final int last = assistBody[1].length;
                assistBody[1] = assistBody[1].replaceRange(begin, last, "");
                assistBody[1] += xanaxString;
                assistBody[1] += refillsString;
                assistBody[1] += drinksString;
              }
            }
          }
        } catch (e) {
          // Leave as it was
        }

        BotToast.showText(
          align: const Alignment(0, 0),
          clickClose: true,
          text: assistBody[1],
          textStyle: const TextStyle(fontSize: 14, color: Colors.white),
          contentColor: totalColor!,
          duration: const Duration(seconds: 10),
          contentPadding: const EdgeInsets.all(10),
        );
      } else if (payload.contains('lootId:')) {
        final assistSplit = payload.split('###');
        final assistId = assistSplit[0].split(':');
        final bulkDetails = assistSplit[1].split('bulkDetails:');
        final incomingIds = assistId[1].split(",");
        if (incomingIds.length == 1 && !incomingIds[0].contains("[")) {
          // This is a standard loot alert for a single NPC
          launchBrowserWithUrl = true;
          browserUrl = "https://www.torn.com/page.php?sid=attack&user2ID=$assistId";
        } else if (incomingIds[0].contains("[")) {
          // This is a Loot Rangers alert for one or more NPCs
          final ids = <String>[];
          final names = <String>[];
          for (var i = 0; i < incomingIds.length; i++) {
            final parts = incomingIds[i].split("[");
            names.add(parts[0]);
            ids.add(parts[1].replaceAll("]", ""));
          }

          // Open chaining browser for Loot Rangers
          attackFromLootRangers(
            context,
            ids,
            names,
            "Attacks due to commence at ${bulkDetails[1]} TCT!",
            fromNotification: true,
          );
        }
      } else if (payload.contains('tornChat')) {
        showBrowserForeground = true;
        webChatPeer = NativeChat.webChatPeer(payload);
      } else if (payload == 'forums###') {
        launchBrowserWithUrl = true;
        browserUrl = payload.split('###')[1];
      }

      if (launchBrowserWithUrl) {
        _preferencesCompleter.future.whenComplete(() async {
          _webViewProvider.openBrowserPreference(
            context: context,
            url: browserUrl,
            browserTapType: BrowserTapType.notification,
          );
        });
      } else if (showBrowserForeground) {
        final peer = webChatPeer;
        _preferencesCompleter.future.whenComplete(() async {
          _webViewProvider.browserShowInForeground = true;
          if (peer != null) _webViewProvider.openTornChatDm(peer);
        });
      }
    });
  }

  Future<void> _openBrowserFromToast(String url) async {
    final browserType = _settingsProvider.currentBrowser;
    switch (browserType) {
      case BrowserSetting.app:
        await _webViewProvider.openBrowserPreference(
          context: context,
          browserTapType: BrowserTapType.chainShort,
          url: url,
        );
      case BrowserSetting.external:
        if (await canLaunchUrl(Uri.parse(url))) {
          await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
        }
    }
  }

  bool changelog = false;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    _themeProvider = Provider.of<ThemeProvider>(context);
    // Listen actively to [_webViewProvider] even if was already assigned in [_loadInitPreferences]
    // so that the drawer is properly configured based on split/rotation preferences
    _webViewProvider = Provider.of<WebViewProvider>(context);

    _s.callbackBrowser = _openBrowserFromToast;
    return AuthRecoveryWidget(
      preferencesCompleter: _localPreferencesCompleter,
      appHasBeenUpdated: appHasBeenUpdated,
      enabled: _authRecoveryEnabledRC,
      onAuthCompleted: () => DialogQueue.completeAuthGate(),
      child: FutureBuilder(
        future: _finishedWithPreferencesAndDialogs,
        builder: (BuildContext context, AsyncSnapshot<dynamic> snapshot) {
          // While the Future is running (loading preferences AND waiting for connectivity)
          if (snapshot.connectionState != ConnectionState.done) {
            // Always show default loading first, then check connectivity with delay
            return Container(
              color: _themeProvider!.currentTheme == AppTheme.light
                  ? MediaQuery.orientationOf(context) == Orientation.portrait
                        ? Colors.blueGrey
                        : isStatusBarShown
                        ? _themeProvider!.statusBar
                        : _themeProvider!.canvas
                  : _themeProvider!.canvas,
              child: SafeArea(
                child: Scaffold(
                  body: Container(
                    color: _themeProvider!.canvas,
                    child: Center(
                      child: ConnectivityUI(
                        themeProvider: _themeProvider!,
                        hasWaitedInitialDelay: _hasWaitedInitialDelay,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          // Future completed - show main app
          // This container is needed in all pages for certain devices with appbar at the bottom, otherwise the
          // safe area will be black
          return Container(
            color: _themeProvider!.currentTheme == AppTheme.light
                ? MediaQuery.orientationOf(context) == Orientation.portrait
                      ? Colors.blueGrey
                      : isStatusBarShown
                      ? _themeProvider!.statusBar
                      : _themeProvider!.canvas
                : _themeProvider!.statusBar,
            child: SafeArea(
              right: _webViewProvider.splitAppSide == SplitSide.right,
              left: _webViewProvider.splitAppSide == SplitSide.left,
              child: Scaffold(
                key: _scaffoldKey,
                body: _getPages(),
                onDrawerChanged: (open) => NativeChat.drawerOpen.value = open,
                onEndDrawerChanged: (open) => NativeChat.drawerOpen.value = open,
                endDrawer: _webViewProvider.splitAppSide == SplitSide.right
                    ? Drawer(
                        backgroundColor: _themeProvider!.canvas,
                        surfaceTintColor: _themeProvider!.currentTheme == AppTheme.extraDark ? Colors.black : null,
                        elevation: 2, // This avoids shadow over SafeArea
                        child: ListView(
                          padding: EdgeInsets.zero,
                          children: <Widget>[
                            _getDrawerHeader(),
                            Consumer<SettingsProvider>(
                              builder: (context, settingsProvider, child) {
                                return _getDrawerItems(settingsProvider);
                              },
                            ),
                          ],
                        ),
                      )
                    : null,
                drawer: _webViewProvider.splitAppSide == SplitSide.right
                    ? null
                    : Drawer(
                        backgroundColor: _themeProvider!.canvas,
                        surfaceTintColor: _themeProvider!.currentTheme == AppTheme.extraDark ? Colors.black : null,
                        elevation: 2, // This avoids shadow over SafeArea
                        child: ListView(
                          padding: EdgeInsets.zero,
                          children: <Widget>[
                            _getDrawerHeader(),
                            Consumer<SettingsProvider>(
                              builder: (context, settingsProvider, child) {
                                return _getDrawerItems(settingsProvider);
                              },
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _getDrawerHeader() {
    final showMemory = context.watch<SettingsProvider>().showMemoryInDrawer;
    final isPortrait = MediaQuery.of(context).orientation == Orientation.portrait;
    final baseHeight = isPortrait ? 280.0 : 250.0;
    return SizedBox(
      height: baseHeight + (showMemory ? 80.0 : 0.0),
      child: DrawerHeader(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: <Widget>[
            Obx(() {
              if (_apiController.showApiRateInDrawer.isTrue) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StreamBuilder<int>(
                        stream: _apiController.callCountStream,
                        initialData: 0,
                        builder: (BuildContext context, AsyncSnapshot<int> snapshot) {
                          final int callCount = snapshot.data ?? 0;
                          final double progress = math.min(callCount / 100, 1.0);
                          return LinearPercentIndicator(
                            padding: const EdgeInsets.all(0),
                            barRadius: const Radius.circular(10),
                            center: Text("$callCount", style: const TextStyle(fontSize: 12)),
                            lineHeight: 14.0,
                            percent: progress,
                            backgroundColor: _themeProvider!.currentTheme == AppTheme.light
                                ? Colors.grey[400]
                                : Colors.grey[800],
                            progressColor: callCount >= 95 ? Colors.red[400] : Colors.green,
                          );
                        },
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(left: 4, top: 1),
                            child: Text("API CALLS (60s)", style: TextStyle(fontSize: 9)),
                          ),
                          if (_apiController.delayCalls)
                            StreamBuilder<Map<String, dynamic>>(
                              stream: _apiController.queueStatsStream,
                              initialData: {'queueLength': 0, 'avgTime': 0},
                              builder: (BuildContext context, AsyncSnapshot<Map<String, dynamic>> snapshot) {
                                final int queueLength = snapshot.data?['queueLength'] ?? 0;
                                final double avgTime = snapshot.data?['avgTime'].toDouble() ?? 0;
                                return Text(
                                  "QUEUE: $queueLength${queueLength > 0 ? ' (delay ${avgTime.ceil()} sec)' : ''}",
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: queueLength == 0 ? _themeProvider!.mainText : Colors.red,
                                    fontWeight: queueLength == 0 ? FontWeight.normal : FontWeight.bold,
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              } else {
                return const SizedBox.shrink();
              }
            }),
            showMemory
                ? const Padding(padding: EdgeInsets.all(8.0), child: MemoryBarWidgetDrawer())
                : const SizedBox.shrink(),
            const Flexible(child: ChatLogoBubble()),
            const Padding(
              padding: EdgeInsets.only(top: 8.0),
              child: Text('TORN PDA', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: <Widget>[
                      SizedBox(
                        height: 30,
                        child: SegmentedToggle(
                          itemWidth: 35,
                          selectedIndex: _themeProvider!.currentTheme == AppTheme.light
                              ? 0
                              : _themeProvider!.currentTheme == AppTheme.dark
                              ? 1
                              : 2,
                          icons: [FontAwesome.sun_o, FontAwesome.moon_o, MdiIcons.ghost],
                          onToggle: (index) {
                            bool syncToast = false;
                            if (_settingsProvider.syncDeviceTheme) {
                              final brightness = WidgetsBinding.instance.platformDispatcher.platformBrightness;
                              if (brightness == Brightness.dark && index == 0 ||
                                  brightness == Brightness.light && index == 1 ||
                                  brightness == Brightness.light && index == 2) {
                                syncToast = true;
                                BotToast.showText(
                                  clickClose: true,
                                  text:
                                      "Automatic sync with your device theme is enabled: bear in mind that your "
                                      "current theme selection might be reverted!",
                                  textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                                  contentColor: Colors.orange[800]!,
                                  duration: const Duration(seconds: 6),
                                  contentPadding: const EdgeInsets.all(10),
                                );
                              }
                            }

                            if (index == 0) {
                              _themeProvider!.changeTheme = AppTheme.light;
                              if (_settingsProvider.syncTornWebTheme) {
                                _webViewProvider.changeTornTheme(dark: false);
                              }
                            } else if (index == 1) {
                              _themeProvider!.changeTheme = AppTheme.dark;
                              if (_settingsProvider.syncTornWebTheme) {
                                _webViewProvider.changeTornTheme(dark: true);
                              }
                            } else {
                              _themeProvider!.changeTheme = AppTheme.extraDark;
                              if (_settingsProvider.syncTornWebTheme) {
                                _webViewProvider.changeTornTheme(dark: true);
                              }
                              if (!syncToast) {
                                BotToast.showText(
                                  text: "Spooky...!",
                                  textStyle: const TextStyle(fontSize: 14, color: Colors.grey),
                                  contentColor: const Color(0xFF0C0C0C),
                                  contentPadding: const EdgeInsets.all(10),
                                );
                              }
                            }
                            setState(() {
                              SystemChrome.setSystemUIOverlayStyle(
                                SystemUiOverlayStyle(
                                  statusBarColor: _themeProvider!.statusBar,
                                  systemNavigationBarColor: _themeProvider!.statusBar,
                                  systemNavigationBarIconBrightness: Brightness.light,
                                  statusBarIconBrightness: Brightness.light,
                                ),
                              );
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  TctClock(
                    color: _themeProvider!.mainText,
                    onTap: () {
                      _webViewProvider.openBrowserPreference(
                        context: context,
                        url: "https://www.torn.com/calendar.php",
                        browserTapType: BrowserTapType.short,
                      );
                    },
                    onLongPress: () {
                      _webViewProvider.openBrowserPreference(
                        context: context,
                        url: "https://www.torn.com/calendar.php",
                        browserTapType: BrowserTapType.long,
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<DrawerSection> _getVisibleSections(SettingsProvider settingsProvider) {
    if (!UserHelper.isApiKeyValid) {
      return _allowSectionsWithoutKey;
    }

    final sectionsToIterate = drawerFullOrder(
      settingsProvider.drawerSectionOrder,
    ).map(DrawerSection.fromId).whereType<DrawerSection>();

    final visible = <DrawerSection>[];
    for (final section in sectionsToIterate) {
      if (section.hiddenHere) continue;
      // Existing feature toggles
      if (settingsProvider.disableTravelSection && section == DrawerSection.travel) {
        continue;
      }
      if (settingsProvider.disableTerritoryMap && section == DrawerSection.territoryMap) {
        continue;
      }
      if (!settingsProvider.rankedWarsInMenu && section == DrawerSection.rankedWars) {
        continue;
      }
      if (!Platform.isWindows) {
        if (!settingsProvider.stockExchangeInMenu && section == DrawerSection.stockMarket) {
          continue;
        }
      }
      if (!settingsProvider.showWikiInDrawer && section == DrawerSection.wiki) {
        continue;
      }

      // New user-defined visibility
      if (settingsProvider.drawerSectionHidden.contains(section.name)) {
        continue;
      }

      visible.add(section);
    }

    return visible;
  }

  Widget _getDrawerItems(SettingsProvider settingsProvider) {
    final drawerOptions = <Widget>[];
    final visibleSections = _getVisibleSections(settingsProvider);
    final order = drawerFullOrder(settingsProvider.drawerSectionOrder);
    var chatAdded = false;

    for (final section in visibleSections) {
      if (!chatAdded && order.indexOf(section.name) > order.indexOf(drawerChatId)) {
        drawerOptions.add(const ChatMenuBar());
        chatAdded = true;
      }
      if (section.isDivider) {
        drawerOptions.add(const Divider());
        continue;
      }

      if (section == DrawerSection.wiki) {
        drawerOptions.add(WikiMenu(themeProvider: _themeProvider!));
        continue;
      }

      drawerOptions.add(
        ListTileTheme(
          selectedColor: Colors.red,
          iconColor: _themeProvider!.mainText,
          child: Ink(
            color: section == _selected ? Colors.grey[300] : Colors.transparent,
            child: ListTile(
              leading: Icon(section.icon),
              title: Text(
                section.title,
                style: TextStyle(fontWeight: section == _selected ? FontWeight.bold : FontWeight.normal),
              ),
              selected: section == _selected,
              onTap: () => _onSelectItem(section),
            ),
          ),
        ),
      );
    }

    if (!chatAdded) drawerOptions.add(const ChatMenuBar());
    return Column(children: drawerOptions);
  }

  Widget _getPages() {
    switch (_activeDrawerIndex) {
      case DrawerSection.profile:
        return ProfilePage(
          callBackSection: _callSectionFromOutside,
          disableTravelSection: _onChangeDisableTravelSection,
        );
      case DrawerSection.travel:
        return const TravelPage();
      case DrawerSection.chaining:
        return KeyedSubtree(
          key: ValueKey(_chainingOpens),
          child: ChainingPage(retalsRedirection: _retalsRedirection),
        );
      case DrawerSection.loot:
        return LootPage();
      case DrawerSection.friends:
        return FriendsPage();
      case DrawerSection.stakeouts:
        return const StakeoutsPage();
      case DrawerSection.awards:
        return AwardsPage();
      case DrawerSection.items:
        return const ItemsPage();
      case DrawerSection.rankedWars:
        return const RankedWarsPage(calledFromMenu: true);
      case DrawerSection.territoryMap:
        return const TerritoryMapPage(calledFromMenu: true);
      case DrawerSection.stockMarket:
        return StockMarketAlertsPage(calledFromMenu: true, stockMarketInMenuCallback: _onChangeStockMarketInMenu);
      case DrawerSection.wiki:
        return Column(children: [WikiMenu(themeProvider: _themeProvider!)]);
      case DrawerSection.alerts:
        if (Platform.isWindows) return AlertsSettingsWindows();
        return AlertsSettings(_onChangeStockMarketInMenu);
      case DrawerSection.settings:
        return SettingsPage(statsController: _statsController);
      case DrawerSection.feedback:
        return const FeedbackPage();
      case DrawerSection.about:
        return AboutPage(uid: Platform.isWindows ? "" : FirebaseAuth.instance.currentUser?.uid ?? "");
      case DrawerSection.tips:
        return TipsPage();
      case DrawerSection.divider1:
      case DrawerSection.divider2:
        return const SizedBox.shrink();
    }
  }

  Future<void> _onSelectItem(DrawerSection section) async {
    Navigator.of(context).pop();
    _statsController.section(section);
    setState(() {
      _selected = section;
      _activeDrawerIndex = section;
    });
  }

  /// Local storage only. Must stay free of network calls, as [_localPreferencesCompleter]
  /// completes right after this and AuthRecoveryWidget is waiting on it
  Future _loadLocalPreferences() async {
    // Set up SettingsProvider so that user preferences are applied
    // ## Leave this first as other options below need this to be initialized ##
    await _settingsProvider.loadPreferences();
    // Widget storage can miss restored settings
    unawaited(_settingsProvider.syncAppWidgetSettings());

    // Set up UserScriptsProvider so that user preferences are applied
    await _userScriptsProvider.loadPreferencesAndScripts();

    // Join a stream which will receive a callback from main if applicable whenever the back button is pressed
    _willPopShouldOpenDrawer = _settingsProvider.willPopShouldOpenDrawerStream.stream;
    if (mounted) {
      _willPopSubscription = _willPopShouldOpenDrawer.listen((event) {
        _openDrawer();
      });
    }

    // Set up UserController. If key is empty, redirect to the Settings page.
    // Else, open the default
    // (the API refresh runs later, in [_loadStartupNetworkTasks])
    final userController = Get.find<UserController>();
    try {
      await userController.loadPreferences(refreshFromApi: false);
    } catch (e) {
      // UserController handles its own initialization
    }

    // If key is empty, redirect to the Settings page.
    if (!userController.isApiKeyValid) {
      _selected = DrawerSection.settings;
      _activeDrawerIndex = DrawerSection.settings;
      _statsController.section(DrawerSection.settings);
    } else {
      final resolvedSection = startSection(
        await Prefs().getDefaultSection(),
        territoryMapOff: _settingsProvider.disableTerritoryMap,
      );

      _selected = resolvedSection;
      _activeDrawerIndex = resolvedSection;
      _statsController.section(resolvedSection);
      unawaited(context.read<TerritoryMapUsage>().sync(disabled: _settingsProvider.disableTerritoryMap));
    }

    // Change device preferences
    SystemChrome.setPreferredOrientations(appOrientations(allowRotation: _settingsProvider.allowScreenRotation));
  }

  /// Startup work that hits the network. Runs after the connectivity check, so that a cold
  /// start without internet doesn't fire the profile call, the anonymous sign-in and the
  /// script update check into a dead connection
  Future _loadStartupNetworkTasks() async {
    final userController = Get.find<UserController>();

    try {
      await userController.refreshUserFromApi();
    } catch (e) {
      // UserController handles its own initialization
    }

    if (!userController.isApiKeyValid) {
      if (!Platform.isWindows) FirestoreHelper().resumePendingProfileDeletion();
      return;
    }

    await _initializeAndHandleFirebaseAuth();

    // Update last used time in Firebase when the app opens (we'll do the same in onResumed,
    // since some people might leave the app opened for weeks in the background)
    // Completer to ensure that we have a valid UID and avoid any race condition!!
    if (!Platform.isWindows) {
      FirestoreHelper().uidCompleter.future.whenComplete(() {
        _updateLastActiveTime();
        FirestoreHelper().syncDiscreetScheduleOffset();
        unawaited(retryStopSharingFlights());
      });
    }

    checkForScriptUpdates();
  }

  // ## Firebase Auth Quick Check ##
  // Handles post-import user creation and immediate auth check
  // AuthRecoveryWidget handles all retry/timeout logic for standard auth recovery
  Future<void> _initializeAndHandleFirebaseAuth() async {
    if (Platform.isWindows || _drawerUserChecked) {
      return;
    }

    if (!UserHelper.isApiKeyValid) return;

    // Case 1: Post-import user creation (NOT part of auth recovery, it's the LOCAL BACKUP)
    if (justImportedFromLocalBackup) {
      if (!_debugForceFirebaseAuthMissing && FirebaseAuth.instance.currentUser == null) {
        log(
          "🔒 Drawer: Post-import check. Firebase user is null, proceeding with new anonymous sign-in.",
          name: "AUTH CHECKS",
        );

        try {
          final User? newAnonUser = await (firebaseAuth.signInAnon(
            isAppUpdate: appHasBeenUpdated,
            maxRetries: appHasBeenUpdated ? 5 : 3,
          ));

          if (newAnonUser != null) {
            FirestoreHelper().markSignedIn();

            // Try to restore alerts from local snapshot (included in the backup)
            final alertsRestored =
                await FirestoreHelper().restoreAlertsFromLocalSnapshot(UserHelper.playerId, newSession: true) != null;
            if (alertsRestored) {
              log("🔒 Drawer: Alerts restored from local snapshot after import.", name: "AUTH CHECKS");
            }
            await _updateFirebaseDetails();

            // Show dialog only if alerts could NOT be restored (no snapshot or failed)
            // This dialog can be shown here with no postframe callback as it is inside
            // of the Preferences Completer, so the main FutureBuilder hasn't loaded
            if (!alertsRestored) {
              await showDialog(
                useRootNavigator: false,
                context: context,
                barrierDismissible: false,
                builder: (context) => const PrefsLocalAfterImportDialog(),
              );
            } else {
              // Brief confirmation that everything was restored successfully
              BotToast.showText(
                clickClose: true,
                text: "Local backup restored successfully, including your alerts configuration!",
                textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                contentColor: Colors.green,
                duration: const Duration(seconds: 5),
                contentPadding: const EdgeInsets.all(10),
              );
            }

            log(
              "🔒 Drawer: Firebase user created successfully after local import. UID: ${newAnonUser.uid}",
              name: "AUTH CHECKS",
            );
          } else {
            log("🔒 Drawer: CRITICAL - signInAnon returned null after local backup import.", name: "AUTH CHECKS");

            await FirebaseCrashlytics.instance.recordError(
              Exception('Auth Restoration: signInAnon returned null after import'),
              StackTrace.current,
              reason: 'Auth Restoration: Post-import sign-in returned null',
            );

            BotToast.showText(
              clickClose: true,
              text:
                  "A critical error occurred while creating your profile after the import.\n\n"
                  "Please check your internet connection, restart the app, and reload your API key in Settings.",
              textStyle: const TextStyle(fontSize: 14, color: Colors.white),
              contentColor: Colors.red,
              duration: const Duration(seconds: 10),
              contentPadding: const EdgeInsets.all(10),
            );
          }
        } catch (e, s) {
          log(
            "🔒 Drawer: CRITICAL - Failed to sign-in anonymously after local backup import. Error: $e",
            name: "AUTH CHECKS",
          );

          await FirebaseCrashlytics.instance.recordError(e, s, reason: 'Auth Restoration: Post-import sign-in failed');

          BotToast.showText(
            clickClose: true,
            text:
                "A critical error occurred while creating your profile after the import.\n\n"
                "Please check your internet connection, restart the app, and reload your API key in Settings.",
            textStyle: const TextStyle(fontSize: 14, color: Colors.white),
            contentColor: Colors.red,
            duration: const Duration(seconds: 10),
            contentPadding: const EdgeInsets.all(10),
          );
        }
      } else if (FirebaseAuth.instance.currentUser != null) {
        log(
          "🔒 Drawer: WARNING - justImportedFromLocalBackup is true, but a Firebase user already exists. UID: ${FirebaseAuth.instance.currentUser!.uid}",
          name: "AUTH CHECKS",
        );
        FirestoreHelper().markSignedIn();
      }

      justImportedFromLocalBackup = false;
      if (!_debugForceFirebaseAuthMissing) {
        _drawerUserChecked = true;
        return;
      }
    }

    // Case 2: Quick check for existing user (standard app launch)
    final User? user = FirebaseAuth.instance.currentUser;

    if (user != null && !_debugForceFirebaseAuthMissing) {
      log("🔒 Drawer: Session found immediately. UID: ${user.uid}", name: "AUTH CHECKS");
      FirestoreHelper().markSignedIn();
      _drawerUserChecked = true;
      return;
    }

    // No immediate user >> AuthRecoveryWidget will handle the recovery flow
    // Just mark as checked so we don't run this again
    log("🔒 Drawer: No immediate user found. AuthRecoveryWidget will handle recovery.", name: "AUTH CHECKS");
    _drawerUserChecked = true;
  }

  Future<void> _updateLastActiveTime() async {
    _preferencesCompleter.future.whenComplete(() async {
      // Prevents update on first load
      final api = UserHelper.apiKey;
      if (api.isEmpty) return;

      // Calculate difference between last recorded use and current time
      final now = DateTime.now().millisecondsSinceEpoch;
      final dTimeStamp = now - _settingsProvider.lastAppUse;
      final duration = Duration(milliseconds: dTimeStamp);

      // If the recorded check is over 2 days, upload it to FirestoreHelper(). 2 days allow for several
      // retries, even if Firebase makes inactive at 7 days (2 days here + 5 advertised)
      // Also update full user in case something is missing!
      if (duration.inDays > 2 || _forceFireUserReload) {
        await _updateFirebaseDetails();
        // This is triggered to true if the changelog activates.
        _forceFireUserReload = false;
      }

      if (duration.inDays > 1) {
        _settingsProvider.checkIfUserIsOnOCv2();
      }
    });
  }

  Future<void> _updateFirebaseDetails() async {
    if (FirebaseAuth.instance.currentUser == null) {
      log("Drawer: skip _updateFirebaseDetails, no Firebase user", name: "AUTH CHECKS");
      return;
    }

    // We save the key because the API call will reset it
    // Then get user's profile and update
    final savedKey = UserHelper.apiKey;
    if (savedKey.isEmpty) return;

    try {
      final dynamic prof = await ApiCallsV1.getOwnProfileBasic();
      if (prof is OwnProfileBasic) {
        // Update profile with the two fields it does not contain
        prof
          ..userApiKey = savedKey
          ..userApiKeyValid = true;

        await FirestoreHelper().uploadUsersProfileDetail(prof, userTriggered: true);
      }

      // Uploads last active time to Firebase
      final now = DateTime.now().millisecondsSinceEpoch;
      final success = await FirestoreHelper().uploadLastActiveTimeAndTokensToFirebase(now);
      if (success) {
        _settingsProvider.updateLastUsed = now;
      }
    } catch (e, s) {
      log("Failed to update Firebase details: $e", name: "AUTH CHECKS", stackTrace: s);
    }
  }

  Future<void> _showChangeLogDialog(BuildContext context) async {
    await showDialog(
      useRootNavigator: false,
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return const ChangeLog();
      },
    );
  }

  Future<void> _showAppwidgetExplanationDialog(BuildContext context) async {
    await showDialog(
      useRootNavigator: false,
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return const AppwidgetExplanationDialog();
      },
    );
  }

  Future<void> _showAppStatsAnnouncementDialog() async {
    // Version hardcoded - only allow users with version 0
    if (!_debugShowAllDialogs && (await Prefs().getAppStatsAnnouncementDialogVersion()) > 0) return;

    // For version 1, user needs to have 24 hours of app use
    final int savedSeconds = await Prefs().getStatsCumulatedAppUseSeconds();
    if (!_debugShowAllDialogs && savedSeconds < 86400) return;

    // If we are still in an old dialog version, get DB to see if we can are free to show it
    try {
      int? databaseDialogAllowed =
          (await FirebaseDatabase.instance.ref().child("announcement/version").once()).snapshot.value as int?;
      if (_debugShowAllDialogs || databaseDialogAllowed == 1) {
        // If we are allowed to proceed, show the dialog
        await showDialog(
          useRootNavigator: false,
          context: context,
          barrierDismissible: false,
          builder: (context) {
            return StatsAnnouncementDialog(themeProvider: _themeProvider);
          },
        );

        // Then update the version to the current one
        if (!_debugShowAllDialogs) {
          Prefs().setAppStatsAnnouncementDialogVersion(1);
        }
      }
    } catch (e) {
      log("Error while checking if stats announcement dialog is allowed: $e");
    }
  }

  Future<void> _showBugsAnnouncementDialog() async {
    final int savedSeconds = await Prefs().getStatsCumulatedAppUseSeconds();
    // Do not show version 0 (user scripts bugs) to new users
    // 43200 seconds = 12 hours
    if (!_debugShowAllDialogs && savedSeconds < 43200) return;
    if (!_debugShowAllDialogs && (await Prefs().getBugsAnnouncementDialogVersion()) > 0) return;

    try {
      await showDialog(
        useRootNavigator: false,
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return const BugsAnnouncementDialog();
        },
      );

      // Then update the version to the current one
      if (!_debugShowAllDialogs) {
        Prefs().setBugsAnnouncementDialogVersion(1);
      }
    } catch (e) {
      log("Error while checking if bugs announcement dialog is allowed: $e");
    }
  }

  Future<void> _showBackupReminderIfNeeded() async {
    try {
      // Do not show if app has just been updated to avoid losing prefs
      if (appHasBeenUpdated) return;

      // Only proceed if valid API key and feature enabled
      if (!UserHelper.isApiKeyValid) return;

      final bool reminderEnabled = await Prefs().getAutoBackupReminderEnabled();
      if (!reminderEnabled) return;

      final int currentTime = DateTime.now().millisecondsSinceEpoch;
      final int lastReminderShown = await Prefs().getAutoBackupLastReminderShown();
      final int lastBackupCreated = await Prefs().getAutoBackupLastLocalCreated();
      final int appUseSeconds = await Prefs().getStatsCumulatedAppUseSeconds();

      // Get backup reminder intervals (constants)
      const int reminderInterval = 90 * 24 * 60 * 60; // 90 days
      const int newUserThreshold = 7 * 24 * 60 * 60; // 7 days

      // For new users: show reminder after threshold (7 days of app use)
      if (lastBackupCreated == 0 && lastReminderShown == 0) {
        if (appUseSeconds >= newUserThreshold) {
          log('Backup reminder: Showing for new user after ${appUseSeconds}s of app use');
          await _showBackupReminderDialog(0);
          return;
        }
      }

      // For existing users: check if it's been long enough since last reminder/backup
      final int timeSinceLastBackup = currentTime - lastBackupCreated;

      // Use the more recent timestamp (either reminder shown or backup created)
      final int mostRecentTimestamp = math.max(lastReminderShown, lastBackupCreated);
      final int timeSinceMostRecent = currentTime - mostRecentTimestamp;

      // Convert to seconds for comparison
      final int secondsSinceMostRecent = (timeSinceMostRecent / 1000).floor();

      if (secondsSinceMostRecent >= reminderInterval) {
        // Calculate days since last backup for display
        final int daysSinceBackup = lastBackupCreated > 0 ? (timeSinceLastBackup / (1000 * 60 * 60 * 24)).floor() : 0;

        await _showBackupReminderDialog(daysSinceBackup);
      }
    } catch (e) {
      log("Error checking backup reminder: $e");
    }
  }

  Future<void> _showBackupReminderDialog(int daysSinceLastBackup) async {
    if (!mounted) return;

    try {
      final result = await showDialog<bool>(
        useRootNavigator: false,
        context: context,
        barrierDismissible: true,
        builder: (context) {
          return BackupReminderDialog(daysSinceLastBackup: daysSinceLastBackup);
        },
      );

      // If result is null (user dismissed), treat as "Not now"
      if (result == null) {
        await Prefs().setAutoBackupLastReminderShown(DateTime.now().millisecondsSinceEpoch);
      }
    } catch (e) {
      log("Error showing backup reminder dialog: $e");
    }
  }

  Future _showPdaUpdateDialog() async {
    // Allow users to disable the update dialog from Settings > Maintenance
    if (_settingsProvider.disableUpdateDialog && !_debugForcePdaUpdateDialog) return;

    final pdaUpdateDetailsString = _settingsProvider.pdaUpdateDetailsRC;
    if (pdaUpdateDetailsString.isEmpty) return;

    final updateDetails = PdaUpdateDetails.fromJsonString(pdaUpdateDetailsString);
    if (updateDetails == null || updateDetails.latestVersionCode == 0) return;

    final bool forceDialog = _debugForcePdaUpdateDialog;

    // Stop if this version is already queued during this app session
    // (initial fetch + onConfigUpdated can both call here)
    if (!forceDialog && _pdaUpdateDialogEnqueuedVersion == updateDetails.latestVersionCode) return;

    final currentCompilation = Platform.isAndroid ? androidCompilation : iosCompilation;
    final currentCompilationInt = int.tryParse(currentCompilation) ?? 0;
    if (!forceDialog && currentCompilationInt == 0) return;

    // Check if there's an update available for the current platform
    bool hasUpdate = false;
    if (Platform.isAndroid && updateDetails.isAndroidUpdate) {
      hasUpdate = updateDetails.latestVersionCode > currentCompilationInt;
    } else if (Platform.isIOS && updateDetails.isIosUpdate) {
      hasUpdate = updateDetails.latestVersionCode > currentCompilationInt;
    }

    if (!forceDialog && !hasUpdate) return;

    // Check if we already showed this update version dialog
    final lastShownVersion = await Prefs().getPdaUpdateDialogVersion();
    if (!forceDialog && !_debugShowAllDialogs && lastShownVersion == updateDetails.latestVersionCode) return false;

    _pdaUpdateDialogEnqueuedVersion = updateDetails.latestVersionCode;

    if (mounted) {
      DialogQueue.enqueue(
        dialogFunction: () async {
          try {
            final result = await showDialog<Map<String, dynamic>>(
              useRootNavigator: false,
              context: context,
              barrierDismissible: false,
              builder: (context) {
                return PdaUpdateDialog(updateDetails: updateDetails, themeProvider: _themeProvider);
              },
            );

            // Mark this version as shown
            if (!_debugShowAllDialogs) {
              await Prefs().setPdaUpdateDialogVersion(updateDetails.latestVersionCode);
            }

            if (result != null && result['shouldUpdate'] == true) {
              // If user wants to create backup, show backup dialog first
              if (result['createBackup'] == true) {
                final backupResult = await showDialog<bool>(
                  useRootNavigator: false,
                  context: context,
                  barrierDismissible: true,
                  builder: (context) {
                    return const BackupReminderDialog(
                      daysSinceLastBackup: 0, // Use 0 for pre-update backup
                    );
                  },
                );

                // If backup was cancelled, don't proceed with update
                if (backupResult != true) {
                  return false;
                }
              }

              // Proceed with opening store
              final storeUrl = Platform.isIOS
                  ? 'https://apps.apple.com/app/torn-pda/id1510138514'
                  : 'https://play.google.com/store/apps/details?id=com.manuito.tornpda';

              if (await canLaunchUrl(Uri.parse(storeUrl))) {
                await launchUrl(Uri.parse(storeUrl), mode: LaunchMode.externalApplication);
              }
            }

            return true;
          } catch (e) {
            log("Error while showing PDA update dialog: $e");
            return false;
          }
        },
        dialogName: "PDA Update",
        context: context,
        priority: 90,
      );
    }
  }

  Future<void> _showRemoteAnnouncement() async {
    try {
      await _finishedWithPreferencesAndDialogs;
      final seenId = await Prefs().getRemoteAnnouncementSeen();
      final announcement = RemoteAnnouncement.parse(remoteConfig.getString("pda_announcement"));
      if (announcement == null || !mounted || announcement.id == _announcementEnqueuedId) return;
      final applies = announcement.appliesTo(
        playerId: UserHelper.playerId,
        platform: Platform.isAndroid ? "android" : "ios",
        build: int.tryParse(Platform.isAndroid ? androidCompilation : iosCompilation) ?? 0,
        now: DateTime.now(),
        seenId: seenId,
      );
      if (!applies) return;

      _announcementEnqueuedId = announcement.id;
      DialogQueue.enqueue(
        dialogFunction: () async {
          await showDialog(
            useRootNavigator: false,
            context: context,
            barrierDismissible: false,
            builder: (context) => RemoteAnnouncementDialog(announcement: announcement),
          );
          await Prefs().setRemoteAnnouncementSeen(announcement.id);
          return true;
        },
        dialogName: "Remote Announcement",
        context: context,
        priority: 0,
      );
    } catch (e) {
      log("Error showing remote announcement: $e");
    }
  }

  void _callSectionFromOutside(DrawerSection section) {
    _webViewProvider.closeSplitDevTools();
    setState(() {
      if (!_webViewProvider.webViewSplitActive) {
        _webViewProvider.browserShowInForeground = false;
      }

      _selected = section;
      _activeDrawerIndex = section;
    });
    _statsController.section(section);
    _getPages();
  }

  void _openFeedbackFromOutside(String id) {
    if (!isFeedbackDocId(id)) return;
    Get.find<FeedbackController>().requestOpen(id);
    _preferencesCompleter.future.whenComplete(() => _callSectionFromOutside(DrawerSection.feedback));
  }

  void _openTerritoryAlert(AlertTap? tap) {
    if (_settingsProvider.disableTerritoryMap) return;
    if (tap != null) context.read<TerritoryAlertsController>().openTap(tap);
    _callSectionFromOutside(DrawerSection.territoryMap);
  }

  Future<bool> _handleTravelEntryAction({required String action}) async {
    if (action != "foreignStocks") return false;

    final destination = await _getCurrentTravelDestination();
    if (destination == null || destination == "Torn") return false;

    await _openForeignStocksPageIfNeeded(temporaryDestinationCountry: destination);
    return true;
  }

  // Travel agency is blocked abroad
  Future<String> _restockTapUrl() async {
    final destination = await _getCurrentTravelDestination();
    if (destination != null && destination != "Torn") return "https://www.torn.com";
    return "https://www.torn.com/travelagency.php";
  }

  Future<String?> _getCurrentTravelDestination() async {
    final profileResponse = await ApiCallsV1.getOwnProfileExtended(limit: 3);
    if (profileResponse is OwnProfileExtended) {
      return profileResponse.travel?.destination;
    }

    log("Unable to resolve travel destination before travel tap routing: $profileResponse");
    return null;
  }

  Future<void> _openForeignStocksPageIfNeeded({String? temporaryDestinationCountry}) async {
    await _preferencesCompleter.future;
    if (!mounted || routeName == "foreign_stock" || _openingForeignStocksExternally) return;

    _openingForeignStocksExternally = true;

    _webViewProvider.closeSplitDevTools();
    if (!_webViewProvider.webViewSplitActive) {
      _webViewProvider.browserShowInForeground = false;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || routeName == "foreign_stock") {
        _openingForeignStocksExternally = false;
        return;
      }

      Navigator.of(context)
          .push(
            MaterialPageRoute(
              settings: const RouteSettings(name: 'foreign_stocks'),
              builder: (BuildContext context) =>
                  ForeignStockPage(apiKey: UserHelper.apiKey, temporaryDestinationCountry: temporaryDestinationCountry),
            ),
          )
          .whenComplete(() {
            _openingForeignStocksExternally = false;
          });
    });
  }

  void _openDrawer() {
    if (!mounted) return;
    if (routeWithDrawer) {
      // Dialogs sit on top of this route and the back button never reaches them
      final ModalRoute<dynamic>? route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) {
        Navigator.of(context).maybePop();
        return;
      }

      if (_webViewProvider.splitAppSide == SplitSide.right) {
        _scaffoldKey.currentState!.openEndDrawer();
      } else {
        _scaffoldKey.currentState!.openDrawer();
      }
    }
  }

  void _onChangeDisableTravelSection(bool disable) {
    setState(() {
      _settingsProvider.changeDisableTravelSection = disable;
    });
  }

  void _onChangeStockMarketInMenu(bool inMenu) {
    setState(() {
      _settingsProvider.changeStockExchangeInMenu = inMenu;
    });
  }

  void _clearBadge() {
    try {
      AppBadgePlus.updateBadge(0);
    } catch (e) {
      // Not supported?
    }
  }

  Future<void> _openBackgroundStockDialog(String update) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 0.0,
          backgroundColor: Colors.transparent,
          content: SingleChildScrollView(
            child: Stack(
              children: <Widget>[
                SingleChildScrollView(
                  child: Container(
                    padding: const EdgeInsets.only(top: 45, bottom: 16, left: 16, right: 16),
                    margin: const EdgeInsets.only(top: 15),
                    decoration: BoxDecoration(
                      color: _themeProvider!.secondBackground,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10.0, offset: Offset(0.0, 10.0))],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min, // To make the card compact
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  "STOCK MARKET UPDATE!",
                                  style: TextStyle(fontSize: 11, color: _themeProvider!.mainText),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Flexible(
                          child: Text(update, style: TextStyle(fontSize: 11, color: _themeProvider!.mainText)),
                        ),
                        const SizedBox(height: 15),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: <Widget>[
                            TextButton(
                              child: const Text("Stock Exchange"),
                              onPressed: () async {
                                _webViewProvider.openBrowserPreference(
                                  context: context,
                                  url: "https://www.torn.com/page.php?sid=stocks",
                                  browserTapType: BrowserTapType.notification,
                                );
                                Navigator.of(context).pop();
                              },
                            ),
                            const SizedBox(width: 10),
                            TextButton(
                              child: const Text("Close"),
                              onPressed: () {
                                Navigator.of(context).pop();
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  child: CircleAvatar(
                    radius: 26,
                    backgroundColor: _themeProvider!.secondBackground,
                    child: CircleAvatar(
                      backgroundColor: _themeProvider!.secondBackground,
                      radius: 22,
                      child: const SizedBox(
                        height: 34,
                        width: 34,
                        child: Icon(MdiIcons.chartLine, color: Colors.green),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void checkForScriptUpdates() {
    // Rate limit: only check once per hour
    final hoursSinceLastCheck = DateTime.now().difference(_lastScriptUpdateCheck).inHours;
    if (hoursSinceLastCheck < 1) {
      return;
    }

    _lastScriptUpdateCheck = DateTime.now();

    final int alreadyAvailableCount = _userScriptsProvider.userScriptList
        .where((s) => s.updateStatus == UserScriptUpdateStatus.updateAvailable)
        .length;

    _userScriptsProvider.checkForUpdates().then((i) async {
      // Check if we need to show a notification (only if there are any new updates)
      if (_userScriptsProvider.userScriptsNotifyUpdates && i - alreadyAvailableCount > 0) {
        const String channelTitle = 'Manual scripts';
        const String channelSubtitle = 'Manual scripts';
        const String channelDescription = 'Manual notifications for scripts';
        final String notificationTitle = 'Script Update Available';
        final String notificationSubtitle =
            'You have $i script update${i == 1 ? "" : "s"} available, '
            'visit the UserScripts section to update them';
        final int notificationId = 777;
        final String notificationPayload = "scriptupdate";

        final modifier = await getNotificationChannelsModifiers();
        final androidPlatformChannelSpecifics = AndroidNotificationDetails(
          "$channelTitle ${modifier.channelIdModifier}",
          "$channelSubtitle ${modifier.channelIdModifier}",
          channelDescription: channelDescription,
          priority: Priority.high,
          visibility: NotificationVisibility.public,
          icon: 'notification_icon',
          color: Colors.grey,
          ledColor: const Color.fromARGB(255, 255, 0, 0),
          ledOnMs: 1000,
          ledOffMs: 500,
        );

        const iOSPlatformChannelSpecifics = DarwinNotificationDetails(
          presentSound: true,
          sound: 'slow_spring_board.aiff',
        );

        final platformChannelSpecifics = NotificationDetails(
          android: androidPlatformChannelSpecifics,
          iOS: iOSPlatformChannelSpecifics,
        );

        flutterLocalNotificationsPlugin.show(
          notificationId,
          notificationTitle,
          notificationSubtitle,
          platformChannelSpecifics,
          payload: notificationPayload,
        );
      }
      log(
        "UserScripts checkForUpdates() completed with $i updates available, $alreadyAvailableCount "
        "already prompted, should notify: ${_userScriptsProvider.userScriptsNotifyUpdates}",
      );
    });
  }

  void _syncThemeWithDeviceSettings() {
    _preferencesCompleter.future.whenComplete(() async {
      if (!_settingsProvider.syncDeviceTheme) return;

      final brightness = WidgetsBinding.instance.platformDispatcher.platformBrightness;
      if (brightness == Brightness.dark && _themeProvider!.currentTheme == AppTheme.light) {
        _themeProvider!.changeTheme = AppTheme.dark;
        if (_settingsProvider.syncTornWebTheme) {
          _webViewProvider.changeTornTheme(dark: true);
        }
      } else if (brightness == Brightness.light && _themeProvider!.currentTheme != AppTheme.light) {
        _themeProvider!.changeTheme = AppTheme.light;
        if (_settingsProvider.syncTornWebTheme) {
          _webViewProvider.changeTornTheme(dark: false);
        }
      }
    });
  }

  Future<void> _initialiseLiveActivitiesBridgeService() async {
    _preferencesCompleter.future.whenComplete(() async {
      final bool isAndroid = Platform.isAndroid;
      final bool isIos = Platform.isIOS;

      if (!isAndroid && !isIos) return;
      final bool enabledForPlatform = isAndroid
          ? (_settingsProvider.androidLiveActivityTravelEnabled || _settingsProvider.androidLiveActivityRacingEnabled)
          : (_settingsProvider.iosLiveActivityTravelEnabled || _settingsProvider.iosLiveActivityRacingEnabled);
      if (!enabledForPlatform) return;

      if (isIos && kSdkIos < 16.2) {
        // Regardless of user settings, disable Live Activities on iOS versions below 16.2
        _settingsProvider.iosLiveActivityTravelEnabled = false;
        _settingsProvider.iosLiveActivityRacingEnabled = false;
        return;
      }

      if (isAndroid && kSdkAndroid < 26) {
        return;
      }

      final bridgeController = Get.find<LiveActivityBridgeController>();
      final travelController = Get.find<LiveActivityTravelController>();

      bridgeController.initializeHandler();
      if (isAndroid || _settingsProvider.iosLiveActivityTravelEnabled) {
        await travelController.activate(_settingsProvider);
      }
      if ((isIos && _settingsProvider.iosLiveActivityRacingEnabled) ||
          (isAndroid && _settingsProvider.androidLiveActivityRacingEnabled)) {
        await Get.find<LiveActivityRacingController>().activate();
      }
    });
  }

  Future<void> _configureHighRefreshRate() async {
    try {
      await _settingsProvider.configureRefreshRate();
    } catch (e) {
      log('Error configuring refresh rate: $e');
    }
  }
}
