import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';
import 'package:torn_pda/firebase_options.dart';
import 'package:torn_pda/main.dart' show analytics;
import 'package:torn_pda/models/appwidget/appwidget_api_model.dart';
import 'package:torn_pda/models/appwidget/appwidget_store_values.dart';
import 'package:torn_pda/models/chaining/chain_bonus.dart';
import 'package:torn_pda/models/profile/own_profile_basic.dart';
import 'package:torn_pda/models/profile/shortcuts_model.dart';
import 'package:torn_pda/providers/api/api_utils.dart';
import 'package:torn_pda/providers/api/api_v1_calls.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/utils/appwidget/installed_widgets_info.dart';
import 'package:torn_pda/utils/appwidget/pda_widget_lists_stocks.dart';
import 'package:torn_pda/utils/appwidget/pda_widget_ranked_war.dart';
import 'package:torn_pda/utils/appwidget/pda_widget_restocks.dart';
import 'package:torn_pda/utils/appwidget/widgets_last_open.dart';
import 'package:torn_pda/utils/background_prefs.dart';
import 'package:torn_pda/utils/country_check.dart';
import 'package:torn_pda/utils/live_activities/live_activity_bridge.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/time_formatter.dart';
import 'package:torn_pda/widgets/profile/shortcut_icon_picker.dart';
import 'package:workmanager/workmanager.dart';

const String iOSRankedWarWidgetRefreshTaskID = "com.manuito.tornpda.ranked_widget_refresh";

const bool _debugWidgetCooldowns = false;

// =================================================================================
// Workmanager entry point (router for background tasks on both platforms)
// =================================================================================

/// Workmanager entrypoint that routes background tasks to the proper platform implementation.
/// Called from:
/// - main.dart → Workmanager().initialize(widgetBackgroundTaskDispatcher)
/// Purpose: Single entry-point for Android/iOS background tasks (must be a VM entry-point).
@pragma("vm:entry-point")
void widgetBackgroundTaskDispatcher() {
  WidgetsFlutterBinding.ensureInitialized();
  Workmanager().executeTask((taskName, inputData) async {
    log("Workmanager callbackDispatcher triggered for task: $taskName");

    if (Platform.isAndroid) {
      return await _updateWidgetsInBackgroundAndroid(taskName, inputData);
    } else if (Platform.isIOS) {
      return await _updateWidgetsInBackgroundIOS(taskName, inputData);
    }

    return Future.value(true);
  });
}

// =================================================================================
// Background update logic for ANDROID
// =================================================================================

/// Android background worker.
/// Called from:
/// - widgetBackgroundTaskDispatcher (when Platform.isAndroid)
/// Purpose:
/// - For the periodic task ('wm_backgroundUpdate'): start the pass chain if it is not alive.
/// - For a pass ('wm_backgroundPass'): fetch data and queue the next pass in 3 minutes.
/// Why Android differs: WorkManager allows fairly flexible scheduling; one unique chain keeps passes apart.
Future<bool> _updateWidgetsInBackgroundAndroid(String taskName, Map<String, dynamic>? inputData) async {
  DateTime now = DateTime.now();
  String timeString = "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}";
  log("Android Widget $taskName update @$timeString");

  if (taskName == 'com.tornpda.liveactivity.arrival_backup') {
    return await _handleLiveActivityBackup(inputData);
  }

  if (taskName == restockRetryTask) {
    await refreshWidgetRestocksNow();
    return true;
  }

  final installed = await getInstalledWidgetsInfo();
  if (!installed.anyWidgetInstalled) {
    return true;
  }

  // Paused: show the common screen, stop the chain
  if (await widgetsArePaused()) {
    await updateInstalledWidgets(installed);
    return true;
  }

  if (taskName == 'wm_backgroundUpdate') {
    // No-op while a pass is pending
    await Workmanager().registerOneOffTask(
      _widgetPassName,
      _widgetPassTask,
      constraints: _needsNetwork(),
      existingWorkPolicy: ExistingWorkPolicy.keep,
    );
  } else if (taskName == _widgetPassTask) {
    await _runWidgetPass(const Duration(seconds: 60), () => fetchAndPersistWidgetData(trigger: taskName));

    final started = await HomeWidget.getWidgetData<int>('widget_fetch_started') ?? 0;
    final sinceStart = DateTime.now().millisecondsSinceEpoch - started;
    // Queued after this pass ends
    await Workmanager().registerOneOffTask(
      _widgetPassName,
      _widgetPassTask,
      initialDelay: Duration(milliseconds: (180000 - sinceStart).clamp(60000, 180000)),
      constraints: _needsNetwork(),
      existingWorkPolicy: ExistingWorkPolicy.append,
    );
  }

  return true;
}

const String _widgetPassName = 'pdaWidget_background_pass';
const String _widgetPassTask = 'wm_backgroundPass';

// Without it Android 15+ blocks background network
Constraints _needsNetwork() => Constraints(networkType: NetworkType.connected);

// Passes run in several isolates
Future<void> _runWidgetPass(Duration minGap, Future<void> Function() pass) async {
  final now = DateTime.now().millisecondsSinceEpoch;
  final started = await HomeWidget.getWidgetData<int>('widget_fetch_started') ?? 0;
  final finished = await HomeWidget.getWidgetData<int>('widget_fetch_finished') ?? 0;
  final elapsed = now - started;
  // Hung pass frees after 2 minutes
  final running = finished < started && elapsed >= 0 && elapsed < 120000;
  if (running || (elapsed >= 0 && elapsed < minGap.inMilliseconds)) return;

  await HomeWidget.saveWidgetData<int>('widget_fetch_started', now);
  try {
    await pass();
  } finally {
    await HomeWidget.saveWidgetData<int>('widget_fetch_finished', DateTime.now().millisecondsSinceEpoch);
  }
}

// =================================================================================
// Background update logic for iOS
// =================================================================================

/// iOS background worker.
/// Called from:
/// - widgetBackgroundTaskDispatcher (when Platform.isIOS)
/// Purpose:
/// - Perform a fetch attempt and return success/failure so the system can infer rescheduling.
/// Why iOS differs: iOS background execution is budgeted and opportunistic; we avoid chaining one-offs and
/// simply report success/failure to let the system decide future runs.
Future<bool> _updateWidgetsInBackgroundIOS(String taskName, Map<String, dynamic>? inputData) async {
  DateTime now = DateTime.now();
  String timeString = "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}";
  log("iOS Widget BGProcessingTask update @$timeString - Task: $taskName");

  if (!(await getInstalledWidgetsInfo()).anyWidgetInstalled || await widgetsArePaused()) {
    return true;
  }

  try {
    await fetchAndPersistWidgetData();
    return true;
  } catch (e, s) {
    log("Error during iOS background data fetch: $e\n$s");
    return false;
  }
}

/// Handles widget deep-links/intents coming from HomeWidget (e.g., tap reload).
/// Called from:
/// - main.dart → HomeWidget.registerInteractivityCallback(onWidgetInteractivityCallback)
/// Purpose: Toggle the 'reloading' flag, fetch data, and notify widgets to redraw.
@pragma("vm:entry-point")
FutureOr<void> onWidgetInteractivityCallback(Uri? data) async {
  if (data == null) return;

  if (data.host == 'reload_clicked' || data.path.contains('reload_clicked')) {
    if (await widgetsArePaused()) {
      await updateInstalledWidgets();
      return;
    }
    log("onWidgetInteractivityCallback: BACKGROUND RELOAD - reload_clicked detected");
    Future<void> reload() async {
      HomeWidget.saveWidgetData<bool>('reloading', true);
      await updateInstalledWidgets();

      await fetchAndPersistWidgetData(trigger: 'reload_clicked');

      HomeWidget.saveWidgetData<bool>('reloading', false);
      await updateInstalledWidgets();
    }

    if (Platform.isAndroid) {
      await _runWidgetPass(const Duration(seconds: 10), reload);
    } else {
      await reload();
    }
  }
}

/// Fetches API data and persists it for installed widgets (main + ranked war).
/// Called from:
/// - Background workers on both platforms
/// - syncBackgroundRefreshWithWidgetInstallation (when app is active to force an immediate refresh)
/// - onWidgetInteractivityCallback (manual refresh)
/// Purpose:
/// - Detect which widgets are installed
/// - Read API key from Prefs, fetch data, write shared data via HomeWidget.saveWidgetData
/// - Update widgets after persisting data
Future<void> fetchAndPersistWidgetData({String trigger = "app"}) async {
  InstalledWidgetsInfo? installedWidgets;
  try {
    installedWidgets = await getInstalledWidgetsInfo();
    if (!installedWidgets.anyWidgetInstalled) {
      return;
    }

    final bool needsUserData = installedWidgets.needsUserData;
    final bool isRankedWarWidgetInstalled = installedWidgets.isRankedWarWidgetInstalled;

    String apiKey = "";
    var savedUserRaw = await BackgroundPrefs().getOwnDetails();
    if (savedUserRaw.isNotEmpty) {
      try {
        apiKey = ownProfileBasicFromJson(savedUserRaw).userApiKey ?? "";
      } catch (e) {
        apiKey = "";
      }
    }

    // Set last updated time globally for all widgets that might need it
    String restoredTimeFormat = await BackgroundPrefs().getDefaultTimeFormat();
    TimeFormatSetting timePrefs = restoredTimeFormat == '24' ? TimeFormatSetting.h24 : TimeFormatSetting.h12;
    DateFormat formatter;
    switch (timePrefs) {
      case TimeFormatSetting.h24:
        formatter = DateFormat('HH:mm');
        break;
      case TimeFormatSetting.h12:
        formatter = DateFormat('hh:mm a');
        break;
    }
    bool timeZoneIsLocal = (await BackgroundPrefs().getDefaultTimeZone()) != 'torn';
    HomeWidget.saveWidgetData<String>(
        'last_updated',
        "${formatter.format(timeZoneIsLocal ? DateTime.now() : DateTime.now().toUtc())} "
            "${timeZoneIsLocal ? 'LT' : 'TCT'}");

    if (needsUserData && Platform.isIOS) {
      await shareSetupWithIosWidget();
    } else if (needsUserData) {
      await _shareTimeSettings();
    }

    if (apiKey.isEmpty) {
      if (needsUserData && Platform.isAndroid) {
        HomeWidget.saveWidgetData<bool>('main_layout_visibility', false);
        HomeWidget.saveWidgetData<bool>('error_layout_visibility', true);
        HomeWidget.saveWidgetData<String>('error_message', "No API key found!");
        await clearWidgetListsAndStocks();
      }
      if (isRankedWarWidgetInstalled) {
        HomeWidget.saveWidgetData<bool>('rw_widget_visibility', false);
      }
    } else {
      if (needsUserData && Platform.isAndroid) {
        await _refreshMainPdaWidgetData(apiKey, trigger, installedWidgets);
      }
      if (Platform.isAndroid && installedWidgets.isRestockWidgetInstalled) {
        await refreshWidgetRestocks();
      }
      if (isRankedWarWidgetInstalled) {
        await refreshRankedWarWidgetData(savedUserRaw, apiKey);
      }
    }
  } catch (e, t) {
    log("ERROR AT API WIDGET: $e, $t");
    HomeWidget.saveWidgetData<bool>('reloading', false);
  }

  try {
    await updateInstalledWidgets(installedWidgets);
  } catch (e) {
    log("Error updating widgets: $e");
  }
}

/// Schedules periodic background refresh according to platform.
/// Called from:
/// - syncBackgroundRefreshWithWidgetInstallation (when at least one widget is installed)
/// Purpose:
/// - Android: one periodic task as a fallback, plus the 3-minute pass chain if it is not alive
/// - iOS: register BG task for RankedWar only if installed (system decides cadence/budget)
Future<void> startBackgroundRefresh() async {
  final installedWidgets = await getInstalledWidgetsInfo();
  if (!installedWidgets.anyWidgetInstalled) {
    return;
  }

  try {
    if (Platform.isAndroid) {
      Workmanager().registerPeriodicTask(
        "pdaWidget_background",
        'wm_backgroundUpdate',
        constraints: _needsNetwork(),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      );
      await Workmanager().registerOneOffTask(
        _widgetPassName,
        _widgetPassTask,
        initialDelay: const Duration(minutes: 3),
        constraints: _needsNetwork(),
        existingWorkPolicy: ExistingWorkPolicy.keep,
      );
    } else if (Platform.isIOS) {
      final active = await Workmanager().printScheduledTasks();
      if (installedWidgets.isRankedWarWidgetInstalled) {
        if (!active.contains(iOSRankedWarWidgetRefreshTaskID)) {
          Workmanager().registerPeriodicTask(
            iOSRankedWarWidgetRefreshTaskID,
            iOSRankedWarWidgetRefreshTaskID,
          );
        }
      }
    }
  } catch (e) {
    log("Error starting background update: $e");
  }
}

/// Aligns background tasks with actual widget installation state and can force an immediate refresh when app is active.
/// Called from:
/// - main.dart at startup
/// - drawer.dart on resume lifecycle
/// Purpose:
/// - Start tasks if any widget is present; cancel if none
/// - Toggle 'reloading' and force a foreground refresh to keep widgets fresh while app is open
Future<void> syncBackgroundRefreshWithWidgetInstallation() async {
  log("Handling appWidget background status!");

  final installedWidgets = await getInstalledWidgetsInfo();

  if (installedWidgets.anyWidgetInstalled) {
    await HomeWidget.saveWidgetData<bool>('background_active', true);
    await startBackgroundRefresh();
  } else {
    bool wasBackgroundActive = await HomeWidget.getWidgetData<bool>('background_active', defaultValue: false) ?? false;
    if (wasBackgroundActive) {
      log("No widgets present but service was active: disabling all background tasks");
      await cancelAllWidgetBackgroundTasks();
      await HomeWidget.saveWidgetData<bool>('background_active', false);
    }
  }

  if (installedWidgets.anyWidgetInstalled) {
    Future<void> refresh() async {
      await HomeWidget.saveWidgetData<bool>('reloading', true);
      await updateInstalledWidgets(installedWidgets);

      await fetchAndPersistWidgetData();

      await HomeWidget.saveWidgetData<bool>('reloading', false);
      await updateInstalledWidgets(installedWidgets);
    }

    if (Platform.isAndroid) {
      await _runWidgetPass(const Duration(seconds: 60), refresh);
    } else {
      await refresh();
    }
  } else {
    if (Platform.isIOS) await shareSetupWithIosWidget();
    await HomeWidget.saveWidgetData<bool>('reloading', false);
  }

  try {
    analytics?.setUserProperty(name: "widget", value: installedWidgets.anyWidgetInstalled ? "on" : "off");
  } catch (_) {}
}

/// Cancels all platform-specific background tasks related to widgets.
/// Called from:
/// - syncBackgroundRefreshWithWidgetInstallation (when no widgets installed)
/// Purpose: Keep WorkManager/BG tasks clean and not duplicated.
Future<void> cancelAllWidgetBackgroundTasks() async {
  if (Platform.isAndroid) {
    await Workmanager().cancelByUniqueName('pdaWidget_background');
    await Workmanager().cancelByUniqueName(_widgetPassName);
  } else if (Platform.isIOS) {
    await Workmanager().cancelByUniqueName(iOSRankedWarWidgetRefreshTaskID);
  }
}

/// Fetches main PDA widget data and persists it for the main widget.
/// Called from:
/// - fetchAndPersistWidgetData (any widget reading user data)
/// Purpose: Build status/counters/shortcuts snapshot for the main widget UI.
Future<void> _refreshMainPdaWidgetData(String apiKey, String trigger, InstalledWidgetsInfo installed) async {
  // Denied keys retry on manual reload
  final stocksDenied = await HomeWidget.getWidgetData<bool>('stocks_denied') ?? false;
  var withStocks = installed.names.contains(stocksWidgetName) && (!stocksDenied || trigger == 'reload_clicked');
  var user = await ApiCallsV1.getAppWidgetInfo(forcedApiKey: apiKey, limit: 0, withStocks: withStocks);

  if (user is ApiError && user.errorId == 100) {
    // Retry in case of timeout
    log("Widget timed out, retrying once after 5 seconds");
    await Future.delayed(const Duration(seconds: 5));
    user = await ApiCallsV1.getAppWidgetInfo(forcedApiKey: apiKey, limit: 0, withStocks: withStocks);
  }

  if (withStocks && user is ApiError && user.errorId == 16) {
    withStocks = false;
    user = await ApiCallsV1.getAppWidgetInfo(forcedApiKey: apiKey, limit: 0, withStocks: false);
    if (user is AppWidgetApiModel) HomeWidget.saveWidgetData<bool>('stocks_denied', true);
  } else if (withStocks && user is AppWidgetApiModel) {
    HomeWidget.saveWidgetData<bool>('stocks_denied', false);
  }

  if (user is AppWidgetApiModel) {
    HomeWidget.saveWidgetData<bool>('main_layout_visibility', true);
    HomeWidget.saveWidgetData<bool>('error_layout_visibility', false);

    String statusDescription = user.status!.description!;
    String state = user.status!.state!;
    String country = countryCheck(state: state, description: statusDescription);

    if (!country.contains("Torn")) {
      // We are flying abroad or in another country

      // And not in a (foreign hospital)
      if (state != "Hospital") {
        var dateTimeArrival = DateTime.fromMillisecondsSinceEpoch(user.travel!.timestamp! * 1000);
        var timeDifference = dateTimeArrival.difference(DateTime.now());
        String twoDigits(int n) => n.toString().padLeft(2, "0");
        String twoDigitMinutes = twoDigits(timeDifference.inMinutes.remainder(60));
        if (getTravelDirection(description: statusDescription) == TravelDirection.outbound) {
          // Destination is resolved via countryCheck (handles both old and new API formats)
          statusDescription = country;

          // Shorten certain destinations so that we leave as much space as possible for the time
          statusDescription = statusDescription.replaceAll("Cayman Islands", "Cayman");
          statusDescription = statusDescription.replaceAll("South Africa", "S. Africa");
          statusDescription = statusDescription.replaceAll("United Kingdom", "UK");

          statusDescription += ' in ${twoDigits(timeDifference.inHours)}h ${twoDigitMinutes}m';
          statusDescription = statusDescription.replaceAll("00h ", "");
          HomeWidget.saveWidgetData<String>("travel", "right");
        } else if (state == "Abroad") {
          statusDescription = "Visiting $country";
          HomeWidget.saveWidgetData<String>("travel", "visiting");
        }
      } else {
        // Special case for when we are hospitalized abroad
        var hospitalRelease = DateTime.fromMillisecondsSinceEpoch(user.status!.until! * 1000);
        var timeDifference = hospitalRelease.difference(DateTime.now());
        String twoDigits(int n) => n.toString().padLeft(2, "0");
        String twoDigitMinutes = twoDigits(timeDifference.inMinutes.remainder(60));
        statusDescription = "Hospital in $country: ${twoDigits(timeDifference.inHours)}h ${twoDigitMinutes}m";
        statusDescription = statusDescription.replaceAll("00h ", "");
      }
    } else {
      // Country is reported as Torn

      if (getTravelDirection(description: statusDescription) == TravelDirection.returning) {
        // Are we flying back?
        var dateTimeArrival = DateTime.fromMillisecondsSinceEpoch(user.travel!.timestamp! * 1000);
        var timeDifference = dateTimeArrival.difference(DateTime.now());
        String twoDigits(int n) => n.toString().padLeft(2, "0");
        String twoDigitMinutes = twoDigits(timeDifference.inMinutes.remainder(60));
        statusDescription = "Torn in";
        statusDescription += ' ${twoDigits(timeDifference.inHours)}h ${twoDigitMinutes}m';
        statusDescription = statusDescription.replaceAll("00h ", "");
        HomeWidget.saveWidgetData<String>("travel", "left");
      } else {
        // We at home in Torn
        HomeWidget.saveWidgetData<String>("travel", "no");

        // Red status in Torn (hospital/jail)
        if (user.status!.color! == "red") {
          bool repatriated = false;
          if (user.travel!.timeLeft! > 0) {
            // Repatriated
            repatriated = true;
            var dateTimeArrival = DateTime.fromMillisecondsSinceEpoch(user.travel!.timestamp! * 1000);
            var timeDifference = dateTimeArrival.difference(DateTime.now());
            String twoDigits(int n) => n.toString().padLeft(2, "0");
            String twoDigitMinutes = twoDigits(timeDifference.inMinutes.remainder(60));
            statusDescription = "Repatriated in";
            statusDescription += ' ${twoDigits(timeDifference.inHours)}h ${twoDigitMinutes}m';
            statusDescription = statusDescription.replaceAll("00h ", "");
            HomeWidget.saveWidgetData<String>("travel", "left");
          }

          var redEnd = DateTime.fromMillisecondsSinceEpoch(user.status!.until! * 1000);
          var timeDifference = redEnd.difference(DateTime.now());
          String twoDigits(int n) => n.toString().padLeft(2, "0");
          String twoDigitMinutes = twoDigits(timeDifference.inMinutes.remainder(60));
          if (state == "Hospital" && !repatriated) {
            statusDescription = 'Hospital for ${twoDigits(timeDifference.inHours)}h ${twoDigitMinutes}m';
          } else if (state == "Jail") {
            statusDescription = 'Jail for ${twoDigits(timeDifference.inHours)}h ${twoDigitMinutes}m';
          }
        }
      }
    }

    HomeWidget.saveWidgetData<String>('country', country);
    HomeWidget.saveWidgetData<String>('status', statusDescription);
    HomeWidget.saveWidgetData<String>('status_color', user.status!.color!);

    // Racing
    String racingStatus = "none";
    String racingString = "";
    if (user.icons?.icon17 != null) {
      racingStatus = "in_progress";
      racingString = user.icons!.icon17!;
    } else if (user.icons?.icon18 != null) {
      racingStatus = "completed";
      racingString = user.icons!.icon18!;
    }
    HomeWidget.saveWidgetData<String>('racing', racingStatus);
    HomeWidget.saveWidgetData<String>('racing_string', racingString);

    // Messages and events
    // Only unseen count
    final messages = user.messages;
    final int unreadMessages = messages is Map ? messages.values.where((m) => m is Map && m['seen'] == 0).length : 0;
    HomeWidget.saveWidgetData<int>('messages', unreadMessages);

    int unreadEvents = user.events?.length ?? 0;
    HomeWidget.saveWidgetData<int>('events', unreadEvents);

    // Energy
    int currentEnergy = user.energy!.current!;
    int maxEnergy = user.energy!.maximum!;
    HomeWidget.saveWidgetData<int>('energy_current', currentEnergy);
    HomeWidget.saveWidgetData<int>('energy_max', maxEnergy);
    HomeWidget.saveWidgetData<String>('energy_text', "$currentEnergy/$maxEnergy");

    // Nerve
    int currentNerve = user.nerve!.current!;
    int maxNerve = user.nerve!.maximum!;
    HomeWidget.saveWidgetData<int>('nerve_current', currentNerve);
    HomeWidget.saveWidgetData<int>('nerve_max', maxNerve);
    HomeWidget.saveWidgetData<String>('nerve_text', "$currentNerve/$maxNerve");

    // Happy
    int currentHappy = user.happy!.current!;
    int maxHappy = user.happy!.maximum!;
    HomeWidget.saveWidgetData<int>('happy_current', currentHappy);
    HomeWidget.saveWidgetData<int>('happy_max', maxHappy);
    HomeWidget.saveWidgetData<String>('happy_text', "$currentHappy");

    // Life
    int currentLife = user.life!.current!;
    int maxLife = user.life!.maximum!;
    HomeWidget.saveWidgetData<int>('life_current', currentLife);
    HomeWidget.saveWidgetData<int>('life_max', maxLife);
    HomeWidget.saveWidgetData<String>('life_text', "$currentLife");

    // Chain
    int currentChain = user.chain!.current!;
    int maxChain = nextChainBonus(currentChain);

    HomeWidget.saveWidgetData<int>('chain_current', currentChain);
    HomeWidget.saveWidgetData<int>('chain_max', maxChain);
    HomeWidget.saveWidgetData<String>('chain_text', user.chain!.cooldown! > 0 ? "COOLDOWN" : "$currentChain");

    // Money
    String money = "0";
    int onHand = user.moneyOnhand!;
    if (onHand >= 1000000000000) {
      money = "\$${(onHand / 1000000000000).toStringAsFixed(1)}T";
    } else if (onHand >= 1000000000) {
      money = "\$${(onHand / 1000000000).toStringAsFixed(1)}B";
    } else if (onHand >= 1000000) {
      money = "\$${(onHand / 1000000).toStringAsFixed(1)}M";
    } else if (onHand >= 1000) {
      money = "\$${(onHand / 1000).toStringAsFixed(onHand < 10000 ? 1 : 0)}K";
    } else {
      money = "\$$onHand";
    }
    HomeWidget.saveWidgetData<String>('money', money);

    // Last Updated
    String restoredTimeFormat = await BackgroundPrefs().getDefaultTimeFormat();
    TimeFormatSetting timePrefs = restoredTimeFormat == '24' ? TimeFormatSetting.h24 : TimeFormatSetting.h12;
    DateFormat formatter;
    switch (timePrefs) {
      case TimeFormatSetting.h24:
        formatter = DateFormat('HH:mm');
        break;
      case TimeFormatSetting.h12:
        formatter = DateFormat('hh:mm a');
        break;
    }

    bool timeZoneIsLocal = (await BackgroundPrefs().getDefaultTimeZone()) != 'torn';
    HomeWidget.saveWidgetData<String>(
        'last_updated',
        "${formatter.format(timeZoneIsLocal ? DateTime.now() : DateTime.now().toUtc())} "
            "${timeZoneIsLocal ? 'LT' : 'TCT'}");

    // COOLDOWNS HELPER FUNCTIONS
    String timeFormatted(DateTime timeEnd) {
      var timeDifference = timeEnd.difference(DateTime.now());
      String twoDigits(int n) => n.toString().padLeft(2, "0");
      String twoDigitMinutes = twoDigits(timeDifference.inMinutes.remainder(60));
      String diff = '';
      if (timeDifference.inMinutes < 1) {
        diff = ', in a few seconds';
      } else if (timeDifference.inMinutes >= 1 && timeDifference.inHours < 24) {
        diff = ', in ${twoDigits(timeDifference.inHours)}h ${twoDigitMinutes}m';
      } else {
        var dayWeek = TimeFormatter(
          inputTime: timeEnd,
          timeFormatSetting: TimeFormatSetting.h24,
          timeZoneSetting: TimeZoneSetting.localTime,
        ).formatDayWeek;
        diff = ' $dayWeek, in '
            '${twoDigits(timeDifference.inHours)}h ${twoDigitMinutes}m';
      }
      return diff;
    }

    String formattedTime(DateTime dateTime) {
      var formatted = TimeFormatter(
        inputTime: dateTime,
        timeFormatSetting: timePrefs,
        timeZoneSetting: timeZoneIsLocal ? TimeZoneSetting.localTime : TimeZoneSetting.tornTime,
      ).formatHour;
      return "$formatted${timeFormatted(dateTime)}";
    }

    // COOLDOWNS - DRUGS
    int drugLevel = 0;
    String drugString = "Drug cooldown: ";
    if (user.icons!.icon49 != null) {
      drugLevel = 1;
    } else if (user.icons!.icon50 != null) {
      drugLevel = 2;
    } else if (user.icons!.icon51 != null) {
      drugLevel = 3;
    } else if (user.icons!.icon52 != null) {
      drugLevel = 4;
    } else if (user.icons!.icon53 != null) {
      drugLevel = 5;
    }

    var drugEnd = DateTime.now().add(Duration(seconds: user.cooldowns!.drug!));
    var formattedDrugEnd = formattedTime(drugEnd);
    drugString += formattedDrugEnd;

    HomeWidget.saveWidgetData<int>('drug_level', drugLevel);
    HomeWidget.saveWidgetData<String>('drug_string', drugString);

    // COOLDOWNS - MEDICAL
    int medicalLevel = 0;
    String medicalString = "Medical cooldown: ";
    if (user.icons!.icon44 != null) {
      medicalLevel = 1;
    } else if (user.icons!.icon45 != null) {
      medicalLevel = 2;
    } else if (user.icons!.icon46 != null) {
      medicalLevel = 3;
    } else if (user.icons!.icon47 != null) {
      medicalLevel = 4;
    } else if (user.icons!.icon48 != null) {
      medicalLevel = 5;
    }

    var medicalEnd = DateTime.now().add(Duration(seconds: user.cooldowns!.medical!));
    var formattedMedicalEnd = formattedTime(medicalEnd);
    medicalString += formattedMedicalEnd;

    HomeWidget.saveWidgetData<int>('medical_level', medicalLevel);
    HomeWidget.saveWidgetData<String>('medical_string', medicalString);

    // COOLDOWNS - BOOSTER
    int boosterLevel = 0;
    String boosterString = "Booster cooldown: ";
    if (user.icons!.icon39 != null) {
      boosterLevel = 1;
    } else if (user.icons!.icon40 != null) {
      boosterLevel = 2;
    } else if (user.icons!.icon41 != null) {
      boosterLevel = 3;
    } else if (user.icons!.icon42 != null) {
      boosterLevel = 4;
    } else if (user.icons!.icon43 != null) {
      boosterLevel = 5;
    }

    var boosterEnd = DateTime.now().add(Duration(seconds: user.cooldowns!.booster!));
    var formattedBoosterEnd = formattedTime(boosterEnd);
    boosterString += formattedBoosterEnd;

    HomeWidget.saveWidgetData<int>('booster_level', boosterLevel);
    HomeWidget.saveWidgetData<String>('booster_string', boosterString);

    // --- DEBUG: FORCE ALL COOLDOWN ICONS VISIBLE ---
    if (kDebugMode && _debugWidgetCooldowns) {
      drugLevel = 3;
      medicalLevel = 2;
      boosterLevel = 4;
      racingStatus = "in_progress";
      racingString = "Racing - starts in 2:30";
      HomeWidget.saveWidgetData<int>('drug_level', drugLevel);
      HomeWidget.saveWidgetData<int>('medical_level', medicalLevel);
      HomeWidget.saveWidgetData<int>('booster_level', boosterLevel);
      HomeWidget.saveWidgetData<String>('racing', racingStatus);
      HomeWidget.saveWidgetData<String>('racing_string', racingString);
    }
    // --- END DEBUG ---

    final storeValues = appWidgetStoreValues(user, now: DateTime.now().millisecondsSinceEpoch ~/ 1000);
    for (final value in storeValues.entries) {
      HomeWidget.saveWidgetData(value.key, value.value);
    }

    await refreshWidgetLists(apiKey, installed, user);
    if (withStocks) await refreshWidgetStocks(apiKey, user.stocks);

    await _persistWidgetShortcuts(
      playerId: user.playerId,
      factionId: user.faction?.factionId,
      companyId: user.job?.companyId,
    );
  } else {
    // In case of API error
    var error = user as ApiError;
    HomeWidget.saveWidgetData<bool>('main_layout_visibility', false);
    HomeWidget.saveWidgetData<bool>('error_layout_visibility', true);
    HomeWidget.saveWidgetData<String>('error_message', "API error: ${error.errorReason}");
    // Connection and timeout only
    if (error.errorId == 0 || error.errorId == 100) {
      await _reportWidgetFailure(error, trigger);
    }
  }
}

Future<void> _reportWidgetFailure(ApiError error, String trigger) async {
  try {
    final now = DateTime.now().millisecondsSinceEpoch;
    // One report every 6 hours
    if (now - await BackgroundPrefs().getWidgetFailureReported() < const Duration(hours: 6).inMilliseconds) {
      return;
    }
    await BackgroundPrefs().setWidgetFailureReported(now);

    // Background isolates start without Firebase
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    }
    // webview_hcpp key only if main ran
    await FirebaseCrashlytics.instance.recordError(
      "Widget update failed",
      null,
      reason: "errorId ${error.errorId}: ${error.errorReason}",
      information: [
        "trigger: $trigger",
        "pdaErrorDetails: ${error.pdaErrorDetails}",
        "tornErrorDetails: ${error.tornErrorDetails}",
      ],
    );
  } catch (e) {
    log("Widget failure report failed: $e");
  }
}

Future<void> _persistWidgetShortcuts({int? playerId, int? factionId, int? companyId}) async {
  var savedShortcuts = await BackgroundPrefs().getActiveShortcutsList();
  List<Shortcut> shortcuts = <Shortcut>[];
  for (var savedShortRaw in savedShortcuts) {
    shortcuts.add(shortcutFromJson(savedShortRaw));
  }
  HomeWidget.saveWidgetData<int>('shortcuts_number', shortcuts.length);
  for (int i = 0; i < 9; i++) {
    HomeWidget.saveWidgetData<String>('shortcut${i + 1}_name', "");
    HomeWidget.saveWidgetData<String>('shortcut${i + 1}_url', "");
    HomeWidget.saveWidgetData<String>('shortcut${i + 1}_icon', "");
    HomeWidget.saveWidgetData<String>('shortcut${i + 1}_icon_tint', "");
  }
  for (int i = 0; i < shortcuts.length; i++) {
    HomeWidget.saveWidgetData<String>('shortcut${i + 1}_name', shortcuts[i].nickname);
    String url = shortcuts[i].url!;
    if (shortcuts[i].addPlayerId == true && playerId != null) url = url.replaceAll("##P##", playerId.toString());
    if (shortcuts[i].addFactionId == true && factionId != null) url = url.replaceAll("##F##", factionId.toString());
    if (shortcuts[i].addCompanyId == true && companyId != null) url = url.replaceAll("##C##", companyId.toString());
    HomeWidget.saveWidgetData<String>('shortcut${i + 1}_url', url);
    if (Platform.isIOS && (shortcuts[i].iconUrl ?? "").isNotEmpty) {
      try {
        final icon = await rootBundle.load(shortcuts[i].iconUrl!);
        HomeWidget.saveWidgetData<String>('shortcut${i + 1}_icon', base64Encode(icon.buffer.asUint8List()));
        final tint = isFullColorShortcutIcon(shortcuts[i].iconUrl)
            ? "full"
            : shortcuts[i].iconColor?.toARGB32().toRadixString(16) ?? "";
        HomeWidget.saveWidgetData<String>('shortcut${i + 1}_icon_tint', tint);
      } catch (_) {}
    }
  }
}

Future<void> shareSetupWithIosWidget() async {
  OwnProfileBasic user;
  try {
    user = ownProfileBasicFromJson(await BackgroundPrefs().getOwnDetails());
  } catch (e) {
    user = OwnProfileBasic();
  }

  await HomeWidget.saveWidgetData<String>('widget_api_key', user.userApiKey ?? "");
  await _shareTimeSettings();
  await shareRestocksWithIosWidget();
  await _persistWidgetShortcuts(
    playerId: user.playerId,
    factionId: user.faction?.factionId,
    companyId: user.job?.companyId,
  );
}

Future<void> _shareTimeSettings() async {
  await HomeWidget.saveWidgetData<String>('widget_time_format', await BackgroundPrefs().getDefaultTimeFormat());
  await HomeWidget.saveWidgetData<String>('widget_time_zone', await BackgroundPrefs().getDefaultTimeZone());
}

Future<void> refreshIosWidget() async {
  await shareSetupWithIosWidget();
  final installedWidgets = await getInstalledWidgetsInfo();
  if (!installedWidgets.needsUserData) return;
  await HomeWidget.saveWidgetData<bool>('widget_force_fetch', true);
  await updateInstalledWidgets(installedWidgets);
}

Future<void> forgetIosWidgetAccount() async {
  await HomeWidget.saveWidgetData<String>('widget_api_key', "");
  await HomeWidget.saveWidgetData<int>('shortcuts_number', 0);
  await updateInstalledWidgets();
}

Future<bool> _handleLiveActivityBackup(Map<String, dynamic>? inputData) async {
  log("LiveActivity Backup Task triggered!");
  // 1. Get stored backup
  final backupJson = await Prefs().getLiveActivityCurrentTripBackup();
  if (backupJson == null || backupJson.isEmpty) {
    log("LiveActivity Backup: No stored trip found. Aborting.");
    return true;
  }

  try {
    // 2. Parse backup
    final Map<String, dynamic> args = jsonDecode(backupJson);

    // 4. Force "hasArrived" = true
    args['hasArrived'] = true;

    // 5. Send to Native
    // We instantiate Controller directly. It's a GetxController but we don't need DI here.
    final bridge = LiveActivityBridgeController();

    log("LiveActivity Backup: Sending FORCED ARRIVAL update to native layer.");
    await bridge.startActivity(arguments: args);

    // 6. Clear backup
    await Prefs().setLiveActivityCurrentTripBackup(null);
  } catch (e) {
    log("LiveActivity Backup Error: $e");
  }

  return true;
}
