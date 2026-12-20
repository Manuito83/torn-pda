import 'package:torn_pda/utils/live_activities/racing_live_activity_parser.dart';
import 'package:torn_pda/widgets/profile/shortcut_paged_grid.dart';
import 'package:torn_pda/widgets/profile/shortcut_icon_picker.dart';
// Dart imports:
import 'dart:async';
import 'dart:developer';
import 'dart:io';

// Flutter imports:
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:android_intent_plus/android_intent.dart';
// Package imports:
import 'package:bot_toast/bot_toast.dart';
import 'package:expandable/expandable.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_speed_dial/flutter_speed_dial.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:showcaseview/showcaseview.dart';
import 'package:timeline_tile/timeline_tile.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:torn_pda/drawer.dart';
import 'package:torn_pda/main.dart';
import 'package:torn_pda/models/api_v2/torn_v2.swagger.dart';
// Project imports:
import 'package:torn_pda/models/chaining/chain_model.dart';
import 'package:torn_pda/models/chat/chat_faction_headlines.dart';
import 'package:torn_pda/models/drawer_section.dart';
import 'package:torn_pda/models/chaining/ranked_wars_model.dart';
import 'package:torn_pda/models/education_model.dart';
import 'package:torn_pda/models/faction/faction_headlines.dart';
import 'package:torn_pda/models/profile/external/torn_stats_chart.dart';
import 'package:torn_pda/models/profile/own_profile_misc.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart';
import 'package:torn_pda/models/profile/shortcuts_model.dart';
import 'package:torn_pda/models/profile/user_v2_selections/property_v2_model.dart';
import 'package:torn_pda/pages/profile/profile_options_page.dart';
import 'package:torn_pda/pages/profile/shortcuts_page.dart';
import 'package:torn_pda/providers/api/api_utils.dart';
import 'package:torn_pda/providers/basket_ready_controller.dart';
import 'package:torn_pda/providers/profile_api_calls_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/shortcuts_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/user_controller.dart';
import 'package:torn_pda/utils/user_helper.dart';
import 'package:torn_pda/providers/war_controller.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/utils/alarm_kit_service_ios.dart';
import 'package:torn_pda/utils/html_parser.dart';
import 'package:torn_pda/utils/notification.dart';
import 'package:torn_pda/utils/number_formatter.dart';
import 'package:torn_pda/utils/profile/events_timeline_fixes.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/time_formatter.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';
import 'package:torn_pda/widgets/profile/arrival_button.dart';
import 'package:torn_pda/widgets/profile/basket_ready_icon.dart';
import 'package:torn_pda/widgets/profile/bazaar_status.dart';
import 'package:torn_pda/widgets/profile/disregard_crime_dialog.dart';
import 'package:torn_pda/widgets/profile/event_icons.dart';
import 'package:torn_pda/widgets/profile/faction_ticker_card.dart';
import 'package:torn_pda/widgets/profile/foreign_stock_button.dart';
import 'package:torn_pda/widgets/profile/headlines_clock.dart';
import 'package:torn_pda/widgets/profile/jobpoints_dialog.dart';
import 'package:torn_pda/widgets/profile/market_status.dart';
import 'package:torn_pda/widgets/profile/oc_v2_widget.dart';
import 'package:torn_pda/widgets/profile/ranked_war_mini.dart';
import 'package:torn_pda/widgets/profile/stats_chart.dart';
import 'package:torn_pda/widgets/profile/status_icons_wrap.dart';
import 'package:torn_pda/widgets/profile/urgent_headlines_strip.dart';
import 'package:torn_pda/widgets/revive/midnightx_revive_button.dart';
import 'package:torn_pda/widgets/revive/nuke_revive_button.dart';
import 'package:torn_pda/widgets/revive/uhc_revive_button.dart';
import 'package:torn_pda/widgets/revive/wolverines_revive_button.dart';
import 'package:torn_pda/widgets/revive/wtf_revive_button.dart';
import 'package:torn_pda/widgets/revive/combat_ready_revive_button.dart';
import 'package:torn_pda/widgets/revive/asclepius_revive_button.dart';
import 'package:torn_pda/widgets/tct_clock.dart';
import 'package:torn_pda/widgets/travel/travel_return_widget.dart';
import 'package:torn_pda/widgets/pda_browser_icon.dart';
import 'package:torn_pda/widgets/webviews/webview_stackview.dart';

enum ProfileNotification {
  travel,
  energy,
  nerve,
  life,
  hospital,
  jail,
  drugs,
  medical,
  education,
  virus,
  booster,
  rankedWar,
  raceStart,
}

enum NotificationType { notification, alarm, timer }

/// DEBUG: schedules profile notifications
/// Hot restart + setup alarm
bool debugQuickProfileAlerts = true;
int debugQuickProfileLeadSeconds = 5;

extension ProfileNotificationExtension on ProfileNotification {
  String? get string {
    switch (this) {
      case ProfileNotification.travel:
        return 'travel';
      case ProfileNotification.energy:
        return 'energy';
      case ProfileNotification.nerve:
        return 'nerve';
      case ProfileNotification.life:
        return 'life';
      case ProfileNotification.drugs:
        return 'drugs';
      case ProfileNotification.medical:
        return 'medical';
      case ProfileNotification.booster:
        return 'booster';
      case ProfileNotification.virus:
        return 'virus';
      default:
        return null;
    }
  }
}

class ProfilePage extends StatefulWidget {
  final Function(DrawerSection) callBackSection;
  final Function disableTravelSection;

  const ProfilePage({required this.callBackSection, required this.disableTravelSection});

  @override
  ProfilePageState createState() => ProfilePageState();
}

class ProfilePageState extends State<ProfilePage> with WidgetsBindingObserver {
  // API state in ProfileApiCallsController, exposed getters are here
  final ProfileApiCallsController _profileApi = Get.find<ProfileApiCallsController>();
  late final BasketReadyController _basketReady;
  Future? get _apiFetched => _profileApi.apiFetched;
  bool get _apiGoodData => _profileApi.apiGoodData;
  ApiError? get _apiError => _profileApi.apiError;
  OwnProfileExtended? get _user => _profileApi.user;
  List<Event> get _events => _profileApi.events;
  DateTime get _serverTime => _profileApi.serverTime;

  late Stream _browserHasClosed;
  late StreamSubscription _browserHasClosedSubscription;

  SettingsProvider? _settingsProvider;
  ThemeProvider? _themeProvider;
  late ShortcutsProvider _shortcutsProv;
  late WebViewProvider _webViewProvider;
  final UserController _u = Get.find<UserController>();
  final WarController _w = Get.find<WarController>();

  late int _travelNotificationAhead;
  late int _travelAlarmAhead;
  late int _travelTimerAhead;

  late DateTime _travelArrivalTime;
  DateTime? _energyNotificationTime;
  DateTime? _nerveNotificationTime;
  DateTime? _lifeNotificationTime;
  DateTime? _drugsNotificationTime;
  DateTime? _medicalNotificationTime;
  DateTime? _educationNotificationTime;
  DateTime? _virusNotificationTime;
  DateTime? _boosterNotificationTime;
  late DateTime _hospitalReleaseTime;
  late DateTime _jailReleaseTime;
  late DateTime _rankedWarTime;
  late DateTime _raceStartTime;

  late int _hospitalNotificationAhead;
  late int _hospitalTimerAhead;
  late int _hospitalAlarmAhead;
  late int _jailNotificationAhead;
  late int _jailTimerAhead;
  late int _jailAlarmAhead;
  late int _rankedWarNotificationAhead;
  late int _rankedWarTimerAhead;
  late int _rankedWarAlarmAhead;
  late int _raceStartNotificationAhead;
  late int _raceStartTimerAhead;
  late int _raceStartAlarmAhead;

  bool _travelNotificationsPending = false;
  bool _energyNotificationsPending = false;
  bool _nerveNotificationsPending = false;
  bool _lifeNotificationsPending = false;
  bool _drugsNotificationsPending = false;
  bool _medicalNotificationsPending = false;
  bool _educationNotificationsPending = false;
  bool _virusNotificationsPending = false;
  bool _boosterNotificationsPending = false;
  bool _hospitalNotificationsPending = false;
  bool _jailNotificationsPending = false;
  bool _rankedWarNotificationsPending = false;
  bool _raceStartNotificationsPending = false;

  final Set<String> _activeAlarmKitIdsIos = <String>{};
  bool _isAlarmKitAvailableIos = false;

  NotificationType _travelNotificationType = NotificationType.notification;
  NotificationType _energyNotificationType = NotificationType.notification;
  NotificationType _nerveNotificationType = NotificationType.notification;
  NotificationType _lifeNotificationType = NotificationType.notification;
  NotificationType _drugsNotificationType = NotificationType.notification;
  NotificationType _medicalNotificationType = NotificationType.notification;
  NotificationType _educationNotificationType = NotificationType.notification;
  NotificationType _virusNotificationType = NotificationType.notification;
  NotificationType _boosterNotificationType = NotificationType.notification;
  NotificationType _hospitalNotificationType = NotificationType.notification;
  NotificationType _jailNotificationType = NotificationType.notification;
  NotificationType _rankedWarNotificationType = NotificationType.notification;
  NotificationType _raceStartNotificationType = NotificationType.notification;

  int? _customEnergyTrigger;
  int? _customNerveTrigger;

  bool _customEnergyMaxOverride = false;
  bool _customNerveMaxOverride = false;

  IconData? _travelNotificationIcon;
  IconData? _energyNotificationIcon;
  IconData? _nerveNotificationIcon;
  IconData? _lifeNotificationIcon;
  IconData? _drugsNotificationIcon;
  IconData? _medicalNotificationIcon;
  IconData? _educationNotificationIcon;
  IconData? _virusNotificationIcon;
  IconData? _boosterNotificationIcon;
  IconData? _hospitalNotificationIcon;
  IconData? _jailNotificationIcon;
  IconData? _rankedWarNotificationIcon;
  IconData? _raceStartNotificationIcon;

  late bool _alarmSound;
  late bool _alarmVibration;

  bool get _miscApiFetchedOnce => _profileApi.miscApiFetchedOnce;
  OwnProfileMisc? get _miscModel => _profileApi.miscModel;
  TornEducationModel? get _tornEducationModel => _profileApi.tornEducationModel;
  UserItemMarketResponse? get _marketItemsV2 => _profileApi.marketItemsV2;
  UserVirus? get _virusModel => _profileApi.virusModel;

  var _rentedProperties = 0;
  Widget _rentedPropertiesWidget = const SizedBox.shrink();
  DateTime? _rentedPropertiesLastChecked;
  bool? _previousShowAllRentedOutProperties;

  // ######## //
  /// OC V2 ///
  // ######## //
  UserOrganizedCrimeResponse? get _oc2Model => _profileApi.oc2Model;

  // ######## //
  /// OC V1 ///
  // ######## //
  // We will first try to get the full crimes if we have AA access, in which case
  // we consider it as Complex. Otherwise, with events, it will be Simple.
  DateTime get _ocTime => _profileApi.ocTime;
  // Simple OC
  bool get _ocSimpleExists => _profileApi.ocSimpleExists;
  String get _ocSimpleStringFinal => _profileApi.ocSimpleStringFinal;
  bool get _ocSimpleReady => _profileApi.ocSimpleReady;
  // Complex OC
  String get _ocFinalStringLong => _profileApi.ocFinalStringLong;
  String get _ocFinalStringShort => _profileApi.ocFinalStringShort;
  int get _ocComplexPeopleNotReady => _profileApi.ocComplexPeopleNotReady;
  bool get _ocComplexReady => _profileApi.ocComplexReady;
  // ## END OC ## //

  bool _warnAboutChains = false;
  bool _showHeaderWallet = false;
  bool _showHeaderIcons = false;
  bool _showShortcutEditIcon = true;
  bool _dedicatedTravelCard = false;
  bool _hideProfileFab = false;

  ChainModel get _chainModel => _profileApi.chainModel;

  final _eventsExpController = ExpandableController();
  final _messagesExpController = ExpandableController();
  final _basicInfoExpController = ExpandableController();
  final _networthExpController = ExpandableController();

  int? _messagesShowNumber = 25;
  int? _eventsShowNumber = 25;

  final _showOne = GlobalKey();

  final _originalSectionOrder = [
    "Shortcuts",
    "Status",
    "Travel",
    "Bars",
    "Cooldowns",
    "Faction ticker",
    "Events",
    "Messages",
    "Basic Info",
    "Misc",
    "Networth",
  ];
  List<String>? _userSectionOrder = <String>[];

  var _sharedEffStrength = "";
  var _sharedEffSpeed = "";
  var _sharedEffDexterity = "";
  var _sharedEffDefense = "";
  var _sharedEffTotal = "";
  var _sharedJobPoints = "";

  StatsChartTornStats? get _statsChartModel => _profileApi.statsChartModel;
  bool get _statsChartIsCached => _profileApi.statsChartIsCached;
  String? get _statsChartError => _profileApi.statsChartError;
  Future? get _statsChartDataFetched => _profileApi.statsChartDataFetched;

  RankedWar? get _factionRankedWar => _profileApi.factionRankedWar;
  List<ChatFactionHeadline>? get _factionHeadlines => _profileApi.factionHeadlines;

  int? get _companyAddiction => _profileApi.companyAddiction;

  // Showcases
  final GlobalKey _showcaseProfileBars = GlobalKey();
  final GlobalKey _showcaseProfileClock = GlobalKey();
  final GlobalKey _showcasePdaBrowserButton = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _retrievePendingNotifications();

    _basketReady = BasketReadyController(
      settings: context.read<SettingsProvider>(),
      visible: () =>
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          (!_webViewProvider.browserShowInForeground || _webViewProvider.webViewSplitActive),
    );

    _profileApi.activate(
      settingsProvider: context.read<SettingsProvider>(),
      webViewProvider: context.read<WebViewProvider>(),
      hooks: ProfileApiPageHooks(
        onStateUpdated: () {
          if (mounted) setState(() {});
        },
        onUserFetched: _onUserFetched,
        onMiscFetched: (misc, forced) => _checkProperties(misc, forced),
        onFetchCycleEnd: _retrievePendingNotifications,
      ),
    );

    _loadPreferences().whenComplete(() {
      _profileApi.startInitialFetch(messagesShowNumber: _messagesShowNumber!, eventsShowNumber: _eventsShowNumber!);
    });

    // Join a stream that will notify when the browser closes (a browser initiated in Profile or elsewhere)
    // So that we can 1) refresh the API, 2) start the API timer again
    _browserHasClosed = context.read<WebViewProvider>().browserHasClosedStream.stream;
    _browserHasClosedSubscription = _browserHasClosed.listen((event) {
      log("Browser has closed in Profile, resuming API calls!");
      _profileApi.resetApiTimer(initCall: true, trigger: "browser-closed");
    });

    routeWithDrawer = true;
    routeName = "profile`";
  }

  void _onUserFetched(OwnProfileExtended user) {
    // If max values have decreased or were never initialized
    final maxEnergy = user.energy?.maximum;
    if (maxEnergy != null && (_customEnergyTrigger! > maxEnergy || _customEnergyTrigger == 0)) {
      _customEnergyTrigger = maxEnergy;
      Prefs().setEnergyNotificationValue(_customEnergyTrigger!);
    }
    final maxNerve = user.nerve?.maximum;
    if (maxNerve != null && (_customNerveTrigger! > maxNerve || _customNerveTrigger == 0)) {
      _customNerveTrigger = maxNerve;
      Prefs().setNerveNotificationValue(_customNerveTrigger!);
    }

    _checkIfNotificationsAreCurrent();
  }

  @override
  void dispose() {
    _profileApi.deactivate();
    _basketReady.dispose();
    _browserHasClosedSubscription.cancel();
    WidgetsBinding.instance.removeObserver(this);
    pdaChat().windows.dialOpen.value = false;
    super.dispose();
  }

  @override
  Future<void> didChangeAppLifecycleState(AppLifecycleState state) async {
    if (Platform.isWindows) return;

    if (state == AppLifecycleState.resumed) {
      _profileApi.resetApiTimer(initCall: false, trigger: "lifecycle-resume");
    } else if (state == AppLifecycleState.paused) {
      _profileApi.pauseTicker();
    }
  }

  @override
  Widget build(BuildContext context) {
    _settingsProvider = Provider.of<SettingsProvider>(context);
    _themeProvider = Provider.of<ThemeProvider>(context);
    _shortcutsProv = Provider.of<ShortcutsProvider>(context);
    _webViewProvider = Provider.of<WebViewProvider>(context);

    return ShowCaseWidget(
      builder: (ctx) {
        _launchShowCases(ctx);
        return Scaffold(
          backgroundColor: _themeProvider!.canvas,
          drawer: !_webViewProvider.splitScreenAndBrowserLeft() ? const Drawer() : null,
          appBar: _settingsProvider!.appBarTop ? buildAppBar() : null,
          bottomNavigationBar: !_settingsProvider!.appBarTop
              ? SizedBox(height: AppBar().preferredSize.height, child: buildAppBar())
              : null,
          floatingActionButton: _hideProfileFab ? null : Stack(children: [buildSpeedDial()]),
          body: Container(
            color: _themeProvider!.canvas,
            child: FutureBuilder(
              future: _apiFetched,
              builder: (BuildContext context, AsyncSnapshot<dynamic> snapshot) {
                if (snapshot.connectionState == ConnectionState.done) {
                  if (_apiGoodData) {
                    return RefreshIndicator(
                      onRefresh: () async {
                        _profileApi.resetApiTimer(initCall: true, trigger: "pull-refresh");
                        _profileApi.refreshCompanyAddiction(trigger: "pull-refresh");
                        await Future.delayed(const Duration(seconds: 1));
                      },
                      child: SingleChildScrollView(
                        child: Column(
                          children: <Widget>[
                            if (_showTicker) _urgentStrip(),
                            _guarded('Header', _headerIcons),
                            Column(children: _returnSections()),
                            const SizedBox(height: 70),
                          ],
                        ),
                      ),
                    );
                  } else {
                    return RefreshIndicator(
                      onRefresh: () async {
                        _profileApi.fetchApi(trigger: "pull-refresh-error");
                        await Future.delayed(const Duration(seconds: 1));
                      },
                      child: SingleChildScrollView(
                        // Physics so that page can be refreshed even with no scroll
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            const SizedBox(height: 50),
                            Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: _shortcutsCarrousel()),
                            const SizedBox(height: 50),
                            Text(
                              'OOPS!',
                              style: TextStyle(
                                color: _themeProvider!.getTextColor(Colors.red),
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 20),
                              child: Column(
                                children: [
                                  Text('There was an error: ${_apiError!.errorReason}', textAlign: TextAlign.center),
                                  if (_apiError!.pdaErrorDetails.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 20),
                                      child: Column(
                                        children: [
                                          if (_apiError!.errorId != 9)
                                            Column(
                                              children: [
                                                const Text(
                                                  'Error details:',
                                                  style: TextStyle(fontSize: 12),
                                                  textAlign: TextAlign.center,
                                                ),
                                                const SizedBox(height: 5),
                                                Text(
                                                  _apiError!.pdaErrorDetails,
                                                  style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 10),
                                                  textAlign: TextAlign.center,
                                                ),
                                              ],
                                            ),
                                          if (_apiError!.errorId == 9)
                                            Text(
                                              "The API has been manually disabled by the developers. "
                                              "This normally lasts just a few minutes\n\n"
                                              "Otherwise, you can head to the forums of Discord to see if there "
                                              "is any more information available.",
                                              textAlign: TextAlign.center,
                                              style: TextStyle(color: _themeProvider!.getTextColor(Colors.red)),
                                            ),
                                        ],
                                      ),
                                    ),
                                  const SizedBox(height: 20),
                                  const Text(
                                    'Torn PDA is retrying automatically. '
                                    "If you have good Internet connectivity, it might be an issue with Torn's API.",
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 20),
                                  const Text(
                                    'You can still try to access Torn through shortcuts or the main '
                                    'menu icon below.',
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 50),
                          ],
                        ),
                      ),
                    );
                  }
                } else {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text('Fetching data...'),
                        SizedBox(height: 30),
                        Padding(padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
                      ],
                    ),
                  );
                }
              },
            ),
          ),
        );
      },
    );
  }

  void _launchShowCases(BuildContext ctx) {
    Future.delayed(const Duration(seconds: 1), () async {
      final List showCases = <GlobalKey<State<StatefulWidget>>>[];
      // Show tab bar showcases
      if (!_settingsProvider!.showCases.contains("profile_bars")) {
        _settingsProvider!.addShowCase = "profile_bars";
        showCases.add(_showcaseProfileBars);
      }

      if (!_settingsProvider!.showCases.contains("profile_clock")) {
        _settingsProvider!.addShowCase = "profile_clock";
        showCases.add(_showcaseProfileClock);
      }

      if (!_settingsProvider!.showCases.contains("profile_pdaBrowserButton")) {
        _settingsProvider!.addShowCase = "profile_pdaBrowserButton";
        showCases.add(_showcasePdaBrowserButton);
      }

      if (showCases.isNotEmpty) {
        ShowCaseWidget.of(ctx).startShowCase(showCases as List<GlobalKey<State<StatefulWidget>>>);
      }
    });
  }

  AppBar buildAppBar() {
    return AppBar(
      iconTheme: const IconThemeData(color: Colors.white),
      elevation: _settingsProvider!.appBarTop ? 2 : 0,
      title: Stack(
        children: [
          Column(
            children: [
              if (_user?.name != null && _user!.name!.isNotEmpty)
                Semantics(
                  label: "[${_user!.name}] - Level ${_user!.level ?? '?'}",
                  onTapHint: "Show online status",
                  onLongPressHint: "Copy ID to clipboard",
                  child: GestureDetector(
                    onTap: () {
                      String status;
                      Color backgroundColor;
                      Color textColor = Colors.white;
                      IconData statusIcon;

                      final lastActionTimestamp = _user!.lastAction?.timestamp;
                      if (lastActionTimestamp == null) return;
                      final DateTime lastActionTime = DateTime.fromMillisecondsSinceEpoch(lastActionTimestamp * 1000);

                      final timeFormatter = TimeFormatter(
                        inputTime: lastActionTime,
                        timeFormatSetting: _settingsProvider!.currentTimeFormat,
                        timeZoneSetting: _settingsProvider!.currentTimeZone,
                      );

                      final String formattedTime = timeFormatter.formatHour!;
                      final String detailedTimeDiff = timeFormatter.formatTimeAgo;

                      if (_user!.lastAction!.status == 'Offline') {
                        status = 'Offline for $detailedTimeDiff\n\n($formattedTime)';
                        backgroundColor = Colors.grey[700]!;
                        statusIcon = Icons.remove_circle;
                      } else if (_user!.lastAction!.status == 'Online') {
                        status = 'Online now';
                        backgroundColor = const Color(0xFF2E7D32);
                        statusIcon = Icons.circle;
                      } else {
                        status = 'Idle for $detailedTimeDiff\n\n($formattedTime)';
                        backgroundColor = Colors.orange[600]!;
                        statusIcon = Icons.adjust;
                      }

                      BotToast.showCustomText(
                        duration: const Duration(seconds: 4),
                        onlyOne: true,
                        toastBuilder: (cancelFunc) => Material(
                          type: MaterialType.transparency,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                            margin: const EdgeInsets.symmetric(horizontal: 20),
                            decoration: BoxDecoration(
                              color: backgroundColor,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                const BoxShadow(
                                  color: Color.fromRGBO(0, 0, 0, 0.3),
                                  blurRadius: 8,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: GestureDetector(
                              onTap: cancelFunc,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _user!.lastAction!.status == 'Online'
                                      ? Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(color: Colors.white, width: 2),
                                          ),
                                          child: Icon(statusIcon, color: textColor, size: 16),
                                        )
                                      : Icon(statusIcon, color: textColor, size: 20),
                                  const SizedBox(width: 12),
                                  Flexible(
                                    child: Text(
                                      status,
                                      style: TextStyle(
                                        fontSize: 15,
                                        color: textColor,
                                        fontWeight: FontWeight.w500,
                                        height: 1.3,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    onLongPress: () {
                      Clipboard.setData(ClipboardData(text: _user!.playerId.toString()));
                      BotToast.showCustomText(
                        duration: const Duration(seconds: 3),
                        onlyOne: true,
                        toastBuilder: (cancelFunc) => Material(
                          type: MaterialType.transparency,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                            margin: const EdgeInsets.symmetric(horizontal: 20),
                            decoration: BoxDecoration(
                              color: Colors.indigo[600],
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                const BoxShadow(
                                  color: Color.fromRGBO(0, 0, 0, 0.3),
                                  blurRadius: 8,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: GestureDetector(
                              onTap: cancelFunc,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.content_copy, color: Colors.white, size: 20),
                                  const SizedBox(width: 12),
                                  Text(
                                    "ID ${_user!.playerId} copied!",
                                    style: const TextStyle(
                                      fontSize: 15,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ExcludeSemantics(
                          child: FittedBox(
                            fit: BoxFit.fitWidth,
                            child: Row(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(right: 5),
                                  child: Text(_user!.name!, style: const TextStyle(color: Colors.white)),
                                ),
                                if (_user!.lastAction?.status == "Offline")
                                  const Icon(Icons.remove_circle, size: 14, color: Colors.grey)
                                else if (_user!.lastAction?.status != null)
                                  _user!.lastAction!.status == "Idle"
                                      ? const Icon(Icons.adjust, size: 14, color: Colors.orange)
                                      : Icon(Icons.circle, size: 14, color: Colors.green[400]),
                              ],
                            ),
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: "Open your profile",
                          onTapHint: "Open profile page in the browser",
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              _launchBrowser(
                                url: "https://www.torn.com/profiles.php?XID=${_user!.playerId}",
                                shortTap: true,
                              );
                            },
                            child: ExcludeSemantics(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      "[${_user!.playerId ?? '?'}] - Level ${_user!.level ?? '?'}",
                                      style: const TextStyle(fontSize: 10, color: Colors.white),
                                    ),
                                    const Padding(
                                      padding: EdgeInsets.only(left: 4),
                                      child: Icon(Icons.open_in_new, size: 10, color: Colors.white70),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                const Text("Profile", style: TextStyle(color: Colors.white)),
            ],
          ),
        ],
      ),
      leadingWidth: _webViewProvider.appCanOpenBrowser ? 88 : 50,
      leading: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () {
              final ScaffoldState? scaffoldState = context.findRootAncestorStateOfType();
              if (scaffoldState != null) {
                if (_webViewProvider.splitScreenAndBrowserLeft()) {
                  scaffoldState.openEndDrawer();
                } else {
                  scaffoldState.openDrawer();
                }
              }
            },
          ),
          if (_webViewProvider.appCanOpenBrowser)
            Showcase(
              key: _showcasePdaBrowserButton,
              title: 'Direct Torn access!',
              description:
                  '\nUse this PDA button in any section to quickly access Torn.\n\n'
                  'By using this icon, you will immediately resume your Torn browser experience, exactly as you '
                  'left it, with no new tabs reloading.\n\n'
                  'Make sure to visit the Settings and Tips section to learn how you can also configure '
                  'your taps (quick or long) to launch the browser in windowed or full screen modes!',
              showArrow: false,
              disableMovingAnimation: true,
              textColor: _themeProvider!.mainText,
              tooltipBackgroundColor: _themeProvider!.secondBackground,
              descTextStyle: const TextStyle(fontSize: 13),
              tooltipPadding: const EdgeInsets.all(20),
              child: const PdaBrowserIcon(),
            )
          else
            Container(),
        ],
      ),
      actions: <Widget>[
        if (_apiGoodData)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Showcase(
              key: _showcaseProfileClock,
              title: 'There is a lot to explore!',
              description:
                  '\nAlmost anything in Torn PDA can be interacted with!\n\n'
                  "Try for yourself, and don't forget to visit the Tips section for more "
                  'information!',
              showArrow: false,
              disableMovingAnimation: true,
              textColor: _themeProvider!.mainText,
              tooltipBackgroundColor: _themeProvider!.secondBackground,
              descTextStyle: const TextStyle(fontSize: 13),
              tooltipPadding: const EdgeInsets.all(20),
              child: TctClock(
                color: Colors.white,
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
            ),
          )
        else
          const SizedBox.shrink(),
        IconButton(
          icon: Icon(Icons.settings, color: _themeProvider!.buttonText),
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                settings: const RouteSettings(name: 'profile_options'),
                builder: (context) => ProfileOptionsPage(
                  callBackTimings: _callBackFromNotificationOptions,
                  user: _user,
                  apiValid: _apiGoodData && _user?.energy?.maximum != null && _user?.nerve?.maximum != null,
                  statsData: _statsChartModel,
                ),
              ),
            );

            final warnChains = await Prefs().getWarnAboutChains();
            final headerWallet = await Prefs().getShowHeaderWallet();
            final headerIcons = await Prefs().getShowHeaderIcons();
            final showShortcutEditIcon = await Prefs().getShowShortcutEditIcon();
            final dedTravel = await Prefs().getDedicatedTravelCard();
            final disableTravel = await Prefs().getDisableTravelSection();
            final hideProfileFab = await Prefs().getHideProfileFab();
            final expandEvents = await Prefs().getExpandEvents();
            final eventsNumber = await Prefs().getEventsShowNumber();
            final expandMessages = await Prefs().getExpandMessages();
            final messagesNumber = await Prefs().getMessagesShowNumber();
            final expandBasicInfo = await Prefs().getExpandBasicInfo();
            final expandNetworth = await Prefs().getExpandNetworth();
            final sectionList = await Prefs().getProfileSectionOrder();
            final showAllProperties = _settingsProvider!.showAllRentedOutProperties;

            widget.disableTravelSection(disableTravel);

            // Check if showAllRentedOutProperties changed and update properties if needed
            if (_previousShowAllRentedOutProperties != null &&
                _previousShowAllRentedOutProperties != showAllProperties &&
                _miscModel != null) {
              await _fetchAndUpdateProperties(_miscModel!);
            }
            _previousShowAllRentedOutProperties = showAllProperties;

            if (!mounted) return;
            setState(() {
              _warnAboutChains = warnChains;
              _showHeaderWallet = headerWallet;
              _showHeaderIcons = headerIcons;
              _showShortcutEditIcon = showShortcutEditIcon;
              _dedicatedTravelCard = dedTravel;
              _hideProfileFab = hideProfileFab;
              _eventsExpController.expanded = expandEvents;
              _messagesShowNumber = messagesNumber;
              _eventsShowNumber = eventsNumber;
              _messagesExpController.expanded = expandMessages;
              _basicInfoExpController.expanded = expandBasicInfo;
              _networthExpController.expanded = expandNetworth;
              _userSectionOrder = sectionList;
            });

            _profileApi.setShowNumbers(messagesNumber, eventsNumber);

            // If we reactivated faction crimes, they might take up to a minute
            // to appear unless we call them directly
            if (_settingsProvider!.oCrimesEnabled) {
              if (_settingsProvider!.playerInOCv2) {
                _profileApi.getFactionCrimesV2(trigger: "options-return");
              } else {
                _profileApi.getFactionCrimesV1(trigger: "options-return");
              }
            }

            if (_settingsProvider!.tornStatsChartDateTime == 0) {
              _profileApi.getStatsChart(trigger: "options-return");
            }
          },
        ),
      ],
    );
  }

  Padding _headerIcons() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 15, 20, 10),
      child: Column(
        children: <Widget>[
          if (_showHeaderWallet)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [_cashWallet(dense: true)]),
            ),
          if (_showHeaderIcons)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: _user!.icons == null
                  ? _unavailable('Icons')
                  : StatusIconsWrap(user: _user, openBrowser: _launchBrowser, settingsProvider: _settingsProvider),
            ),
        ],
      ),
    );
  }

  Widget _unavailable(String what) =>
      Text('$what unavailable', style: const TextStyle(fontSize: 12, color: Colors.orange));

  Widget _unavailableCard(String name) => Card(
    child: Padding(
      padding: const EdgeInsets.all(15),
      child: Row(children: [_unavailable(name)]),
    ),
  );

  Widget _guarded(String name, Widget Function() build) {
    try {
      return build();
    } catch (e, trace) {
      _profileApi.reportBrokenSection(name, e, trace);
      return Padding(padding: const EdgeInsets.fromLTRB(20, 5, 20, 5), child: _unavailableCard(name));
    }
  }

  Widget _paddedSection(String name, Widget Function() build) =>
      _guarded(name, () => Padding(padding: const EdgeInsets.fromLTRB(20, 5, 20, 5), child: build()));

  Widget _shortcutsCarrousel() {
    void openShortcutsEditor() {
      Navigator.of(context).push(
        MaterialPageRoute(
          settings: const RouteSettings(name: 'shortcuts'),
          builder: (BuildContext context) => ShortcutsPage(),
        ),
      );
    }

    // Returns Main individual tile
    Widget shortcutTile(Shortcut thisShortcut) {
      Widget tile;
      if (_shortcutsProv.shortcutTile == "both") {
        tile = Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 18,
                child: Image.asset(
                  thisShortcut.iconUrl!,
                  width: 16,
                  color: isFullColorShortcutIcon(thisShortcut.iconUrl)
                      ? null
                      : (thisShortcut.iconColor ?? _themeProvider!.mainText),
                ),
              ),
              const SizedBox(height: 3),
              Flexible(
                child: Container(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: SizedBox(
                      width: 55,
                      child: Text(
                        thisShortcut.nickname!.toUpperCase(),
                        style: const TextStyle(fontSize: 9),
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.fade,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      } else if (_shortcutsProv.shortcutTile == "icon") {
        tile = SizedBox(
          height: 18,
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Image.asset(
              thisShortcut.iconUrl!,
              width: 16,
              color: isFullColorShortcutIcon(thisShortcut.iconUrl)
                  ? null
                  : (thisShortcut.iconColor ?? _themeProvider!.mainText),
            ),
          ),
        );
      } else {
        // Only text
        tile = Padding(
          padding: const EdgeInsets.all(2),
          child: SizedBox(
            width: 55,
            child: Center(
              child: Container(
                child: Text(
                  thisShortcut.nickname!.toUpperCase(),
                  style: const TextStyle(fontSize: 9),
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.fade,
                ),
              ),
            ),
          ),
        );
      }

      return InkWell(
        onLongPress: () {
          String? url = thisShortcut.url;
          if (thisShortcut.addPlayerId != null) {
            // Avoid null objects coming before the introduction of this replacement (v2.9.4)
            if (thisShortcut.addPlayerId!) {
              url = url!.replaceAll("##P##", UserHelper.playerId.toString());
            }
            if (thisShortcut.addFactionId!) {
              url = url!.replaceAll("##F##", UserHelper.factionId.toString());
            }
            if (thisShortcut.addCompanyId!) {
              url = url!.replaceAll("##C##", UserHelper.companyId.toString());
            }
          }

          _launchBrowser(url: url, shortTap: false);
        },
        onTap: () async {
          String? url = thisShortcut.url;
          if (thisShortcut.addPlayerId != null) {
            // Avoid null objects coming before the introduction of this replacement (v2.9.4)
            if (thisShortcut.addPlayerId!) {
              url = url!.replaceAll("##P##", UserHelper.playerId.toString());
            }
            if (thisShortcut.addFactionId!) {
              url = url!.replaceAll("##F##", UserHelper.factionId.toString());
            }
            if (thisShortcut.addCompanyId!) {
              url = url!.replaceAll("##C##", UserHelper.companyId.toString());
            }
          }

          _launchBrowser(url: url, shortTap: true);
        },
        child: Card(
          shape: RoundedRectangleBorder(
            side: BorderSide(color: thisShortcut.color!, width: 1.5),
            borderRadius: BorderRadius.circular(4.0),
          ),
          elevation: 2,
          child: tile,
        ),
      );
    }

    Widget editShortcutTile({double? width, double? height}) {
      final bool iconOnly = _shortcutsProv.shortcutTile == "icon";

      final card = Padding(
        padding: const EdgeInsets.all(8),
        child: SizedBox(
          width: iconOnly ? 32 : 55,
          child: Center(child: Icon(Icons.switch_access_shortcut_outlined, size: 18, color: _themeProvider!.mainText)),
        ),
      );

      final button = InkWell(onTap: openShortcutsEditor, borderRadius: BorderRadius.circular(4.0), child: card);

      final semantics = Semantics(
        label: 'Open shortcuts menu',
        button: true,
        child: ExcludeSemantics(child: button),
      );

      if (width != null || height != null) {
        return SizedBox(width: width, height: height, child: semantics);
      }

      return semantics;
    }

    // Main menu, returns either slidable list, wrap (grid), or paged grid carousel
    Widget shortcutMenu() {
      if (_shortcutsProv.shortcutMenu == "carousel") {
        return ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: _shortcutsProv.activeShortcuts.length + (_showShortcutEditIcon ? 1 : 0),
          itemBuilder: (context, index) {
            final bool isEditOption = _showShortcutEditIcon && index == _shortcutsProv.activeShortcuts.length;
            if (isEditOption) {
              return editShortcutTile();
            }
            final thisShortcut = _shortcutsProv.activeShortcuts[index];
            return Semantics(
              label: "Shortcut to ${thisShortcut.name}",
              child: ExcludeSemantics(child: shortcutTile(thisShortcut)),
            );
          },
        );
      } else if (_shortcutsProv.shortcutMenu == "gridcarousel") {
        return ShortcutPagedGrid(
          shortcuts: _shortcutsProv.activeShortcuts,
          showEditIcon: _showShortcutEditIcon,
          shortcutTile: _shortcutsProv.shortcutTile,
          shortcutTileBuilder: (s) => shortcutTile(s),
          editTileBuilder: ({required width, required height}) => editShortcutTile(width: width, height: height),
        );
      } else {
        final wrapItems = <Widget>[];
        for (final thisShortcut in _shortcutsProv.activeShortcuts) {
          double h = 60;
          double w = 70;
          if (_shortcutsProv.shortcutMenu == "grid") {
            if (_shortcutsProv.shortcutTile == "icon") {
              h = 40;
              w = 40;
            }
            if (_shortcutsProv.shortcutTile == "text") {
              h = 40;
              w = 70;
            }
          }
          wrapItems.add(
            Semantics(
              label: "Shortcut to ${thisShortcut.name}",
              child: SizedBox(
                height: h,
                width: w,
                child: ExcludeSemantics(child: shortcutTile(thisShortcut)),
              ),
            ),
          );
        }
        if (_showShortcutEditIcon) {
          double h = 60;
          double w = 70;
          if (_shortcutsProv.shortcutMenu == "grid") {
            if (_shortcutsProv.shortcutTile == "icon") {
              h = 40;
              w = 40;
            }
            if (_shortcutsProv.shortcutTile == "text") {
              h = 40;
              w = 70;
            }
          }
          wrapItems.add(editShortcutTile(width: w, height: h));
        }
        return Wrap(alignment: WrapAlignment.center, children: wrapItems);
      }
    }

    Widget emptyShortcutsState() {
      final Color messageColor = _themeProvider!.getTextColor(Colors.orange[900]);

      final description = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'No shortcuts configured, add some!',
            style: TextStyle(color: messageColor, fontStyle: FontStyle.italic, fontSize: 13),
          ),
          Text(
            _showShortcutEditIcon ? 'Tap the icon to configure' : 'Use the profile options to configure them',
            style: TextStyle(color: messageColor, fontStyle: FontStyle.italic, fontSize: 10),
          ),
        ],
      );

      if (!_showShortcutEditIcon) {
        return Center(child: description);
      }

      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          description,
          const SizedBox(width: 6),
          Semantics(
            label: 'Open shortcuts menu',
            button: true,
            child: ExcludeSemantics(
              child: IconButton(
                icon: const Icon(Icons.switch_access_shortcut_outlined),
                color: messageColor,
                onPressed: openShortcutsEditor,
              ),
            ),
          ),
        ],
      );
    }

    // Grid carousel and grid manage their own height; carousel needs a fixed SizedBox
    final bool needsFixedHeight = _shortcutsProv.shortcutMenu == "carousel";
    return SizedBox(
      height: needsFixedHeight ? (_shortcutsProv.shortcutTile == 'both' ? 60 : 40) : null,
      child: _shortcutsProv.activeShortcuts.isEmpty ? emptyShortcutsState() : shortcutMenu(),
    );
  }

  Card _playerStatus() {
    // Revive buttons fetch it again if null
    final reviveUser = _user!.hasSharedFields ? _user : null;

    Widget descriptionWidget() {
      if (_user!.status?.state == 'Okay') {
        return const SizedBox.shrink();
      } else {
        String? descriptionText = _user!.status?.description ?? '';
        final details = _user!.status?.details ?? '';

        // Is there a detailed description? Add it.
        if (details != '') {
          descriptionText += '- $details';
        }

        // Causing player ID (jailed of hospitalized the user)
        final RegExp expHtml = RegExp("<[^>]*>");
        final matches = expHtml.allMatches(descriptionText).map((m) => m[0]);
        String? causingId = '';
        if (matches.isNotEmpty) {
          final RegExp expId = RegExp("(?!XID=)([0-9])+");
          final id = expId.allMatches(details).map((m) => m[0]);
          causingId = id.firstOrNull ?? '';
        }

        // If there is a player causing it, add a span to click and go to the
        // profile, otherwise return just the description text
        Widget detailsWidget;
        if (details != '') {
          if (causingId != '') {
            detailsWidget = GestureDetector(
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: HtmlParser.fix(descriptionText),
                      style: TextStyle(color: _themeProvider!.mainText),
                    ),
                    TextSpan(
                      text: ' (',
                      style: TextStyle(color: _themeProvider!.mainText),
                    ),
                    const TextSpan(
                      text: 'profile',
                      style: TextStyle(color: Colors.blue),
                    ),
                    TextSpan(
                      text: ')',
                      style: TextStyle(color: _themeProvider!.mainText),
                    ),
                  ],
                ),
              ),
              onTap: () {
                _launchBrowser(
                  url:
                      'https://www.torn.com/profiles.php?'
                      'XID=$causingId',
                  shortTap: true,
                );
              },
              onLongPress: () {
                _launchBrowser(
                  url:
                      'https://www.torn.com/profiles.php?'
                      'XID=$causingId',
                  shortTap: false,
                );
              },
            );
          } else {
            detailsWidget = Text(descriptionText);
          }

          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: <Widget>[
                const SizedBox(width: 60, child: Text('Details: ')),
                Flexible(child: detailsWidget),
              ],
            ),
          );
        } else {
          return const SizedBox.shrink();
        }
      }
    }

    bool repatriated = false;

    Color? stateColor;
    if (_user!.status?.color == 'red') {
      stateColor = _themeProvider!.getTextColor(Colors.red);
      if ((_user!.travel?.timeLeft ?? 0) > 0) {
        repatriated = true;
      }
    } else if (_user!.status?.color == 'green') {
      stateColor = Colors.green;
    } else if (_user!.status?.color == 'blue') {
      stateColor = Colors.blue;
    }

    Widget stateBall({bool forceBlue = false}) {
      return Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Container(
          width: 13,
          height: 13,
          decoration: BoxDecoration(
            color: forceBlue ? Colors.blue : stateColor,
            shape: BoxShape.circle,
            border: Border.all(),
          ),
        ),
      );
    }

    bool warInFuture = false;
    if (_factionRankedWar != null) {
      final int ts = DateTime.now().millisecondsSinceEpoch;
      warInFuture = _factionRankedWar!.war!.start! * 1000 > ts;
    }

    return Card(
      child: Stack(
        children: [
          // Shadow layer
          if (_settingsProvider!.colorCodedStatusCard)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: _user!.status?.color == 'green'
                          ? Colors.green
                          : _user!.status?.color == "red"
                          ? Colors.red
                          : _user!.status?.color == null
                          ? Colors.transparent
                          : Colors.blue,
                      blurRadius: 4.0,
                      spreadRadius: 0.5,
                    ),
                  ],
                ),
              ),
            ),

          Container(
            decoration: BoxDecoration(
              color: _themeProvider!.cardColor,
              borderRadius: BorderRadius.circular(_settingsProvider!.colorCodedStatusCard ? 5 : 0),
            ),
            //color: _themeProvider!.cardColor!,
            child: Padding(
              padding: const EdgeInsets.all(15.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 15),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('STATUS', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        if (_factionRankedWar != null && _settingsProvider!.rankedWarsInProfile)
                          Row(
                            children: [
                              GestureDetector(
                                onLongPress: () => _launchBrowser(
                                  url: 'https://www.torn.com/factions.php?step=your#/war/rank',
                                  shortTap: false,
                                ),
                                onTap: () {
                                  _launchBrowser(
                                    url: 'https://www.torn.com/factions.php?step=your#/war/rank',
                                    shortTap: true,
                                  );
                                },
                                child: RankedWarMini(
                                  rankedWar: _factionRankedWar,
                                  playerFactionName: _user!.faction?.factionName,
                                  playerFactionTag: _user!.faction?.factionTag ?? '',
                                ),
                              ),
                              if (warInFuture)
                                Row(
                                  children: [
                                    const SizedBox(width: 10),
                                    _notificationIcon(ProfileNotification.rankedWar),
                                  ],
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Column(
                      children: <Widget>[
                        if (!repatriated)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Row(
                                  children: [
                                    const SizedBox(width: 60, child: Text('Status: ')),
                                    Text(_user!.status?.state ?? 'Unavailable'),
                                    stateBall(),
                                  ],
                                ),
                                if (_user!.status?.color == 'red' && _user!.status?.state == "Hospital")
                                  _notificationIcon(ProfileNotification.hospital),
                                if (_user!.status?.color == 'red' && _user!.status?.state == "Jail")
                                  _notificationIcon(ProfileNotification.jail),
                              ],
                            ),
                          )
                        else
                          // Traveling while in hospital (repatriation)
                          Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    Row(
                                      children: [
                                        const SizedBox(width: 60, child: Text('Status: ')),
                                        Text(_user!.status?.state ?? 'Unavailable'),
                                        stateBall(),
                                      ],
                                    ),
                                    if (_user!.status?.color == 'red' && _user!.status?.state == "Hospital")
                                      _notificationIcon(ProfileNotification.hospital),
                                    if (_user!.status?.color == 'red' && _user!.status?.state == "Jail")
                                      _notificationIcon(ProfileNotification.jail),
                                  ],
                                ),
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Row(
                                    children: [
                                      const SizedBox(width: 60),
                                      const Text("Travel (repatriated)"),
                                      stateBall(forceBlue: true),
                                    ],
                                  ),
                                  _notificationIcon(ProfileNotification.travel),
                                ],
                              ),
                              if (!_dedicatedTravelCard) _travelWidget(repatriated: true),
                            ],
                          ),
                        BazaarStatusCard(
                          // Careful, in this card we mixed sync with async items, so the miscModel can still be null
                          bazaarModel: _miscModel?.bazaar,
                          launchBrowser: _launchBrowser,
                        ),
                        if (_marketItemsV2?.itemmarket != null && _marketItemsV2!.itemmarket.isNotEmpty)
                          MarketStatusCard(marketModel: _marketItemsV2!, launchBrowser: _launchBrowser),
                        if (!_dedicatedTravelCard) _travelWidget(),
                        descriptionWidget(),
                        if (_user!.status?.state == 'Hospital' && _w.nukeReviveActive)
                          Padding(
                            padding: const EdgeInsets.only(left: 13, top: 10),
                            child: NukeReviveButton(
                              themeProvider: _themeProvider,
                              user: reviveUser,
                              webViewProvider: _webViewProvider,
                              settingsProvider: _settingsProvider,
                            ),
                          ),
                        if (_user!.status?.state == 'Hospital' && _w.uhcReviveActive)
                          Padding(
                            padding: const EdgeInsets.only(left: 13, top: 10),
                            child: UhcReviveButton(
                              themeProvider: _themeProvider,
                              user: reviveUser,
                              webViewProvider: _webViewProvider,
                              settingsProvider: _settingsProvider,
                            ),
                          ),
                        /*
                        if (_user!.status!.state == 'Hospital' && _w.helaReviveActive)
                          Padding(
                            padding: const EdgeInsets.only(left: 13, top: 10),
                            child: HelaReviveButton(
                              themeProvider: _themeProvider,
                              user: _user,
                              webViewProvider: _webViewProvider,
                              settingsProvider: _settingsProvider,
                            ),
                          ),
                        */
                        if (_user!.status?.state == 'Hospital' && _w.wtfReviveActive)
                          Padding(
                            padding: const EdgeInsets.only(left: 13, top: 10),
                            child: WtfReviveButton(
                              themeProvider: _themeProvider,
                              user: reviveUser,
                              webViewProvider: _webViewProvider,
                              settingsProvider: _settingsProvider,
                            ),
                          ),
                        if (_user!.status?.state == 'Hospital' && _w.midnightXReviveActive)
                          Padding(
                            padding: const EdgeInsets.only(left: 13, top: 10),
                            child: MidnightXReviveButton(
                              themeProvider: _themeProvider,
                              user: reviveUser,
                              webViewProvider: _webViewProvider,
                              settingsProvider: _settingsProvider,
                            ),
                          ),
                        if (_user!.status?.state == 'Hospital' && _w.wolverinesReviveActive)
                          Padding(
                            padding: const EdgeInsets.only(left: 13, top: 10),
                            child: WolverinesReviveButton(
                              themeProvider: _themeProvider,
                              user: reviveUser,
                              webViewProvider: _webViewProvider,
                              settingsProvider: _settingsProvider,
                            ),
                          ),
                        if (_user!.status?.state == 'Hospital' && _w.combatReadyReviveActive)
                          Padding(
                            padding: const EdgeInsets.only(left: 13, top: 10),
                            child: CombatReadyReviveButton(
                              themeProvider: _themeProvider,
                              user: reviveUser,
                              webViewProvider: _webViewProvider,
                              settingsProvider: _settingsProvider,
                            ),
                          ),
                        if (_user!.status?.state == 'Hospital' && _w.asclepiusReviveActive)
                          Padding(
                            padding: const EdgeInsets.only(left: 13, top: 10),
                            child: AsclepiusReviveButton(
                              themeProvider: _themeProvider,
                              user: reviveUser,
                              webViewProvider: _webViewProvider,
                              settingsProvider: _settingsProvider,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  double _getTravelPercentage(int totalSeconds) {
    final double percentage = 1 - (_user!.travel!.timeLeft! / totalSeconds);
    if (percentage > 1) {
      return 1;
    } else if (percentage < 0) {
      return 0;
    } else {
      return percentage;
    }
  }

  Widget _travelWidget({bool repatriated = false}) {
    if (_user!.status?.state == 'Traveling' || repatriated) {
      if (_user!.travel?.departed == null || _user!.travel?.timestamp == null || _user!.travel?.timeLeft == null) {
        return Row(children: [_unavailable('Travel data')]);
      }

      final startTime = _user!.travel!.departed!;
      final endTime = _user!.travel!.timestamp!;
      final totalTravelTimeSeconds = endTime - startTime;

      final dateTimeArrival = DateTime.fromMillisecondsSinceEpoch(_user!.travel!.timestamp! * 1000);
      final timeDifference = dateTimeArrival.difference(DateTime.now());
      String twoDigits(int n) => n.toString().padLeft(2, "0");
      final String twoDigitMinutes = twoDigits(timeDifference.inMinutes.remainder(60));
      final String diff = '${twoDigits(timeDifference.inHours)}h ${twoDigitMinutes}m';

      final formattedTime = TimeFormatter(
        inputTime: dateTimeArrival,
        timeFormatSetting: _settingsProvider!.currentTimeFormat,
        timeZoneSetting: _settingsProvider!.currentTimeZone,
      ).formatHourWithDaysElapsed();

      final double percentage = _getTravelPercentage(totalTravelTimeSeconds);
      final String ballAssetLocation = _flagBallAsset();

      bool isChristmasPeriod() {
        final now = DateTime.now();
        final christmasStart = DateTime(now.year, 12, 19);
        final christmasEnd = DateTime(now.year, 12, 31, 23, 59, 59);
        return now.isAfter(christmasStart) && now.isBefore(christmasEnd);
      }

      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onLongPress: () => _launchBrowser(url: 'https://www.torn.com', shortTap: false),
                      onTap: () {
                        _launchBrowser(url: 'https://www.torn.com', shortTap: true);
                      },
                      child: LinearPercentIndicator(
                        padding: const EdgeInsets.all(0),
                        barRadius: const Radius.circular(10),
                        isRTL: _user!.travel!.destination == "Torn" ? true : false,
                        center: Text(
                          diff,
                          style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                        ),
                        widgetIndicator: Padding(
                          padding: _user!.travel!.destination == "Torn"
                              ? const EdgeInsets.only(top: 7, left: 15)
                              : const EdgeInsets.only(top: 7, right: 15),
                          child: Opacity(
                            // Make icon transparent when about to pass over text
                            opacity: percentage < 0.2 || percentage > 0.7 ? 1 : 0.3,
                            child: _user!.travel!.destination == "Torn"
                                ? isChristmasPeriod()
                                      ? Transform(
                                          alignment: Alignment.center,
                                          transform: Matrix4.identity()..scaleByDouble(-1.0, 1.0, -1.0, 1.0),
                                          child: FaIcon(FontAwesomeIcons.sleigh, color: Colors.blue[900], size: 22),
                                        )
                                      : Image.asset('images/icons/plane_left.png', color: Colors.blue[900], height: 22)
                                : isChristmasPeriod()
                                ? FaIcon(FontAwesomeIcons.sleigh, color: Colors.blue[900], size: 22)
                                : Image.asset('images/icons/plane_right.png', color: Colors.blue[900], height: 22),
                          ),
                        ),
                        animateFromLastPercent: true,
                        animation: true,
                        width: 180,
                        lineHeight: 18,
                        progressColor: Colors.blue[200],
                        backgroundColor: Colors.grey,
                        percent: percentage,
                      ),
                    ),
                    if (ballAssetLocation.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 15),
                        child: Image.asset(ballAssetLocation, height: 22),
                      ),
                  ],
                ),
                if (!_dedicatedTravelCard) _notificationIcon(ProfileNotification.travel),
              ],
            ),
            const SizedBox(height: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: <Widget>[
                    Flexible(child: Text('Arriving in ${_user!.travel!.destination ?? '?'} at $formattedTime')),
                  ],
                ),
                if (_user!.travel!.destination != null)
                  TravelReturnWidget(
                    destination: _user!.travel!.destination,
                    settingsProvider: _settingsProvider,
                    dateTimeArrival: dateTimeArrival,
                    departed: _user!.travel!.departed,
                    timestamp: _user!.travel!.timestamp,
                  ),
              ],
            ),
          ],
        ),
      );
    } else {
      return const SizedBox.shrink();
    }
  }

  Card _travelCard() {
    Widget header;
    bool repatriated = false;
    if (_user!.status?.state == "Traveling") {
      header = _travelWidget();
    } else if (_user!.status?.state == "Hospital" && (_user!.travel?.timeLeft ?? 0) > 0) {
      header = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 55),
            child: Text("REPATRIATED", style: TextStyle(fontSize: 11, color: _themeProvider!.getTextColor(Colors.red))),
          ),
          _travelWidget(repatriated: true),
        ],
      );
      repatriated = true;
    } else if (_user!.status?.state == "Abroad") {
      header = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  elevation: 2,
                  backgroundColor: _themeProvider!.cardColor,
                  side: const BorderSide(width: 2.0, color: Colors.blueGrey),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      _flagImage(),
                      const SizedBox(width: 6),
                      Column(
                        children: [
                          Text("VISIT", style: TextStyle(fontSize: 8, color: _themeProvider!.mainText)),
                          Text(
                            _user!.travel?.destination?.toUpperCase() ?? '?',
                            style: TextStyle(fontSize: 8, color: _themeProvider!.mainText),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                onLongPress: () {
                  _launchBrowser(url: 'https://www.torn.com', shortTap: false);
                },
                onPressed: () async {
                  const url = 'https://www.torn.com';
                  _launchBrowser(url: url, shortTap: true);
                },
              ),
              const SizedBox(width: 20),
              ForeignStockButton(
                settingsProv: _settingsProvider,
                launchBrowser: _launchBrowser,
                updateCallback: _updateCallback,
              ),
              if (_settingsProvider!.basketReadyIconEnabledRemoteConfig)
                BasketReadyIcon(controller: _basketReady, profile: _user, launchBrowser: _launchBrowser),
            ],
          ),
          if (_user!.travel?.destination == null)
            _unavailable('Travel data')
          else
            TravelReturnWidget(
              destination: _user!.travel!.destination,
              settingsProvider: _settingsProvider,
              dateTimeArrival: DateTime.now(),
              departed: _user!.travel!.departed,
              timestamp: _user!.travel!.timestamp,
            ),
        ],
      );
    } else {
      Widget ocStatus = const SizedBox.shrink();
      if ((_ocFinalStringShort.isNotEmpty || _ocSimpleExists) && _ocTime.difference(DateTime.now()).inHours < 10) {
        if (!_ocSimpleExists) {
          ocStatus = Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(_ocFinalStringShort, style: TextStyle(color: Colors.orange[700], fontSize: 12)),
          );
        } else if (_ocSimpleExists) {
          ocStatus = Row(
            children: [
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(_ocSimpleStringFinal, style: TextStyle(color: Colors.orange[700], fontSize: 12)),
                ),
              ),
              GestureDetector(
                child: Icon(MdiIcons.closeCircleOutline, size: 16, color: Colors.orange[800]),
                onTap: () {
                  showDialog(
                    useRootNavigator: false,
                    context: context,
                    barrierDismissible: true,
                    builder: (BuildContext context) {
                      return DisregardCrimeDialog(disregardCallback: _disregardCrimeCallback);
                    },
                  );
                },
              ),
            ],
          );
        }
      }

      header = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  elevation: 2,
                  backgroundColor: _themeProvider!.cardColor,
                  side: const BorderSide(width: 2.0, color: Colors.blueGrey),
                ),
                child: Row(
                  children: [
                    Icon(MdiIcons.airport, size: 22, color: _themeProvider!.mainText),
                    const SizedBox(width: 6),
                    Semantics(
                      label: "Open Travel Agency",
                      child: Column(
                        children: [
                          ExcludeSemantics(
                            child: Text("TRAVEL", style: TextStyle(fontSize: 8, color: _themeProvider!.mainText)),
                          ),
                          ExcludeSemantics(
                            child: Text("AGENCY", style: TextStyle(fontSize: 8, color: _themeProvider!.mainText)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                onLongPress: () {
                  _launchBrowser(url: 'https://www.torn.com/travelagency.php', shortTap: false);
                },
                onPressed: () async {
                  const url = 'https://www.torn.com/travelagency.php';
                  _launchBrowser(url: url, shortTap: true);
                },
              ),
              const SizedBox(width: 20),
              ForeignStockButton(
                settingsProv: _settingsProvider,
                launchBrowser: _launchBrowser,
                updateCallback: _updateCallback,
              ),
              if (_settingsProvider!.basketReadyIconEnabledRemoteConfig)
                BasketReadyIcon(controller: _basketReady, profile: _user, launchBrowser: _launchBrowser),
            ],
          ),
          ocStatus,
        ],
      );
    }

    Widget? alertsButton;
    if (Platform.isAndroid) {
      alertsButton = Row(
        children: [
          RawMaterialButton(
            onPressed: null,
            constraints: const BoxConstraints.expand(width: 32, height: 32),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: _travelNotificationsPending ? Colors.green : Colors.blueGrey, width: 2),
              borderRadius: BorderRadius.circular(50),
            ),
            child: _notificationIcon(
              ProfileNotification.travel,
              size: 20,
              forcedTravelIcon: NotificationType.notification,
            ),
          ),
          const SizedBox(width: 10),
          RawMaterialButton(
            onPressed: null,
            constraints: const BoxConstraints.expand(width: 32, height: 32),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              side: const BorderSide(color: Colors.blueGrey, width: 2),
              borderRadius: BorderRadius.circular(50),
            ),
            child: _notificationIcon(ProfileNotification.travel, size: 20, forcedTravelIcon: NotificationType.alarm),
          ),
          const SizedBox(width: 10),
          RawMaterialButton(
            onPressed: null,
            constraints: const BoxConstraints.expand(width: 32, height: 32),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              side: const BorderSide(color: Colors.blueGrey, width: 2),
              borderRadius: BorderRadius.circular(50),
            ),
            child: _notificationIcon(ProfileNotification.travel, size: 20, forcedTravelIcon: NotificationType.timer),
          ),
        ],
      );
    } else if (Platform.isIOS) {
      if (_isAlarmKitAvailableIos) {
        final descriptor = AlarmKitServiceIos.profileDescriptor(ProfileNotification.travel.string ?? '');
        final logicalAlarmId = descriptor.alarmId;
        alertsButton = Row(
          children: [
            RawMaterialButton(
              onPressed: null,
              constraints: const BoxConstraints.expand(width: 32, height: 32),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                side: BorderSide(color: _travelNotificationsPending ? Colors.green : Colors.blueGrey, width: 2),
                borderRadius: BorderRadius.circular(50),
              ),
              child: _notificationIcon(
                ProfileNotification.travel,
                size: 20,
                forcedTravelIcon: NotificationType.notification,
              ),
            ),
            const SizedBox(width: 10),
            RawMaterialButton(
              onPressed: null,
              constraints: const BoxConstraints.expand(width: 32, height: 32),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                side: BorderSide(
                  color: _activeAlarmKitIdsIos.contains(logicalAlarmId) ? Colors.green : Colors.blueGrey,
                  width: 2,
                ),
                borderRadius: BorderRadius.circular(50),
              ),
              child: _notificationIcon(ProfileNotification.travel, size: 20, forcedTravelIcon: NotificationType.alarm),
            ),
          ],
        );
      } else {
        // AlarmKit not available: show only the notification icon
        alertsButton = RawMaterialButton(
          onPressed: null,
          constraints: const BoxConstraints.expand(width: 32, height: 32),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: _travelNotificationsPending ? Colors.green : Colors.blueGrey, width: 2),
            borderRadius: BorderRadius.circular(50),
          ),
          child: _notificationIcon(
            ProfileNotification.travel,
            size: 20,
            forcedTravelIcon: NotificationType.notification,
          ),
        );
      }
    } else {
      alertsButton = const SizedBox.shrink();
    }

    Widget buttonsRow;
    if (_user!.status?.state == "Traveling" || repatriated) {
      if ((_user!.travel?.timeLeft ?? 181) > 180) {
        buttonsRow = Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Row(
            children: [
              ForeignStockButton(
                settingsProv: _settingsProvider,
                launchBrowser: _launchBrowser,
                updateCallback: _updateCallback,
              ),
              if (_settingsProvider!.basketReadyIconEnabledRemoteConfig)
                BasketReadyIcon(controller: _basketReady, profile: _user, launchBrowser: _launchBrowser),
              const SizedBox(width: 20),
              alertsButton,
            ],
          ),
        );
      } else {
        buttonsRow = Padding(
          padding: const EdgeInsets.only(top: 14),
          child: ArrivalButton(
            themeProvider: _themeProvider,
            user: _user,
            settingsProv: _settingsProvider,
            launchBrowser: _launchBrowser,
            updateCallback: _updateCallback,
          ),
        );
      }
    } else {
      buttonsRow = const SizedBox.shrink();
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 15),
              child: Semantics(
                label: "Travel Card",
                child: const ExcludeSemantics(
                  child: Text('TRAVEL', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
            header,
            buttonsRow,
          ],
        ),
      ),
    );
  }

  Card _basicBars() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.only(bottom: 15),
              child: Text('BARS', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Column(
                children: <Widget>[
                  if (_warnAboutChains && _chainModel.chain!.current! > 10 && _chainModel.chain!.cooldown == 0)
                    Row(
                      children: [
                        const SizedBox(width: 65),
                        Text(
                          'CHAINING (${_chainModel.chain!.current}/${_chainModel.chain!.max})',
                          style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold, fontSize: 10),
                        ),
                      ],
                    )
                  else
                    const SizedBox.shrink(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Flexible(
                        child: Row(
                          children: <Widget>[
                            const SizedBox(width: 60, child: Text('Energy')),
                            const SizedBox(width: 10),
                            Flexible(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 150),
                                child: GestureDetector(
                                  key: _showOne,
                                  onLongPress: () {
                                    _launchBrowser(url: 'https://www.torn.com/gym.php', shortTap: false);
                                  },
                                  onTap: () async {
                                    _launchBrowser(url: 'https://www.torn.com/gym.php', shortTap: true);
                                  },
                                  child: Showcase(
                                    key: _showcaseProfileBars,
                                    title: 'Did you know?',
                                    description:
                                        '\nTap any of the bars to launch a browser '
                                        'straight to the gym, crimes or items sections!',
                                    targetPadding: const EdgeInsets.all(10),
                                    disableMovingAnimation: true,
                                    textColor: _themeProvider!.mainText,
                                    tooltipBackgroundColor: _themeProvider!.secondBackground,
                                    descTextStyle: const TextStyle(fontSize: 13),
                                    tooltipPadding: const EdgeInsets.all(20),
                                    child: LinearPercentIndicator(
                                      padding: const EdgeInsets.all(0),
                                      barRadius: const Radius.circular(10),
                                      lineHeight: 20,
                                      progressColor: Colors.green,
                                      backgroundColor: Colors.grey,
                                      center: FittedBox(
                                        fit: BoxFit.fitWidth,
                                        child: Text(
                                          _barText(_user!.energy?.current, _user!.energy?.maximum),
                                          style: const TextStyle(color: Colors.black),
                                        ),
                                      ),
                                      percent: _barPercent(_user!.energy?.current, _user!.energy?.maximum),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (_warnAboutChains &&
                                _chainModel.chain!.current! > 10 &&
                                _chainModel.chain!.cooldown == 0)
                              Padding(
                                padding: const EdgeInsets.only(left: 5),
                                child: GestureDetector(
                                  onTap: () {
                                    // Open chaining section
                                    widget.callBackSection(DrawerSection.chaining);
                                  },
                                  child: const Icon(MdiIcons.linkVariant, color: Colors.blue, size: 22),
                                ),
                              )
                            else
                              const SizedBox.shrink(),
                          ],
                        ),
                      ),
                      _notificationIcon(ProfileNotification.energy),
                    ],
                  ),
                  _barTime('energy'),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Column(
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const SizedBox(width: 60, child: Text('Nerve')),
                          const SizedBox(width: 10),
                          GestureDetector(
                            onLongPress: () {
                              _launchBrowser(url: 'https://www.torn.com/crimes.php#/step=main', shortTap: false);
                            },
                            onTap: () async {
                              _launchBrowser(url: 'https://www.torn.com/crimes.php#/step=main', shortTap: true);
                            },
                            child: LinearPercentIndicator(
                              padding: const EdgeInsets.all(0),
                              barRadius: const Radius.circular(10),
                              width: 150,
                              lineHeight: 20,
                              progressColor: Colors.redAccent,
                              backgroundColor: Colors.grey,
                              center: FittedBox(
                                fit: BoxFit.fitWidth,
                                child: Text(
                                  _barText(_user!.nerve?.current, _user!.nerve?.maximum),
                                  style: const TextStyle(color: Colors.black),
                                ),
                              ),
                              percent: _barPercent(_user!.nerve?.current, _user!.nerve?.maximum),
                            ),
                          ),
                        ],
                      ),
                      _notificationIcon(ProfileNotification.nerve),
                    ],
                  ),
                  _barTime('nerve'),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const SizedBox(width: 60, child: Text('Happy')),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onLongPress: () {
                          _launchBrowser(url: 'https://www.torn.com/item.php#candy-items', shortTap: false);
                        },
                        onTap: () async {
                          _launchBrowser(url: 'https://www.torn.com/item.php#candy-items', shortTap: true);
                        },
                        child: LinearPercentIndicator(
                          padding: const EdgeInsets.all(0),
                          barRadius: const Radius.circular(10),
                          width: 150,
                          lineHeight: 20,
                          progressColor: Colors.amber,
                          backgroundColor: Colors.grey,
                          center: FittedBox(
                            fit: BoxFit.fitWidth,
                            child: Text(
                              _barText(_user!.happy?.current, _user!.happy?.maximum),
                              style: const TextStyle(color: Colors.black),
                            ),
                          ),
                          percent: _barPercent(_user!.happy?.current, _user!.happy?.maximum),
                        ),
                      ),
                    ],
                  ),
                  _barTime('happy'),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Column(
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          const SizedBox(width: 60, child: Text('Life')),
                          const SizedBox(width: 10),
                          GestureDetector(
                            onLongPress: () {
                              if (_settingsProvider!.lifeBarOption == "ask") {
                                _showLifeBarDialog(context, longPress: true);
                              } else if (_settingsProvider!.lifeBarOption == "inventory") {
                                _launchBrowser(url: 'https://www.torn.com/item.php#medical-items', shortTap: false);
                              } else if (_settingsProvider!.lifeBarOption == "faction") {
                                _launchBrowser(
                                  url: 'https://www.torn.com/factions.php?step=your#/tab=armoury&start=0&sub=medical',
                                  shortTap: false,
                                );
                              }
                            },
                            onTap: () async {
                              if (_settingsProvider!.lifeBarOption == "ask") {
                                _showLifeBarDialog(context);
                              } else if (_settingsProvider!.lifeBarOption == "inventory") {
                                _launchBrowser(url: 'https://www.torn.com/item.php#medical-items', shortTap: true);
                              } else if (_settingsProvider!.lifeBarOption == "faction") {
                                _launchBrowser(
                                  url: 'https://www.torn.com/factions.php?step=your#/tab=armoury&start=0&sub=medical',
                                  shortTap: true,
                                );
                              }
                            },
                            child: LinearPercentIndicator(
                              padding: const EdgeInsets.all(0),
                              barRadius: const Radius.circular(10),
                              width: 150,
                              lineHeight: 20,
                              progressColor: Colors.blue,
                              backgroundColor: Colors.grey,
                              center: FittedBox(
                                fit: BoxFit.fitWidth,
                                child: Text(
                                  _barText(_user!.life?.current, _user!.life?.maximum),
                                  style: const TextStyle(color: Colors.black),
                                ),
                              ),
                              percent: _barPercent(_user!.life?.current, _user!.life?.maximum),
                            ),
                          ),
                          if (_user!.status?.state == "Hospital")
                            const Icon(Icons.local_hospital, size: 20, color: Colors.red)
                          else
                            const SizedBox.shrink(),
                        ],
                      ),
                      _notificationIcon(ProfileNotification.life),
                    ],
                  ),
                  _barTime('life'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _barText(int? current, int? maximum) =>
      current == null && maximum == null ? 'Unavailable' : '${current ?? '?'}/${maximum ?? '?'}';

  double _barPercent(int? current, int? maximum) {
    if (current == null || maximum == null || maximum <= 0) return 0;
    return (current / maximum).clamp(0.0, 1.0);
  }

  Widget _barTime(String type) {
    switch (type) {
      case "energy":
        if ((_user!.energy?.fulltime ?? 0) == 0 || (_user!.energy!.current ?? 0) > (_user!.energy!.maximum ?? 0)) {
          return const SizedBox.shrink();
        } else {
          final time = _serverTime.add(Duration(seconds: _user!.energy!.fulltime!));
          final timeFormatted = TimeFormatter(
            inputTime: time,
            timeFormatSetting: _settingsProvider!.currentTimeFormat,
            timeZoneSetting: _settingsProvider!.currentTimeZone,
          ).formatHourWithDaysElapsed();
          return Padding(
            padding: const EdgeInsets.only(top: 2, left: 12),
            child: Row(children: <Widget>[const SizedBox(width: 65), Text('Full at $timeFormatted')]),
          );
        }
      case "nerve":
        if ((_user!.nerve?.fulltime ?? 0) == 0 || (_user!.nerve!.current ?? 0) > (_user!.nerve!.maximum ?? 0)) {
          return const SizedBox.shrink();
        } else {
          final time = _serverTime.add(Duration(seconds: _user!.nerve!.fulltime!));
          final timeFormatted = TimeFormatter(
            inputTime: time,
            timeFormatSetting: _settingsProvider!.currentTimeFormat,
            timeZoneSetting: _settingsProvider!.currentTimeZone,
          ).formatHourWithDaysElapsed();
          return Padding(
            padding: const EdgeInsets.only(top: 2, left: 12),
            child: Row(children: <Widget>[const SizedBox(width: 65), Text('Full at $timeFormatted')]),
          );
        }
      case "happy":
        if ((_user!.happy?.fulltime ?? 0) == 0 || (_user!.happy!.current ?? 0) > (_user!.happy!.maximum ?? 0)) {
          return const SizedBox.shrink();
        } else {
          final time = _serverTime.add(Duration(seconds: _user!.happy!.fulltime!));
          final timeFormatted = TimeFormatter(
            inputTime: time,
            timeFormatSetting: _settingsProvider!.currentTimeFormat,
            timeZoneSetting: _settingsProvider!.currentTimeZone,
          ).formatHourWithDaysElapsed();
          return Padding(
            padding: const EdgeInsets.only(top: 2, left: 12),
            child: Row(children: <Widget>[const SizedBox(width: 65), Text('Full at $timeFormatted')]),
          );
        }
      case "life":
        if ((_user!.life?.fulltime ?? 0) == 0 || (_user!.life!.current ?? 0) > (_user!.life!.maximum ?? 0)) {
          return const SizedBox.shrink();
        } else {
          final time = _serverTime.add(Duration(seconds: _user!.life!.fulltime!));
          final timeFormatted = TimeFormatter(
            inputTime: time,
            timeFormatSetting: _settingsProvider!.currentTimeFormat,
            timeZoneSetting: _settingsProvider!.currentTimeZone,
          ).formatHourWithDaysElapsed();
          return Padding(
            padding: const EdgeInsets.only(top: 2, left: 12),
            child: Row(children: <Widget>[const SizedBox(width: 65), Text('Full at $timeFormatted')]),
          );
        }
      default:
        return const SizedBox.shrink();
    }
  }

  Future<void> _refreshActiveAlarmKitIds() async {
    if (!Platform.isIOS) return;
    if (!_isAlarmKitAvailableIos) return;
    final ids = await AlarmKitServiceIos.listLogicalIds();

    if (mounted) {
      setState(() {
        _activeAlarmKitIdsIos
          ..clear()
          ..addAll(ids);
      });
    }
  }

  Widget _notificationIcon(
    ProfileNotification profileNotification, {
    double size = 22,
    NotificationType? forcedTravelIcon,
  }) {
    int? secondsToGo = 0;
    bool percentageError = false;
    bool notificationsPending = false;
    late String notificationSetString;
    late String notificationCancelString;
    late String alarmSetString;
    late String alarmCancelString;
    late String timerSetString;
    NotificationType notificationType = NotificationType.notification;
    IconData? notificationIcon;
    final descriptor = AlarmKitServiceIos.profileDescriptor(profileNotification.string ?? '');
    final logicalAlarmId = descriptor.alarmId;
    final bool isIOS = Platform.isIOS;

    String semanticsLabel = "Tap to activate notification";
    if (notificationType == NotificationType.notification) {
      semanticsLabel = "Tap to activate notification";
    } else if (notificationType == NotificationType.alarm) {
      semanticsLabel = "Tap to activate alarm";
    } else if (notificationType == NotificationType.timer) {
      semanticsLabel = "Tap to activate timer";
    }

    switch (profileNotification) {
      case ProfileNotification.travel:
        semanticsLabel += "for travel";
        if (_user!.travel?.timestamp == null) return const SizedBox.shrink();
        _travelArrivalTime = DateTime.fromMillisecondsSinceEpoch(_user!.travel!.timestamp! * 1000);
        final timeDifference = _travelArrivalTime.difference(DateTime.now());
        secondsToGo = timeDifference.inSeconds;
        notificationsPending = _travelNotificationsPending;

        final notificationTime = _travelArrivalTime.add(Duration(seconds: -_travelNotificationAhead));
        final formattedTimeNotification = TimeFormatter(
          inputTime: notificationTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();

        final alarmTime = _travelArrivalTime.add(
          Platform.isIOS ? Duration(seconds: -_travelAlarmAhead) : Duration(minutes: -_travelAlarmAhead),
        );
        final formattedTimeAlarm = TimeFormatter(
          inputTime: alarmTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();

        final timerTime = _travelArrivalTime.add(Duration(seconds: -_travelTimerAhead));
        final formattedTimeTimer = TimeFormatter(
          inputTime: timerTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();

        notificationSetString = 'Travel notification set for $formattedTimeNotification';
        notificationCancelString = 'Travel notification cancelled!';
        alarmSetString = 'Travel alarm set for $formattedTimeAlarm';
        alarmCancelString = 'Travel alarm cancelled!';
        timerSetString = 'Travel timer set for $formattedTimeTimer';

        if (forcedTravelIcon == null) {
          notificationType = _travelNotificationType;
          notificationIcon = _travelNotificationIcon;
        } else {
          notificationType = forcedTravelIcon;
          switch (forcedTravelIcon) {
            case NotificationType.notification:
              notificationIcon = Icons.chat_bubble_outline;
            case NotificationType.alarm:
              notificationIcon = Icons.notifications_none;
            case NotificationType.timer:
              notificationIcon = Icons.timer_outlined;
          }
        }

      case ProfileNotification.energy:
        semanticsLabel += "for energy";
        if (_user!.energy?.isComplete != true) return const SizedBox.shrink();
        if (_user!.energy!.current! < _user!.energy!.maximum!) {
          if (_customEnergyTrigger! < _user!.energy!.maximum!) {
            final energyToGo = _customEnergyTrigger! - _user!.energy!.current!;
            final energyTicksToGo = energyToGo / _user!.energy!.increment!;
            // If there is more than 1 tick to go, we multiply ticks times
            // the interval, and decrease for the current tick consumed
            if (energyTicksToGo > 1) {
              final consumedTick = _user!.energy!.interval! - _user!.energy!.ticktime!;
              secondsToGo = (energyTicksToGo * _user!.energy!.interval! - consumedTick).floor();
            }
            // If we are in the current tick or example in the next one,
            // we just take into consideration the tick time left
            else if (energyTicksToGo > 0 && energyTicksToGo <= 1) {
              secondsToGo = _user!.energy!.ticktime;
            } else {
              // We'll offer the user the option to go with full time
              secondsToGo = _user!.energy!.fulltime;
              percentageError = true;
            }
          } else {
            secondsToGo = _user!.energy!.fulltime;
          }

          _energyNotificationTime = DateTime.now().add(Duration(seconds: secondsToGo!));
          final formattedTime = TimeFormatter(
            inputTime: _energyNotificationTime,
            timeFormatSetting: _settingsProvider!.currentTimeFormat,
            timeZoneSetting: _settingsProvider!.currentTimeZone,
          ).formatHourWithDaysElapsed();

          if (!percentageError) {
            _customEnergyMaxOverride = false;
            Prefs().setEnergyPercentageOverride(false);
            notificationSetString = 'Energy notification set for $formattedTime (E$_customEnergyTrigger)';
            alarmSetString = 'Energy alarm set for $formattedTime (E$_customEnergyTrigger)';
            timerSetString = 'Energy timer set for $formattedTime (E$_customEnergyTrigger)';
          } else {
            _customEnergyMaxOverride = true;
            Prefs().setEnergyPercentageOverride(true);
            notificationSetString =
                'You are already above your chosen value '
                '(E$_customEnergyTrigger), notification set for full energy at $formattedTime';
            alarmSetString =
                'You are already above your chosen value '
                '(E$_customEnergyTrigger), alarm set for full energy at $formattedTime';
            timerSetString =
                'You are already above your chosen value '
                '(E$_customEnergyTrigger), timer set for full energy at $formattedTime';
          }

          notificationCancelString = 'Energy notification cancelled!';
          alarmCancelString = 'Energy alarm cancelled!';
          notificationType = _energyNotificationType;
          notificationIcon = _energyNotificationIcon;
          notificationsPending = _energyNotificationsPending;
        }

      case ProfileNotification.nerve:
        semanticsLabel += "for nerve";
        if (_user!.nerve?.isComplete != true) return const SizedBox.shrink();
        if (_user!.nerve!.current! < _user!.nerve!.maximum!) {
          if (_customNerveTrigger! < _user!.nerve!.maximum!) {
            final nerveToGo = _customNerveTrigger! - _user!.nerve!.current!;
            final nerveTicksToGo = nerveToGo / _user!.nerve!.increment!;
            // If there is more than 1 tick to go, we multiply ticks times
            // the interval, and decrease for the current tick consumed
            if (nerveTicksToGo > 1) {
              final consumedTick = _user!.nerve!.interval! - _user!.nerve!.ticktime!;
              secondsToGo = (nerveTicksToGo * _user!.nerve!.interval! - consumedTick).floor();
            }
            // If we are in the current tick or example in the next one,
            // we just take into consideration the tick time left
            else if (nerveTicksToGo > 0 && nerveTicksToGo <= 1) {
              secondsToGo = _user!.nerve!.ticktime;
            } else {
              // We'll offer the user the option to go with full time
              secondsToGo = _user!.nerve!.fulltime;
              percentageError = true;
            }
          } else {
            secondsToGo = _user!.nerve!.fulltime;
          }

          _nerveNotificationTime = DateTime.now().add(Duration(seconds: secondsToGo!));
          final formattedTime = TimeFormatter(
            inputTime: _nerveNotificationTime,
            timeFormatSetting: _settingsProvider!.currentTimeFormat,
            timeZoneSetting: _settingsProvider!.currentTimeZone,
          ).formatHourWithDaysElapsed();

          if (!percentageError) {
            _customNerveMaxOverride = false;
            Prefs().setNervePercentageOverride(false);
            notificationSetString = 'Nerve notification set for $formattedTime (N$_customNerveTrigger)';
            alarmSetString = 'Nerve alarm set for $formattedTime (N$_customNerveTrigger)';
            timerSetString = 'Nerve timer set for $formattedTime (N$_customNerveTrigger)';
          } else {
            _customNerveMaxOverride = true;
            Prefs().setNervePercentageOverride(true);
            notificationSetString =
                'You are already above your chosen value '
                '(N$_customNerveTrigger), notification set for full nerve at $formattedTime';
            alarmSetString =
                'You are already above your chosen value '
                '(N$_customNerveTrigger), alarm set for full nerve at $formattedTime';
            timerSetString =
                'You are already above your chosen value '
                '(N$_customNerveTrigger), timer set for full nerve at $formattedTime';
          }

          notificationCancelString = 'Nerve notification cancelled!';
          alarmCancelString = 'Nerve alarm cancelled!';
          notificationType = _nerveNotificationType;
          notificationIcon = _nerveNotificationIcon;
          notificationsPending = _nerveNotificationsPending;
        }

      case ProfileNotification.life:
        semanticsLabel += "for life";
        if (_user!.life?.fulltime == null) return const SizedBox.shrink();
        secondsToGo = _user!.life!.fulltime;
        notificationsPending = _lifeNotificationsPending;
        _lifeNotificationTime = DateTime.now().add(Duration(seconds: _user!.life!.fulltime!));
        final formattedTime = TimeFormatter(
          inputTime: _lifeNotificationTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();
        notificationSetString = 'Life notification set for $formattedTime';
        notificationCancelString = 'Life notification cancelled!';
        alarmSetString = 'Life alarm set for $formattedTime';
        alarmCancelString = 'Life alarm cancelled!';
        timerSetString = 'Life timer set for $formattedTime';
        notificationType = _lifeNotificationType;
        notificationIcon = _lifeNotificationIcon;

      case ProfileNotification.drugs:
        semanticsLabel += "for drugs";
        if (_user!.cooldowns?.drug == null) return const SizedBox.shrink();
        secondsToGo = _user!.cooldowns!.drug;
        notificationsPending = _drugsNotificationsPending;
        _drugsNotificationTime = DateTime.now().add(Duration(seconds: _user!.cooldowns!.drug!));
        final formattedTime = TimeFormatter(
          inputTime: _drugsNotificationTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();
        notificationSetString = 'Drugs cooldown notification set for $formattedTime';
        notificationCancelString = 'Drugs cooldown notification cancelled!';
        alarmSetString = 'Drugs cooldown alarm set for $formattedTime';
        alarmCancelString = 'Drugs cooldown alarm cancelled!';
        timerSetString = 'Drugs cooldown timer set for $formattedTime';
        notificationType = _drugsNotificationType;
        notificationIcon = _drugsNotificationIcon;

      case ProfileNotification.medical:
        semanticsLabel += "for medical";
        if (_user!.cooldowns?.medical == null) return const SizedBox.shrink();
        secondsToGo = _user!.cooldowns!.medical;
        notificationsPending = _medicalNotificationsPending;
        _medicalNotificationTime = DateTime.now().add(Duration(seconds: _user!.cooldowns!.medical!));
        final formattedTime = TimeFormatter(
          inputTime: _medicalNotificationTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();
        notificationSetString = 'Medical cooldown notification set for $formattedTime';
        notificationCancelString = 'Medical cooldown notification cancelled!';
        alarmSetString = 'Medical cooldown alarm set for $formattedTime';
        alarmCancelString = 'Medical cooldown alarm cancelled!';
        timerSetString = 'Medical cooldown timer set for $formattedTime';
        notificationType = _medicalNotificationType;
        notificationIcon = _medicalNotificationIcon;

      case ProfileNotification.booster:
        semanticsLabel += "for booster";
        if (_user!.cooldowns?.booster == null) return const SizedBox.shrink();
        secondsToGo = _user!.cooldowns!.booster;
        notificationsPending = _boosterNotificationsPending;
        _boosterNotificationTime = DateTime.now().add(Duration(seconds: _user!.cooldowns!.booster!));
        final formattedTime = TimeFormatter(
          inputTime: _boosterNotificationTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();
        notificationSetString = 'Booster cooldown notification set for $formattedTime';
        notificationCancelString = 'Booster cooldown notification cancelled!';
        alarmSetString = 'Booster cooldown alarm set for $formattedTime';
        alarmCancelString = 'Booster cooldown alarm cancelled!';
        timerSetString = 'Booster cooldown timer set for $formattedTime';
        notificationType = _boosterNotificationType;
        notificationIcon = _boosterNotificationIcon;

      case ProfileNotification.education:
        semanticsLabel += "for education";
        if (_miscModel?.education?.current != null) {
          secondsToGo = _miscModel!.education!.current!.until - (DateTime.now().millisecondsSinceEpoch ~/ 1000);
          _educationNotificationTime = DateTime.fromMillisecondsSinceEpoch(
            _miscModel!.education!.current!.until * 1000,
          );
        } else {
          secondsToGo = 0;
          _educationNotificationTime = DateTime.now();
        }
        notificationsPending = _educationNotificationsPending;
        final formattedTime = TimeFormatter(
          inputTime: _educationNotificationTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();
        notificationSetString = 'Education notification set for $formattedTime';
        notificationCancelString = 'Education notification cancelled!';
        alarmSetString = 'Education alarm set for $formattedTime';
        alarmCancelString = 'Education alarm cancelled!';
        timerSetString = 'Education timer set for $formattedTime';
        notificationType = _educationNotificationType;
        notificationIcon = _educationNotificationIcon ?? Icons.chat_bubble_outline;

      case ProfileNotification.virus:
        semanticsLabel += "for virus";
        if (_virusModel != null) {
          secondsToGo = _virusModel!.until - (DateTime.now().millisecondsSinceEpoch ~/ 1000);
          _virusNotificationTime = DateTime.fromMillisecondsSinceEpoch(_virusModel!.until * 1000);
        } else {
          secondsToGo = 0;
          _virusNotificationTime = DateTime.now();
        }
        notificationsPending = _virusNotificationsPending;
        final formattedTime = TimeFormatter(
          inputTime: _virusNotificationTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();
        notificationSetString = 'Virus notification set for $formattedTime';
        notificationCancelString = 'Virus notification cancelled!';
        alarmSetString = 'Virus alarm set for $formattedTime';
        alarmCancelString = 'Virus alarm cancelled!';
        timerSetString = 'Virus timer set for $formattedTime';
        notificationType = _virusNotificationType;
        notificationIcon = _virusNotificationIcon ?? Icons.chat_bubble_outline;

      case ProfileNotification.hospital:
        semanticsLabel += "for hospital";
        if (_user!.status?.until == null) return const SizedBox.shrink();
        _hospitalReleaseTime = DateTime.fromMillisecondsSinceEpoch(_user!.status!.until! * 1000);
        secondsToGo = _hospitalReleaseTime.difference(DateTime.now()).inSeconds;
        notificationsPending = _hospitalNotificationsPending;

        final notificationTime = _hospitalReleaseTime.add(Duration(seconds: -_hospitalNotificationAhead));
        final formattedTime = TimeFormatter(
          inputTime: notificationTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();

        final alarmTime = _hospitalReleaseTime.add(Duration(seconds: -_hospitalNotificationAhead));
        final formattedTimeAlarm = TimeFormatter(
          inputTime: alarmTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();

        final timerTime = _hospitalReleaseTime.add(Duration(seconds: -_hospitalNotificationAhead));
        final formattedTimeTimer = TimeFormatter(
          inputTime: timerTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();

        notificationSetString = 'Hospital release notification set for $formattedTime';
        notificationCancelString = 'Hospital release notification cancelled!';
        alarmSetString = 'Hospital release alarm set for $formattedTimeAlarm';
        alarmCancelString = 'Hospital release alarm cancelled!';
        timerSetString = 'Hospital release timer set for $formattedTimeTimer';
        notificationType = _hospitalNotificationType;
        notificationIcon = _hospitalNotificationIcon;

      case ProfileNotification.jail:
        semanticsLabel += "for jail";
        if (_user!.status?.until == null) return const SizedBox.shrink();
        _jailReleaseTime = DateTime.fromMillisecondsSinceEpoch(_user!.status!.until! * 1000);
        secondsToGo = _jailReleaseTime.difference(DateTime.now()).inSeconds;
        notificationsPending = _jailNotificationsPending;

        final notificationTime = _jailReleaseTime.add(Duration(seconds: -_jailNotificationAhead));
        final formattedTime = TimeFormatter(
          inputTime: notificationTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();

        final alarmTime = _jailReleaseTime.add(Duration(seconds: -_jailNotificationAhead));
        final formattedTimeAlarm = TimeFormatter(
          inputTime: alarmTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();

        final timerTime = _jailReleaseTime.add(Duration(seconds: -_jailNotificationAhead));
        final formattedTimeTimer = TimeFormatter(
          inputTime: timerTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();

        notificationSetString = 'Jail release notification set for $formattedTime';
        notificationCancelString = 'Jail release notification cancelled!';
        alarmSetString = 'Jail release alarm set for $formattedTimeAlarm';
        alarmCancelString = 'Jail release alarm cancelled!';
        timerSetString = 'Jail release timer set for $formattedTimeTimer';
        notificationType = _jailNotificationType;
        notificationIcon = _jailNotificationIcon;

      case ProfileNotification.rankedWar:
        semanticsLabel += "for war";
        _rankedWarTime = DateTime.fromMillisecondsSinceEpoch(_factionRankedWar!.war!.start! * 1000);
        secondsToGo = _rankedWarTime.difference(DateTime.now()).inSeconds;
        notificationsPending = _rankedWarNotificationsPending;

        final notificationTime = _rankedWarTime.add(Duration(seconds: -_rankedWarNotificationAhead));
        final formattedTime = TimeFormatter(
          inputTime: notificationTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();

        final alarmTime = _rankedWarTime.add(Duration(seconds: -_rankedWarNotificationAhead));
        final formattedTimeAlarm = TimeFormatter(
          inputTime: alarmTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();

        final timerTime = _rankedWarTime.add(Duration(seconds: -_rankedWarNotificationAhead));
        final formattedTimeTimer = TimeFormatter(
          inputTime: timerTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();

        notificationSetString = 'Ranked war notification set for $formattedTime';
        notificationCancelString = 'Ranked war notification cancelled!';
        alarmSetString = 'Ranked war alarm set for $formattedTimeAlarm';
        alarmCancelString = 'Ranked war alarm cancelled!';
        timerSetString = 'Ranked war timer set for $formattedTimeTimer';
        notificationType = _rankedWarNotificationType;
        notificationIcon = _rankedWarNotificationIcon;

      case ProfileNotification.raceStart:
        semanticsLabel += "for race start";
        if (_user?.icons?.icon17 != null) {
          final raceStart = _parseRaceTime(_user!.icons!.icon17!.toString());
          if (raceStart == null) return const SizedBox.shrink();
          _raceStartTime = raceStart;
          secondsToGo = _raceStartTime.difference(DateTime.now()).inSeconds;
        }
        notificationsPending = _raceStartNotificationsPending;

        final notificationTime = _raceStartTime.add(Duration(seconds: -_raceStartNotificationAhead));
        final formattedTime = TimeFormatter(
          inputTime: notificationTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();

        final alarmTime = _raceStartTime.add(Duration(seconds: -_raceStartNotificationAhead));
        final formattedTimeAlarm = TimeFormatter(
          inputTime: alarmTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();

        final timerTime = _raceStartTime.add(Duration(seconds: -_raceStartNotificationAhead));
        final formattedTimeTimer = TimeFormatter(
          inputTime: timerTime,
          timeFormatSetting: _settingsProvider!.currentTimeFormat,
          timeZoneSetting: _settingsProvider!.currentTimeZone,
        ).formatHourWithDaysElapsed();

        notificationSetString = 'Race start notification set for $formattedTime';
        notificationCancelString = 'Race start notification cancelled!';
        alarmSetString = 'Race start alarm set for $formattedTimeAlarm';
        alarmCancelString = 'Race start alarm cancelled!';
        timerSetString = 'Race start timer set for $formattedTimeTimer';
        notificationType = _raceStartNotificationType;
        notificationIcon = _raceStartNotificationIcon;
    }

    if (isIOS && notificationType == NotificationType.timer) {
      notificationType = NotificationType.alarm;
      notificationIcon = Icons.notifications_none;
    }

    if (isIOS && notificationType == NotificationType.alarm) {
      notificationsPending = _activeAlarmKitIdsIos.contains(logicalAlarmId);
    }

    if (secondsToGo == 0 && !percentageError) {
      return const SizedBox.shrink();
    } else {
      Color? thisColor;
      if (notificationsPending && notificationType == NotificationType.notification) {
        thisColor = Colors.green;
      } else if (notificationType == NotificationType.alarm &&
          isIOS &&
          _activeAlarmKitIdsIos.contains(logicalAlarmId)) {
        thisColor = Colors.green;
      } else {
        if (percentageError) {
          thisColor = Colors.red[400]!.withAlpha((0.7 * 255).round());
        } else {
          thisColor = _themeProvider!.mainText;
        }
      }

      return Semantics(
        label: semanticsLabel,
        child: InkWell(
          splashColor: Colors.transparent,
          child: Icon(notificationIcon, size: size, color: thisColor),
          onTap: () async {
            switch (notificationType) {
              case NotificationType.notification:
                if (!notificationsPending) {
                  _scheduleNotification(profileNotification);
                  BotToast.showText(
                    text: notificationSetString,
                    textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                    contentColor: percentageError
                        ? _themeProvider!.getTextColor(Colors.red)
                        : _themeProvider!.getTextColor(Colors.green),
                    duration: const Duration(seconds: 5),
                    contentPadding: const EdgeInsets.all(10),
                  );
                } else if (notificationsPending && notificationType == NotificationType.notification) {
                  _cancelNotifications(profileNotification);
                  BotToast.showText(
                    text: notificationCancelString,
                    textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                    contentColor: _themeProvider!.getTextColor(Colors.orange[800]),
                    duration: const Duration(seconds: 5),
                    contentPadding: const EdgeInsets.all(10),
                  );
                }
                break;
              case NotificationType.alarm:
                if (isIOS && _activeAlarmKitIdsIos.contains(logicalAlarmId)) {
                  await AlarmKitServiceIos.cancelAlarm(logicalAlarmId);
                  await _refreshActiveAlarmKitIds();
                  BotToast.showText(
                    text: alarmCancelString,
                    textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                    contentColor: _themeProvider!.getTextColor(Colors.orange[800]),
                    duration: const Duration(seconds: 5),
                    contentPadding: const EdgeInsets.all(10),
                  );
                } else {
                  await _setAlarm(profileNotification, alarmSetString, percentageError);
                }
                break;

              case NotificationType.timer:
                _setTimer(profileNotification);
                BotToast.showText(
                  text: timerSetString,
                  textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                  contentColor: percentageError
                      ? _themeProvider!.getTextColor(Colors.red)
                      : _themeProvider!.getTextColor(Colors.green),
                  duration: const Duration(seconds: 5),
                  contentPadding: const EdgeInsets.all(10),
                );
                break;
            }
          },
        ),
      );
    }
  }

  Card _coolDowns() {
    bool showEducation = false;
    if (_settingsProvider!.educationBarEnabled && _miscModel?.education?.current != null) {
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      if (_miscModel!.education!.current!.until > now) {
        showEducation = true;
      }
    }

    bool showVirus = false;
    if (_settingsProvider!.virusBarEnabled && _virusModel != null) {
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      if (_virusModel!.until > now) {
        showVirus = true;
      }
    }

    final cooldowns = _user!.cooldowns;
    final cooldownsMissing = [cooldowns?.drug, cooldowns?.medical, cooldowns?.booster].contains(null);

    Widget cooldownItems;
    if ((cooldowns?.drug ?? 0) > 0 ||
        (cooldowns?.booster ?? 0) > 0 ||
        (cooldowns?.medical ?? 0) > 0 ||
        showEducation ||
        showVirus) {
      cooldownItems = Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Column(
          children: <Widget>[
            if ((cooldowns?.drug ?? 0) > 0)
              Column(
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(child: Row(children: [_drugIcon(), const SizedBox(width: 10), _drugCounter()])),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [_notificationIcon(ProfileNotification.drugs)],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              )
            else
              const SizedBox.shrink(),
            if ((cooldowns?.medical ?? 0) > 0)
              Column(
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(child: Row(children: [_medicalIcon(), const SizedBox(width: 10), _medicalCounter()])),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [_notificationIcon(ProfileNotification.medical)],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              )
            else
              const SizedBox.shrink(),
            if ((cooldowns?.booster ?? 0) > 0)
              Column(
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(child: Row(children: [_boosterIcon(), const SizedBox(width: 10), _boosterCounter()])),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [_notificationIcon(ProfileNotification.booster)],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              )
            else
              const SizedBox.shrink(),
            if (showEducation)
              Column(
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Row(children: [_educationIcon(), const SizedBox(width: 10), _educationCounter()]),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [_notificationIcon(ProfileNotification.education)],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              )
            else
              const SizedBox.shrink(),
            if (showVirus)
              Column(
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(child: Row(children: [_virusIcon(), const SizedBox(width: 10), _virusCounter()])),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [_notificationIcon(ProfileNotification.virus)],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              )
            else
              const SizedBox.shrink(),
          ],
        ),
      );
    } else if (cooldownsMissing) {
      cooldownItems = const SizedBox.shrink();
    } else {
      cooldownItems = const Row(
        children: <Widget>[Padding(padding: EdgeInsets.only(left: 10), child: Text("Nothing to report, well done!"))],
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.only(bottom: 15),
              child: Text('COOLDOWNS', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            cooldownItems,
            if (cooldownsMissing)
              Padding(padding: const EdgeInsets.only(left: 8), child: _unavailable('Some cooldowns')),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Image _drugIcon() {
    // 0-10 minutes
    if (_user!.cooldowns!.drug! > 0 && _user!.cooldowns!.drug! < 600) {
      return Image.asset('images/icons/cooldowns/drug1.png', width: 20);
    } // 10-60 minutes
    else if (_user!.cooldowns!.drug! >= 600 && _user!.cooldowns!.drug! < 3600) {
      return Image.asset('images/icons/cooldowns/drug2.png', width: 20);
    } // 1-2 hours
    else if (_user!.cooldowns!.drug! >= 3600 && _user!.cooldowns!.drug! < 7200) {
      return Image.asset('images/icons/cooldowns/drug3.png', width: 20);
    } // 2-5 hours
    else if (_user!.cooldowns!.drug! >= 7200 && _user!.cooldowns!.drug! < 18000) {
      return Image.asset('images/icons/cooldowns/drug4.png', width: 20);
    } // 5+ hours
    else {
      return Image.asset('images/icons/cooldowns/drug5.png', width: 20);
    }
  }

  Widget _medicalIcon() {
    // 0-90 minutes hours
    if (_user!.cooldowns!.medical! > 0 && _user!.cooldowns!.medical! < 5400) {
      return Image.asset('images/icons/cooldowns/medical1.png', width: 20);
    } // 90-180 minutes
    else if (_user!.cooldowns!.medical! >= 5400 && _user!.cooldowns!.medical! < 10800) {
      return Image.asset('images/icons/cooldowns/medical2.png', width: 20);
    } // 180-270 minutes
    else if (_user!.cooldowns!.medical! >= 10800 && _user!.cooldowns!.medical! < 16200) {
      return Image.asset('images/icons/cooldowns/medical3.png', width: 20);
    } // 270-360 minutes
    else if (_user!.cooldowns!.medical! >= 16200 && _user!.cooldowns!.medical! < 21600) {
      return Image.asset('images/icons/cooldowns/medical4.png', width: 20);
    } // 360+ minutes
    else {
      return Image.asset('images/icons/cooldowns/medical5.png', width: 20);
    }
  }

  Image _boosterIcon() {
    // 0-6 hours
    if (_user!.cooldowns!.booster! > 0 && _user!.cooldowns!.booster! < 21600) {
      return Image.asset('images/icons/cooldowns/booster1.png', width: 20);
    } // 6-12 hours
    else if (_user!.cooldowns!.booster! >= 21600 && _user!.cooldowns!.booster! < 43200) {
      return Image.asset('images/icons/cooldowns/booster2.png', width: 20);
    } // 12-18 hours
    else if (_user!.cooldowns!.booster! >= 43200 && _user!.cooldowns!.booster! < 64800) {
      return Image.asset('images/icons/cooldowns/booster3.png', width: 20);
    } // 18-24 hours
    else if (_user!.cooldowns!.booster! >= 64800 && _user!.cooldowns!.booster! < 86400) {
      return Image.asset('images/icons/cooldowns/booster4.png', width: 20);
    } // 24+ hours
    else {
      return Image.asset('images/icons/cooldowns/booster5.png', width: 20);
    }
  }

  Widget _educationIcon() {
    return Icon(MdiIcons.schoolOutline, size: 20, color: _themeProvider!.mainText);
  }

  Widget _virusIcon() {
    return Icon(MdiIcons.bug, size: 20, color: _themeProvider!.mainText);
  }

  Widget _drugCounter() {
    final DateTime timeEnd = _serverTime.add(Duration(seconds: _user!.cooldowns!.drug!));

    final formattedTime = TimeFormatter(
      inputTime: timeEnd,
      timeFormatSetting: _settingsProvider!.currentTimeFormat,
      timeZoneSetting: _settingsProvider!.currentTimeZone,
    ).formatHourWithDaysElapsed();
    final String diff = _timeFormatted(timeEnd, previous: formattedTime);
    return Flexible(
      child: Padding(padding: const EdgeInsets.only(right: 5), child: Text('@ $formattedTime$diff')),
    );
  }

  Widget _medicalCounter() {
    final timeEnd = _serverTime.add(Duration(seconds: _user!.cooldowns!.medical!));
    final formattedTime = TimeFormatter(
      inputTime: timeEnd,
      timeFormatSetting: _settingsProvider!.currentTimeFormat,
      timeZoneSetting: _settingsProvider!.currentTimeZone,
    ).formatHourWithDaysElapsed();
    final String diff = _timeFormatted(timeEnd, previous: formattedTime);
    return Flexible(
      child: Padding(padding: const EdgeInsets.only(right: 5), child: Text('@ $formattedTime$diff')),
    );
  }

  Widget _boosterCounter() {
    final timeEnd = _serverTime.add(Duration(seconds: _user!.cooldowns!.booster!));
    final formattedTime = TimeFormatter(
      inputTime: timeEnd,
      timeFormatSetting: _settingsProvider!.currentTimeFormat,
      timeZoneSetting: _settingsProvider!.currentTimeZone,
    ).formatHourWithDaysElapsed();
    final String diff = _timeFormatted(timeEnd, previous: formattedTime);
    return Flexible(
      child: Padding(padding: const EdgeInsets.only(right: 5), child: Text('@ $formattedTime$diff')),
    );
  }

  Widget _educationCounter() {
    final DateTime timeEnd = DateTime.fromMillisecondsSinceEpoch(_miscModel!.education!.current!.until * 1000);
    final formattedTime = TimeFormatter(
      inputTime: timeEnd,
      timeFormatSetting: _settingsProvider!.currentTimeFormat,
      timeZoneSetting: _settingsProvider!.currentTimeZone,
    ).formatHourWithDaysElapsed();
    final String diff = _timeFormatted(timeEnd, previous: formattedTime);
    return Flexible(
      child: Padding(padding: const EdgeInsets.only(right: 5), child: Text('@ $formattedTime$diff')),
    );
  }

  Widget _virusCounter() {
    final DateTime timeEnd = DateTime.fromMillisecondsSinceEpoch(_virusModel!.until * 1000);
    final formattedTime = TimeFormatter(
      inputTime: timeEnd,
      timeFormatSetting: _settingsProvider!.currentTimeFormat,
      timeZoneSetting: _settingsProvider!.currentTimeZone,
    ).formatHourWithDaysElapsed();
    final String diff = _timeFormatted(timeEnd, previous: formattedTime);
    return Flexible(
      child: Padding(padding: const EdgeInsets.only(right: 5), child: Text('@ $formattedTime$diff')),
    );
  }

  String _timeFormatted(DateTime timeEnd, {required String previous}) {
    final timeDifference = timeEnd.difference(_serverTime);
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    final String twoDigitMinutes = twoDigits(timeDifference.inMinutes.remainder(60));
    String diff = '';
    if (timeDifference.inMinutes < 1) {
      diff = ', in a few seconds';
    } else if (timeDifference.inMinutes >= 1 && timeDifference.inHours < 24) {
      diff = ', in ${twoDigits(timeDifference.inHours)}h ${twoDigitMinutes}m';
    } else {
      final dayWeek = TimeFormatter(
        inputTime: timeEnd,
        timeFormatSetting: _settingsProvider!.currentTimeFormat,
        timeZoneSetting: _settingsProvider!.currentTimeZone,
      ).formatDayWeek;
      if (previous.contains("tomorrow")) {
        diff =
            ', in '
            '${twoDigits(timeDifference.inHours)}h ${twoDigitMinutes}m';
      } else {
        diff =
            ' (${dayWeek!.replaceAll("on ", "")}), in '
            '${twoDigits(timeDifference.inHours)}h ${twoDigitMinutes}m';
      }
    }
    return diff;
  }

  Card _eventsTimeline() {
    int? maxToShow = _eventsShowNumber;

    if (_events.isEmpty) {
      return const Card(
        child: Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.all(15.0),
                  child: Text('EVENTS', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                Padding(padding: EdgeInsets.fromLTRB(25, 5, 20, 20), child: Text("Loading...")),
              ],
            ),
          ],
        ),
      );
    }

    final timeline = <Widget>[];

    final unreadCount = _user!.notifications?.events;

    int loopCount = 1;
    int? maxCount;
    bool showingAllAvailable = false;

    if (_events.length > maxToShow!) {
      maxCount = maxToShow;
    } else {
      maxCount = _events.length;
      maxToShow = _events.length;
      showingAllAvailable = true;
    }

    for (final Event e in _events) {
      if (e.event == null) continue;

      // Determine font weight based on unread status
      final FontWeight fontWeight = (unreadCount ?? 0) >= loopCount ? FontWeight.bold : FontWeight.normal;

      // Adapt text
      e.event = processEventMessage(e.event!);

      // Build the message widget
      // (the events API v1 has got many issues in http links, so we need to correct them manually)
      final Widget messageWidget = buildEventMessageWidget(e.event!, fontWeight, _launchBrowser, _themeProvider!);

      final Widget insideIcon = EventIcons(message: e.event!, themeProvider: _themeProvider);

      IndicatorStyle iconBubble = IndicatorStyle(
        width: 30,
        height: 30,
        drawGap: true,
        indicator: Container(
          decoration: const BoxDecoration(border: Border.fromBorderSide(BorderSide(color: Colors.grey))),
          child: insideIcon,
        ),
      );

      final eventTime = DateTime.fromMillisecondsSinceEpoch(e.timestamp! * 1000);

      final event = TimelineTile(
        isFirst: loopCount == 1,
        isLast: loopCount == maxCount,
        alignment: TimelineAlign.manual,
        indicatorStyle: iconBubble,
        lineXY: 0.25,
        endChild: Container(padding: const EdgeInsets.all(8.0), child: messageWidget),
        startChild: Container(
          padding: const EdgeInsets.only(right: 5.0),
          child: Text(_occurrenceTimeFormatted(eventTime), style: TextStyle(fontSize: 11, fontWeight: fontWeight)),
        ),
      );

      timeline.add(Semantics(container: true, child: event));

      if (loopCount == maxCount) {
        break;
      }
      loopCount++;
    }

    timeline.add(
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Center(
          child: Text(
            showingAllAvailable
                ? "(Showing all $maxToShow events from the last month)"
                : "(Showing last $maxToShow events)",
            style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
          ),
        ),
      ),
    );

    var unreadString = '';
    if (unreadCount == 0) {
      unreadString = 'No unread events';
    } else if (unreadCount == 1) {
      unreadString = "1 unread event";
    } else {
      unreadString = '$unreadCount unread events';
    }

    return Card(
      child: ExpandablePanel(
        controller: _eventsExpController,
        theme: ExpandableThemeData(iconColor: _themeProvider!.mainText),
        header: Padding(
          padding: const EdgeInsets.all(15.0),
          child: Row(
            children: [
              const Text('EVENTS', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(100),
                onLongPress: () {
                  _launchBrowser(url: "https://www.torn.com/events.php#/step=all", shortTap: false);
                },
                onTap: () {
                  _launchBrowser(url: 'https://www.torn.com/events.php#/step=all', shortTap: true);
                },
                child: const Padding(padding: EdgeInsets.only(right: 5), child: Icon(Icons.open_in_new, size: 18)),
              ),
            ],
          ),
        ),
        collapsed: Padding(
          padding: const EdgeInsets.fromLTRB(25, 5, 20, 20),
          child: unreadCount == null
              ? _unavailable('Unread count')
              : Text(
                  unreadString,
                  style: TextStyle(
                    color: unreadCount == 0
                        ? _themeProvider!.getTextColor(Colors.green)
                        : _themeProvider!.getTextColor(Colors.red),
                    fontWeight: unreadCount == 0 ? FontWeight.normal : FontWeight.bold,
                  ),
                ),
        ),
        expanded: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: timeline),
        ),
      ),
    );
  }

  Card _messagesTimeline() {
    int? maxToShow = _messagesShowNumber;

    final messages = _user!.messages;
    if (messages == null || messages.isEmpty) {
      return Card(
        child: Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.all(15.0),
                  child: Text('MESSAGES', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(25, 5, 20, 20),
                  child: messages == null
                      ? _unavailable('Messages')
                      : const Text("You have no unread messages", style: TextStyle(color: Colors.green)),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final timeline = <Widget>[];

    // Get total of unread messages
    int unreadTotalCount = 0;
    messages.forEach((key, value) {
      if (value.read == false) {
        unreadTotalCount++;
      }
    });

    // Get unread within limits (only recent)
    int unreadRecentCount = 0;
    int loopCount = 1;
    int? maxCount;

    if (messages.length > maxToShow!) {
      maxCount = maxToShow;
    } else {
      maxCount = messages.length;
      maxToShow = messages.length;
    }

    for (var i = 0; i < maxToShow; i++) {
      final msg = messages.values.elementAt(i);

      if (msg.read == false) {
        unreadRecentCount++;
      }

      final String title = msg.title ?? '';
      final Widget insideIcon = _messagesInsideIconCases(msg.type ?? '');

      IndicatorStyle iconBubble;
      iconBubble = IndicatorStyle(
        width: 30,
        height: 30,
        drawGap: true,
        indicator: Container(
          decoration: const BoxDecoration(border: Border.fromBorderSide(BorderSide(color: Colors.grey))),
          child: insideIcon,
        ),
      );

      final messageTime = DateTime.fromMillisecondsSinceEpoch(msg.timestamp * 1000);

      final messageRow = TimelineTile(
        isFirst: loopCount == 1 ? true : false,
        isLast: loopCount == maxCount ? true : false,
        alignment: TimelineAlign.manual,
        indicatorStyle: iconBubble,
        lineXY: 0.25,
        endChild: Container(
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        msg.name ?? "Torn", // Torn staff might send messages with null sender!
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          fontStyle: msg.name == null ? FontStyle.italic : FontStyle.normal,
                        ),
                      ),
                      Text(title, style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (msg.read == false)
                  GestureDetector(
                    child: Icon(Icons.markunread, color: Colors.green[600]),
                    onLongPress: () {
                      _launchBrowser(
                        url:
                            "https://www.torn.com/messages.php#/p=read&ID="
                            "${messages.keys.elementAt(i)}&suffix=inbox",
                        shortTap: false,
                      );
                    },
                    onTap: () {
                      _launchBrowser(
                        url:
                            "https://www.torn.com/messages.php#/p=read&ID="
                            "${messages.keys.elementAt(i)}&suffix=inbox",
                        shortTap: true,
                      );
                    },
                  )
                else
                  GestureDetector(
                    child: const Icon(Icons.mark_as_unread),
                    onLongPress: () {
                      _launchBrowser(
                        url:
                            "https://www.torn.com/messages.php#/p=read&ID="
                            "${messages.keys.elementAt(i)}&suffix=inbox",
                        shortTap: false,
                      );
                    },
                    onTap: () {
                      _launchBrowser(
                        url:
                            "https://www.torn.com/messages.php#/p=read&ID="
                            "${messages.keys.elementAt(i)}&suffix=inbox",
                        shortTap: true,
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
        startChild: Container(
          child: Padding(
            padding: const EdgeInsets.only(right: 5.0),
            child: Text(
              _occurrenceTimeFormatted(messageTime),
              style: TextStyle(fontSize: 11, fontWeight: msg.seen == false ? FontWeight.bold : FontWeight.normal),
            ),
          ),
        ),
      );

      timeline.add(Semantics(container: true, child: messageRow));

      if (loopCount == maxCount) {
        break;
      }
      loopCount++;
    }

    timeline.add(
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Center(
          child: Text(
            "(Showing last $maxToShow messages)",
            style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
          ),
        ),
      ),
    );

    var unreadRecentString = '';
    if (unreadRecentCount == 0) {
      unreadRecentString = 'No unread messages (recent)';
    } else if (unreadRecentCount == 1) {
      unreadRecentString = "1 unread message (recent)";
    } else {
      unreadRecentString = '$unreadRecentCount unread messages (recent)';
    }

    var unreadTotalString = '';
    final lastMessageDate = DateTime.fromMillisecondsSinceEpoch(messages.values.last.timestamp * 1000);
    if (unreadTotalCount == 0) {
      unreadTotalString =
          'No unread messages '
          '(since ${_occurrenceTimeFormatted(lastMessageDate)})';
    } else if (unreadTotalCount == 1) {
      unreadTotalString =
          '1 unread message '
          '(since ${_occurrenceTimeFormatted(lastMessageDate)})';
    } else {
      unreadTotalString =
          '$unreadTotalCount unread messages '
          '(since ${_occurrenceTimeFormatted(lastMessageDate)})';
    }

    return Card(
      child: ExpandablePanel(
        theme: ExpandableThemeData(iconColor: _themeProvider!.mainText),
        controller: _messagesExpController,
        header: Padding(
          padding: const EdgeInsets.all(15.0),
          child: Row(
            children: [
              const Text('MESSAGES', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(100),
                onLongPress: () {
                  _launchBrowser(url: "https://www.torn.com/messages.php", shortTap: false);
                },
                onTap: () {
                  _launchBrowser(url: "https://www.torn.com/messages.php", shortTap: true);
                },
                child: const Padding(padding: EdgeInsets.only(right: 5), child: Icon(MdiIcons.openInApp, size: 18)),
              ),
            ],
          ),
        ),
        collapsed: Padding(
          padding: const EdgeInsets.fromLTRB(25, 5, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                unreadRecentString,
                style: TextStyle(
                  color: unreadRecentCount == 0
                      ? _themeProvider!.getTextColor(Colors.green)
                      : _themeProvider!.getTextColor(Colors.red),
                  fontWeight: unreadRecentCount == 0 ? FontWeight.normal : FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              if (unreadTotalCount > 0 && unreadTotalCount > unreadRecentCount)
                Text(unreadTotalString, style: const TextStyle(fontSize: 11)),
            ],
          ),
        ),
        expanded: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: timeline),
        ),
      ),
    );
  }

  Widget _messagesInsideIconCases(String type) {
    Widget insideIcon;
    if (type.contains('Company newsletter')) {
      insideIcon = Icon(Icons.work, color: Colors.brown[300], size: 20);
    } else if (type.contains('Faction newsletter')) {
      insideIcon = Center(
        child: Image.asset('images/icons/faction.png', color: Colors.deepOrange[700], width: 14, height: 14),
      );
    } else if (type.contains('User message')) {
      insideIcon = Center(child: Icon(MdiIcons.accountDetails, color: Colors.blueGrey[500], size: 20));
    } else {
      insideIcon = Container(
        child: const Center(
          child: Text('T', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        ),
      );
    }
    return insideIcon;
  }

  String _occurrenceTimeFormatted(DateTime occurrenceTime) {
    String diff;
    final timeDifference = _serverTime.difference(occurrenceTime);
    if (timeDifference.inMinutes < 1) {
      diff = 'Seconds ago';
    } else if (timeDifference.inMinutes == 1 && timeDifference.inHours < 1) {
      diff = '1 min ago';
    } else if (timeDifference.inMinutes > 1 && timeDifference.inHours < 1) {
      diff = '${timeDifference.inMinutes} mins ago';
    } else if (timeDifference.inHours == 1 && timeDifference.inDays < 1) {
      diff = '1 hr ago';
    } else if (timeDifference.inHours > 1 && timeDifference.inDays < 1) {
      diff = '${timeDifference.inHours} hrs ago';
    } else {
      diff = '${timeDifference.inDays} days ago';
    }
    return diff;
  }

  Widget _playerStats() {
    // Currency configuration
    final decimalFormat = NumberFormat("#,##0", "en_US");

    // Strength modifiers
    final strengthModifiedTotal = _miscModel!.effectiveStrength;
    final strengthModifier = _miscModel!.strengthModifierPercent;
    final strengthModified = strengthModifier != 0;
    String strengthString = '';
    Color strengthColor = Colors.white;

    if (strengthModified) {
      if (strengthModifier < 0) {
        strengthString = "($strengthModifier%)";
        strengthColor = _themeProvider!.getTextColor(Colors.red);
      } else {
        strengthString = "(+$strengthModifier%)";
        strengthColor = _themeProvider!.getTextColor(Colors.green);
      }
    }

    // Defense modifiers
    final defenseModifiedTotal = _miscModel!.effectiveDefense;
    final defenseModifier = _miscModel!.defenseModifierPercent;
    final defenseModified = defenseModifier != 0;
    String defenseString = '';
    Color defenseColor = Colors.white;

    if (defenseModified) {
      if (defenseModifier < 0) {
        defenseString = "($defenseModifier%)";
        defenseColor = _themeProvider!.getTextColor(Colors.red);
      } else {
        defenseString = "(+$defenseModifier%)";
        defenseColor = _themeProvider!.getTextColor(Colors.green);
      }
    }

    // Speed modifiers
    final speedModifiedTotal = _miscModel!.effectiveSpeed;
    final speedModifier = _miscModel!.speedModifierPercent;
    final speedModified = speedModifier != 0;
    String speedString = '';
    Color speedColor = Colors.white;

    if (speedModified) {
      if (speedModifier < 0) {
        speedString = "($speedModifier%)";
        speedColor = _themeProvider!.getTextColor(Colors.red);
      } else {
        speedString = "(+$speedModifier%)";
        speedColor = _themeProvider!.getTextColor(Colors.green);
      }
    }

    // Dex modifiers
    final dexModifiedTotal = _miscModel!.effectiveDexterity;
    final dexModifier = _miscModel!.dexterityModifierPercent;
    final dexModified = dexModifier != 0;
    String dexString = '';
    Color dexColor = Colors.white;

    if (dexModified) {
      if (dexModifier < 0) {
        dexString = "($dexModifier%)";
        dexColor = _themeProvider!.getTextColor(Colors.red);
      } else {
        dexString = "(+$dexModifier%)";
        dexColor = _themeProvider!.getTextColor(Colors.green);
      }
    }

    final double totalEffective = _miscModel!.effectiveTotal;

    int? totalEffectiveModifier;
    final stats = _miscModel!.battleStats;
    final allStatsKnown =
        stats?.strength != null && stats?.defense != null && stats?.speed != null && stats?.dexterity != null;
    if (allStatsKnown && (stats?.total ?? 0) > 0) {
      totalEffectiveModifier = ((totalEffective - stats!.total!) * 100 / stats.total!).round();
    }

    String formatStatsPercent(int? stat, int? total) {
      if (stat == null || total == null || total <= 0) return ' (error)';
      final pct = decimalFormat.format(stat * 100 / total);
      return ' ($pct%)';
    }

    // SKILLS
    bool skillsExist = false;
    bool crimesExist = false;

    var hunting = getSkillValueSafe("hunting");
    var racing = getSkillValueSafe("racing");
    var reviving = getSkillValueSafe("reviving");
    var searchForCash = getSkillValueSafe("search_for_cash");
    var bootlegging = getSkillValueSafe("bootlegging");
    var pickpocketing = getSkillValueSafe("pickpocketing");
    var graffiti = getSkillValueSafe("graffiti");
    var burglary = getSkillValueSafe("burglary");
    var shoplifting = getSkillValueSafe("shoplifting");
    var cardSkimming = getSkillValueSafe("card_skimming");
    var hustling = getSkillValueSafe("hustling");
    var disposal = getSkillValueSafe("disposal");
    var cracking = getSkillValueSafe("cracking");
    var forgery = getSkillValueSafe("forgery");
    var scamming = getSkillValueSafe("scamming");
    var arson = getSkillValueSafe("arson");

    if (searchForCash.isNotEmpty ||
        bootlegging.isNotEmpty ||
        pickpocketing.isNotEmpty ||
        graffiti.isNotEmpty ||
        burglary.isNotEmpty ||
        shoplifting.isNotEmpty ||
        cardSkimming.isNotEmpty ||
        hustling.isNotEmpty ||
        disposal.isNotEmpty ||
        cracking.isNotEmpty ||
        forgery.isNotEmpty ||
        scamming.isNotEmpty ||
        arson.isNotEmpty) {
      crimesExist = true;
    }

    if (hunting.isNotEmpty || racing.isNotEmpty || reviving.isNotEmpty || crimesExist) {
      skillsExist = true;
    }

    _sharedEffStrength = 'Strength: ${decimalFormat.format(strengthModifiedTotal)} $strengthString';
    _sharedEffDefense = 'Defense: ${decimalFormat.format(defenseModifiedTotal)} $defenseString';
    _sharedEffSpeed = 'Speed: ${decimalFormat.format(speedModifiedTotal)} $speedString';
    _sharedEffDexterity = 'Dexterity: ${decimalFormat.format(dexModifiedTotal)} $dexString';
    _sharedEffTotal = 'Total: ${decimalFormat.format(totalEffective)}';

    return Semantics(
      label: "Player stats",
      explicitChildNodes: true,
      child: Card(
        child: Builder(
          builder: (context) {
            return ExpandablePanel(
              theme: ExpandableThemeData(iconColor: _themeProvider!.mainText),
              controller: _basicInfoExpController,
              header: Padding(
                padding: const EdgeInsets.all(15.0),
                child: Row(
                  children: [
                    const Text('BASIC INFO', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(width: 5),
                    GestureDetector(
                      child: const Icon(Icons.copy, size: 14),
                      onTap: () {
                        _shareMisc();
                      },
                    ),
                  ],
                ),
              ),
              collapsed: Padding(
                padding: const EdgeInsets.fromLTRB(25, 5, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _cashWallet(dense: false),
                    const SizedBox(height: 4),
                    Semantics(
                      label: "${_miscModel!.money?.points ?? '(error)'} Torn Points, tap to open",
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onLongPress: () {
                              _launchBrowser(url: 'https://www.torn.com/points.php', shortTap: false);
                            },
                            onTap: () async {
                              _launchBrowser(url: 'https://www.torn.com/points.php', shortTap: true);
                            },
                            child: const Icon(MdiIcons.alphaPCircleOutline, color: Colors.blueAccent),
                          ),
                          const SizedBox(width: 5),
                          Text('${_miscModel!.money?.points ?? '(error)'}'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    _jobPoints(),
                    const SizedBox(height: 4),
                    _companyAddictionWidget(),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Flexible(
                          child: SelectionArea(
                            child: Text('Battle Stats (eff.): ${decimalFormat.format(totalEffective)}'),
                          ),
                        ),
                        if (totalEffectiveModifier == null)
                          SelectionArea(
                            child: Text('(error)', style: TextStyle(color: _themeProvider!.getTextColor(Colors.red))),
                          )
                        else if (totalEffectiveModifier < 0)
                          SelectionArea(
                            child: Text(
                              ' ($totalEffectiveModifier%)',
                              style: TextStyle(color: _themeProvider!.getTextColor(Colors.red)),
                            ),
                          )
                        else if (totalEffectiveModifier > 0)
                          SelectionArea(
                            child: Text(
                              ' (+$totalEffectiveModifier%)',
                              style: TextStyle(color: _themeProvider!.getTextColor(Colors.green)),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    SelectionArea(
                      child: Text('Battle Stats: ${decimalFormat.format(_miscModel!.battleStats?.total ?? 0)}'),
                    ),
                    if (_settingsProvider!.tornStatsChartEnabled &&
                        _settingsProvider!.tornStatsChartInCollapsedMiscCard)
                      FutureBuilder(
                        future: _statsChartDataFetched,
                        builder: (BuildContext context, AsyncSnapshot<dynamic> snapshot) {
                          if (snapshot.connectionState == ConnectionState.done) {
                            if (_statsChartModel?.data != null) {
                              return Column(
                                children: [
                                  const SizedBox(height: 20),
                                  SizedBox(
                                    height: _settingsProvider!.tornStatsChartShowBoth ? 400 : 200,
                                    child: ExcludeSemantics(
                                      child: StatsChart(
                                        statsData: _statsChartModel,
                                        chartType: _settingsProvider!.tornStatsChartType == "line"
                                            ? TornStatsChartType.Line
                                            : TornStatsChartType.Pie,
                                        userController: _u,
                                        callbackStatsUpdate: _profileApi.getStatsChart,
                                        isCachedData: _statsChartIsCached,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 40),
                                ],
                              );
                            } else if (_statsChartError != null) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 15.0),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.bar_chart, color: Colors.red, size: 18),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        _statsChartError!,
                                        style: TextStyle(color: _themeProvider!.getTextColor(Colors.red), fontSize: 12),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }
                          }
                          return const SizedBox(height: 8);
                        },
                      )
                    else
                      const SizedBox(height: 8),
                    SelectionArea(child: Text('MAN: ${decimalFormat.format(_miscModel!.workStats?.manualLabor ?? 0)}')),
                    SelectionArea(
                      child: Text('INT: ${decimalFormat.format(_miscModel!.workStats?.intelligence ?? 0)}'),
                    ),
                    SelectionArea(child: Text('END: ${decimalFormat.format(_miscModel!.workStats?.endurance ?? 0)}')),
                  ],
                ),
              ),
              expanded: Semantics(
                explicitChildNodes: true,
                child: Padding(
                  padding: const EdgeInsets.all(15.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(left: 8.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SelectionArea(child: Text('Rank: ${_user!.rank ?? '(error)'}')),
                            SelectionArea(child: Text('Age: ${_user!.age ?? '(error)'}')),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Padding(padding: const EdgeInsets.only(left: 8.0), child: _cashWallet(dense: false)),
                      Padding(
                        padding: const EdgeInsets.only(left: 8.0),
                        child: Row(
                          children: [
                            Semantics(
                              label: "Open Torn Points",
                              child: GestureDetector(
                                onLongPress: () {
                                  _launchBrowser(url: 'https://www.torn.com/points.php', shortTap: false);
                                },
                                onTap: () async {
                                  _launchBrowser(url: 'https://www.torn.com/points.php', shortTap: true);
                                },
                                child: const Icon(MdiIcons.alphaPCircleOutline, color: Colors.blueAccent),
                              ),
                            ),
                            const SizedBox(width: 5),
                            SelectionArea(child: Text('${_miscModel!.money?.points ?? '(error)'}')),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Padding(padding: const EdgeInsets.only(left: 8.0), child: _jobPoints()),
                      const SizedBox(height: 4),
                      Padding(padding: const EdgeInsets.only(left: 8.0), child: _companyAddictionWidget()),
                      const SizedBox(height: 20),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          children: [
                            Semantics(
                              label: "Effective Stats",
                              child: const Text(
                                'EFFECTIVE STATS',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 5),
                            GestureDetector(
                              child: const Icon(Icons.copy, size: 14),
                              onTap: () {
                                _shareMisc(shareType: "effective");
                              },
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 8.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const SizedBox(width: 80, child: Text('Strength: ')),
                                SelectionArea(
                                  child: Text(
                                    strengthString.contains("error")
                                        ? '(error)'
                                        : decimalFormat.format(strengthModifiedTotal),
                                  ),
                                ),
                                if (strengthModified)
                                  Text(" $strengthString", style: TextStyle(color: strengthColor, fontSize: 12))
                                else
                                  const SizedBox.shrink(),
                              ],
                            ),
                            Row(
                              children: [
                                const SizedBox(width: 80, child: Text('Defense: ')),
                                SelectionArea(
                                  child: Text(
                                    defenseString.contains("error")
                                        ? '(error)'
                                        : decimalFormat.format(defenseModifiedTotal),
                                  ),
                                ),
                                if (defenseModified)
                                  Text(" $defenseString", style: TextStyle(color: defenseColor, fontSize: 12))
                                else
                                  const SizedBox.shrink(),
                              ],
                            ),
                            Row(
                              children: [
                                const SizedBox(width: 80, child: Text('Speed: ')),
                                SelectionArea(
                                  child: Text(
                                    speedString.contains("error")
                                        ? '(error)'
                                        : decimalFormat.format(speedModifiedTotal),
                                  ),
                                ),
                                if (speedModified)
                                  Text(" $speedString", style: TextStyle(color: speedColor, fontSize: 12))
                                else
                                  const SizedBox.shrink(),
                              ],
                            ),
                            Row(
                              children: [
                                const SizedBox(width: 80, child: Text('Dexterity: ')),
                                SelectionArea(
                                  child: Text(
                                    dexString.contains("error") ? '(error)' : decimalFormat.format(dexModifiedTotal),
                                  ),
                                ),
                                if (dexModified)
                                  Text(" $dexString", style: TextStyle(color: dexColor, fontSize: 12))
                                else
                                  const SizedBox.shrink(),
                              ],
                            ),
                            SizedBox(width: 50, child: Divider(color: _themeProvider!.mainText, thickness: 0.5)),
                            Row(
                              children: [
                                const SizedBox(width: 80, child: Text('Total: ')),
                                SelectionArea(child: Text(decimalFormat.format(totalEffective))),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          children: [
                            Semantics(
                              label: "Battle Stats",
                              child: const Text(
                                'BATTLE STATS',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 5),
                            GestureDetector(
                              child: const Icon(Icons.copy, size: 14),
                              onTap: () {
                                _shareMisc(shareType: "battle");
                              },
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 8.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const SizedBox(width: 80, child: Text('Strength: ')),
                                SelectionArea(
                                  child: Text(decimalFormat.format(_miscModel!.battleStats?.strength?.value ?? 0)),
                                ),
                                Text(
                                  formatStatsPercent(
                                    _miscModel!.battleStats?.strength?.value.toInt(),
                                    _miscModel!.battleStats?.total,
                                  ),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                const SizedBox(width: 80, child: Text('Defense: ')),
                                SelectionArea(
                                  child: Text(decimalFormat.format(_miscModel!.battleStats?.defense?.value ?? 0)),
                                ),
                                Text(
                                  formatStatsPercent(
                                    _miscModel!.battleStats?.defense?.value.toInt(),
                                    _miscModel!.battleStats?.total,
                                  ),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                const SizedBox(width: 80, child: Text('Speed: ')),
                                SelectionArea(
                                  child: Text(decimalFormat.format(_miscModel!.battleStats?.speed?.value ?? 0)),
                                ),
                                Text(
                                  formatStatsPercent(
                                    _miscModel!.battleStats?.speed?.value.toInt(),
                                    _miscModel!.battleStats?.total,
                                  ),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                const SizedBox(width: 80, child: Text('Dexterity: ')),
                                SelectionArea(
                                  child: Text(decimalFormat.format(_miscModel!.battleStats?.dexterity?.value ?? 0)),
                                ),
                                Text(
                                  formatStatsPercent(
                                    _miscModel!.battleStats?.dexterity?.value.toInt(),
                                    _miscModel!.battleStats?.total,
                                  ),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                            SizedBox(width: 50, child: Divider(color: _themeProvider!.mainText, thickness: 0.5)),
                            Row(
                              children: [
                                const SizedBox(width: 80, child: Text('Total: ')),
                                SelectionArea(child: Text(decimalFormat.format(_miscModel!.battleStats?.total ?? 0))),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (_settingsProvider!.tornStatsChartEnabled)
                        FutureBuilder(
                          future: _statsChartDataFetched,
                          builder: (BuildContext context, AsyncSnapshot<dynamic> snapshot) {
                            if (snapshot.connectionState == ConnectionState.done) {
                              if (_statsChartModel?.data != null) {
                                return Column(
                                  children: [
                                    const SizedBox(height: 40),
                                    SizedBox(
                                      height: _settingsProvider!.tornStatsChartShowBoth ? 400 : 200,
                                      child: ExcludeSemantics(
                                        child: StatsChart(
                                          statsData: _statsChartModel,
                                          chartType: _settingsProvider!.tornStatsChartType == "line"
                                              ? TornStatsChartType.Line
                                              : TornStatsChartType.Pie,
                                          userController: _u,
                                          callbackStatsUpdate: _profileApi.getStatsChart,
                                          isCachedData: _statsChartIsCached,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 40),
                                  ],
                                );
                              } else if (_statsChartError != null) {
                                return Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.bar_chart, color: Colors.red, size: 18),
                                      const SizedBox(width: 8),
                                      Text(
                                        _statsChartError!,
                                        style: TextStyle(color: _themeProvider!.getTextColor(Colors.red), fontSize: 12),
                                      ),
                                    ],
                                  ),
                                );
                              }
                            }
                            return const SizedBox(height: 20);
                          },
                        )
                      else
                        const SizedBox(height: 20),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          children: [
                            const Text('WORK STATS', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                            const SizedBox(width: 5),
                            GestureDetector(
                              child: const Icon(Icons.copy, size: 14),
                              onTap: () {
                                _shareMisc(shareType: "work");
                              },
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 8.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const SizedBox(width: 100, child: Text('Manual labor: ')),
                                SelectionArea(
                                  child: Text(decimalFormat.format(_miscModel!.workStats?.manualLabor ?? 0)),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                const SizedBox(width: 100, child: Text('Intelligence: ')),
                                SelectionArea(
                                  child: Text(decimalFormat.format(_miscModel!.workStats?.intelligence ?? 0)),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                const SizedBox(width: 100, child: Text('Endurance: ')),
                                SelectionArea(child: Text(decimalFormat.format(_miscModel!.workStats?.endurance ?? 0))),
                              ],
                            ),
                            SizedBox(width: 50, child: Divider(color: _themeProvider!.mainText, thickness: 0.5)),
                            Row(
                              children: [
                                const SizedBox(width: 100, child: Text('Total: ')),
                                SelectionArea(child: Text(decimalFormat.format(_miscModel!.workStats?.total ?? 0))),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (skillsExist)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 20),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: Row(
                                children: [
                                  const Text('SKILLS', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                                  const SizedBox(width: 5),
                                  GestureDetector(
                                    child: const Icon(Icons.copy, size: 14),
                                    onTap: () {
                                      _shareMisc(shareType: "skills");
                                    },
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 8.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (racing.isNotEmpty)
                                    Row(
                                      children: [
                                        const SizedBox(width: 80, child: Text('Racing: ')),
                                        SelectionArea(child: Text(racing)),
                                      ],
                                    ),
                                  if (reviving.isNotEmpty)
                                    Row(
                                      children: [
                                        const SizedBox(width: 80, child: Text('Reviving: ')),
                                        SelectionArea(child: Text(reviving)),
                                      ],
                                    ),
                                  if (hunting.isNotEmpty)
                                    Row(
                                      children: [
                                        const SizedBox(width: 80, child: Text('Hunting: ')),
                                        SelectionArea(child: Text(hunting)),
                                      ],
                                    ),
                                  if (crimesExist)
                                    if (searchForCash.isNotEmpty)
                                      const Padding(
                                        padding: EdgeInsets.fromLTRB(0, 10, 0, 5),
                                        child: Text('CRIMES', style: TextStyle(fontSize: 10)),
                                      ),
                                  Row(
                                    children: [
                                      const SizedBox(width: 130, child: Text('Search for Cash: ')),
                                      SelectionArea(
                                        child: Text(
                                          searchForCash,
                                          style: TextStyle(
                                            color: searchForCash == "100"
                                                ? _themeProvider!.getTextColor(Colors.green)
                                                : null,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (bootlegging.isNotEmpty)
                                    Row(
                                      children: [
                                        const SizedBox(width: 130, child: Text('Bootlegging: ')),
                                        SelectionArea(
                                          child: Text(
                                            bootlegging,
                                            style: TextStyle(
                                              color: bootlegging == "100"
                                                  ? _themeProvider!.getTextColor(Colors.green)
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (graffiti.isNotEmpty)
                                    Row(
                                      children: [
                                        const SizedBox(width: 130, child: Text('Graffiti: ')),
                                        SelectionArea(
                                          child: Text(
                                            graffiti,
                                            style: TextStyle(
                                              color: graffiti == "100"
                                                  ? _themeProvider!.getTextColor(Colors.green)
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (shoplifting.isNotEmpty)
                                    Row(
                                      children: [
                                        const SizedBox(width: 130, child: Text('Shoplifting: ')),
                                        SelectionArea(
                                          child: Text(
                                            shoplifting,
                                            style: TextStyle(
                                              color: shoplifting == "100"
                                                  ? _themeProvider!.getTextColor(Colors.green)
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (pickpocketing.isNotEmpty)
                                    Row(
                                      children: [
                                        const SizedBox(width: 130, child: Text('Pickpocketing: ')),
                                        SelectionArea(
                                          child: Text(
                                            pickpocketing,
                                            style: TextStyle(
                                              color: pickpocketing == "100"
                                                  ? _themeProvider!.getTextColor(Colors.green)
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (cardSkimming.isNotEmpty)
                                    Row(
                                      children: [
                                        const SizedBox(width: 130, child: Text('Card Skimming: ')),
                                        SelectionArea(
                                          child: Text(
                                            cardSkimming,
                                            style: TextStyle(
                                              color: cardSkimming == "100"
                                                  ? _themeProvider!.getTextColor(Colors.green)
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (burglary.isNotEmpty)
                                    Row(
                                      children: [
                                        const SizedBox(width: 130, child: Text('Burglary: ')),
                                        SelectionArea(
                                          child: Text(
                                            burglary,
                                            style: TextStyle(
                                              color: burglary == "100"
                                                  ? _themeProvider!.getTextColor(Colors.green)
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (hustling.isNotEmpty)
                                    Row(
                                      children: [
                                        const SizedBox(width: 130, child: Text('Hustling: ')),
                                        SelectionArea(
                                          child: Text(
                                            hustling,
                                            style: TextStyle(
                                              color: hustling == "100"
                                                  ? _themeProvider!.getTextColor(Colors.green)
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (disposal.isNotEmpty)
                                    Row(
                                      children: [
                                        const SizedBox(width: 130, child: Text('Disposal: ')),
                                        SelectionArea(
                                          child: Text(
                                            disposal,
                                            style: TextStyle(
                                              color: disposal == "100"
                                                  ? _themeProvider!.getTextColor(Colors.green)
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (cracking.isNotEmpty)
                                    Row(
                                      children: [
                                        const SizedBox(width: 130, child: Text('Cracking: ')),
                                        SelectionArea(
                                          child: Text(
                                            cracking,
                                            style: TextStyle(
                                              color: cracking == "100"
                                                  ? _themeProvider!.getTextColor(Colors.green)
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (forgery.isNotEmpty)
                                    Row(
                                      children: [
                                        const SizedBox(width: 130, child: Text('Forgery: ')),
                                        SelectionArea(
                                          child: Text(
                                            forgery,
                                            style: TextStyle(
                                              color: forgery == "100"
                                                  ? _themeProvider!.getTextColor(Colors.green)
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (scamming.isNotEmpty)
                                    Row(
                                      children: [
                                        const SizedBox(width: 130, child: Text('Scamming: ')),
                                        SelectionArea(
                                          child: Text(
                                            scamming,
                                            style: TextStyle(
                                              color: scamming == "100"
                                                  ? _themeProvider!.getTextColor(Colors.green)
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (arson.isNotEmpty)
                                    Row(
                                      children: [
                                        const SizedBox(width: 130, child: Text('Arson: ')),
                                        SelectionArea(
                                          child: Text(
                                            arson,
                                            style: TextStyle(
                                              color: arson == "100" ? _themeProvider!.getTextColor(Colors.green) : null,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _cashWallet({bool? dense}) {
    if (_user!.moneyOnHand != null) {
      final moneyFormat = NumberFormat("#,##0", "en_US");
      return Row(
        children: [
          GestureDetector(
            onTap: () async {
              _openWalletDialog();
            },
            child: Semantics(
              label: 'Wallet icon',
              value: '',
              onTapHint: 'Open wallet dialog',
              child: dense!
                  ? const Icon(Icons.account_balance_wallet_rounded, size: 17, color: Colors.brown)
                  : const Icon(MdiIcons.cash100, color: Colors.green),
            ),
          ),
          const SizedBox(width: 5),
          SelectionArea(
            child: Text(
              '\$${moneyFormat.format(_user!.moneyOnHand)}',
              style: TextStyle(
                fontSize: dense ? 13 : 14,
                fontWeight: dense ? FontWeight.bold : FontWeight.normal,
                color: dense ? _themeProvider!.getTextColor(Colors.green) : _themeProvider!.mainText,
              ),
            ),
          ),
        ],
      );
    } else {
      return const SizedBox.shrink();
    }
  }

  Widget _miscellaneous() {
    bool showMisc = false;
    bool addictionActive = false;
    bool racingActive = false;
    bool bankActive = false;
    bool educationActive = false;
    bool virusActive = false;
    bool propertyActive = false;
    bool donatorActive = false;

    // DEBUG ******************************
    //_user.icons.icon57 = "Test addiction -" + " long string " * 6;
    //_user.icons.icon17 = "Test racing -" + " long string " * 6;
    //_miscModel!.money!.cityBank!.until = 6000;
    //_miscModel.educationTimeleft = 6000;
    // DEBUG ******************************

    if (_miscModel == null) {
      return const SizedBox.shrink();
    }

    // JOBLESS
    Widget joblessWidget = const SizedBox.shrink();
    bool joblessActive = false;
    if (_settingsProvider!.joblessWarningEnabled && (_user!.job?.companyId == 0 && _user!.job?.job == "None")) {
      showMisc = true;
      joblessActive = true;
      joblessWidget = Row(
        children: [
          const Icon(Icons.work_off_outlined, color: Colors.red),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: DefaultTextStyle.of(context).style,
                children: [
                  const TextSpan(text: "You don't have a job! You can get one in the "),
                  TextSpan(
                    text: "newspaper",
                    style: const TextStyle(color: Colors.blue, decoration: TextDecoration.underline),
                    recognizer: TapGestureRecognizer()
                      ..onTap = () {
                        _launchBrowser(url: 'https://www.torn.com/joblist.php#!p=main', shortTap: true);
                      },
                  ),
                  const TextSpan(text: "or in the "),
                  TextSpan(
                    text: "recruitment forum",
                    style: const TextStyle(color: Colors.blue, decoration: TextDecoration.underline),
                    recognizer: TapGestureRecognizer()
                      ..onTap = () {
                        _launchBrowser(url: 'https://www.torn.com/forums.php#/p=forums&f=46&b=0&a=0', shortTap: true);
                      },
                  ),
                  const TextSpan(text: "."),
                ],
              ),
            ),
          ),
        ],
      );
    }

    // ADDICTION
    Widget addictionWidget = const SizedBox.shrink();
    if (_user!.icons?.icon57 != null ||
        _user!.icons?.icon58 != null ||
        _user!.icons?.icon59 != null ||
        _user!.icons?.icon60 != null ||
        _user!.icons?.icon61 != null) {
      showMisc = true;
      addictionActive = true;
      String? addictionString;
      Color? brainColor;
      if (_user!.icons?.icon57 != null) {
        addictionString = _user!.icons?.icon57;
        brainColor = Colors.grey;
      } else if (_user!.icons?.icon58 != null) {
        addictionString = _user!.icons?.icon58;
        brainColor = Colors.brown[300];
      } else if (_user!.icons?.icon59 != null) {
        addictionString = _user!.icons?.icon59;
        brainColor = Colors.deepOrange[700];
      } else if (_user!.icons?.icon60 != null) {
        addictionString = _user!.icons?.icon60;
        brainColor = Colors.amber[900];
      } else if (_user!.icons?.icon61 != null) {
        addictionString = _user!.icons?.icon61;
        brainColor = Colors.red[600];
      }

      addictionWidget = Semantics(
        explicitChildNodes: true,
        child: Row(
          children: <Widget>[
            Icon(MdiIcons.brain, color: brainColor),
            const SizedBox(width: 10),
            Flexible(child: Text(addictionString!, style: DefaultTextStyle.of(context).style)),
          ],
        ),
      );
    }

    // RACING
    Widget racingWidget = const SizedBox.shrink();
    if (_user!.icons?.icon17 != null || _user!.icons?.icon18 != null) {
      showMisc = true;
      racingActive = true;
      String? racingString;
      Color? gaugeColor;
      DateTime? raceStartTime;

      if (_user!.icons?.icon17 != null) {
        raceStartTime = _parseRaceTime(_user!.icons?.icon17);
        racingString = _user!.icons?.icon17.replaceAll("Racing - ", "");
        racingString = racingString!.replaceAll("0 days, 0 hours,", "");
        racingString = racingString.replaceAll("0 days,", "");
        gaugeColor = Colors.green[700];
      } else if (_user!.icons?.icon18 != null) {
        racingString = _user!.icons?.icon18.replaceAll("Racing - ", '');
        gaugeColor = Colors.red[700];
      }

      racingWidget = Semantics(
        explicitChildNodes: true,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
              child: Row(
                children: [
                  Icon(MdiIcons.gauge, color: gaugeColor),
                  const SizedBox(width: 10),
                  Flexible(child: Text(racingString!, style: DefaultTextStyle.of(context).style)),
                  const SizedBox(width: 10),
                ],
              ),
            ),
            Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(100),
                  onLongPress: () {
                    _launchBrowser(url: 'https://www.torn.com/page.php?sid=racing', shortTap: false);
                  },
                  onTap: () {
                    _launchBrowser(url: 'https://www.torn.com/page.php?sid=racing', shortTap: true);
                  },
                  child: const Padding(padding: EdgeInsets.only(left: 5), child: Icon(MdiIcons.openInApp, size: 24)),
                ),
              ],
            ),
            if (raceStartTime != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(100),
                  onLongPress: () {
                    _launchBrowser(url: 'https://www.torn.com/page.php?sid=racing', shortTap: false);
                  },
                  onTap: () {
                    _launchBrowser(url: 'https://www.torn.com/page.php?sid=racing', shortTap: true);
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(left: 5),
                    child: _notificationIcon(ProfileNotification.raceStart),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    // FACTION CRIMES
    var factionCrimesActive = false;
    Widget factionCrimes = const SizedBox.shrink();

    // OC v2
    if (_settingsProvider!.playerInOCv2 && _oc2Model != null) {
      factionCrimes = Semantics(
        explicitChildNodes: true,
        child: OrganizedCrimeWidget(crimeResponse: _oc2Model!, playerId: UserHelper.playerId),
      );

      if (factionCrimes != const SizedBox.shrink()) {
        factionCrimesActive = true;
      }
    }
    // OC v1
    else {
      if (_ocFinalStringLong.isNotEmpty) {
        factionCrimesActive = true;
        factionCrimes = Semantics(
          explicitChildNodes: true,
          child: Row(
            children: [
              const Icon(MdiIcons.fingerprint),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  _ocFinalStringLong,
                  style: TextStyle(
                    color: _ocComplexReady
                        ? _ocComplexPeopleNotReady == 0
                              ? Colors.green
                              : Colors.orange[700]
                        : _themeProvider!.mainText,
                  ),
                ),
              ),
              if (_ocComplexReady)
                InkWell(
                  borderRadius: BorderRadius.circular(100),
                  onLongPress: () {
                    _launchBrowser(url: "https://www.torn.com/factions.php?step=your#/tab=crimes", shortTap: false);
                  },
                  onTap: () {
                    _launchBrowser(url: 'https://www.torn.com/factions.php?step=your#/tab=crimes', shortTap: true);
                  },
                  child: const Padding(padding: EdgeInsets.only(right: 5), child: Icon(MdiIcons.openInApp, size: 18)),
                ),
            ],
          ),
        );
      } else if (_ocSimpleExists) {
        factionCrimesActive = true;
        factionCrimes = Semantics(
          explicitChildNodes: true,
          child: Row(
            children: [
              const Icon(MdiIcons.fingerprint),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  _ocSimpleStringFinal,
                  style: TextStyle(color: _ocSimpleReady ? Colors.orange[700] : _themeProvider!.mainText),
                ),
              ),
              if (_ocComplexReady)
                InkWell(
                  borderRadius: BorderRadius.circular(100),
                  onLongPress: () {
                    _launchBrowser(url: "https://www.torn.com/factions.php?step=your#/tab=crimes", shortTap: false);
                  },
                  onTap: () {
                    _launchBrowser(url: 'https://www.torn.com/factions.php?step=your#/tab=crimes', shortTap: true);
                  },
                  child: const Padding(padding: EdgeInsets.only(right: 5), child: Icon(MdiIcons.openInApp, size: 18)),
                ),
              GestureDetector(
                child: Icon(
                  MdiIcons.closeCircleOutline,
                  size: 16,
                  color: _ocSimpleReady ? Colors.orange[700] : _themeProvider!.mainText,
                ),
                onTap: () {
                  showDialog(
                    useRootNavigator: false,
                    context: context,
                    barrierDismissible: true,
                    builder: (BuildContext context) {
                      return DisregardCrimeDialog(disregardCallback: _disregardCrimeCallback);
                    },
                  );
                },
              ),
            ],
          ),
        );
      }
    }

    // BANK
    Widget bankWidget = const SizedBox.shrink();
    final bankUntil = _miscModel?.money?.cityBank?.until;
    if (bankUntil != null) {
      if (bankUntil > 0) {
        showMisc = true;
        bankActive = true;
        final moneyFormat = NumberFormat("#,##0", "en_US");
        final timeExpiry = DateTime.fromMillisecondsSinceEpoch(bankUntil * 1000);
        final timeDifference = timeExpiry.difference(DateTime.now());
        Color? expiryColor = _themeProvider?.getTextColor(Colors.orange[800]);
        String expiryString;
        if (timeDifference.inHours < 1) {
          expiryString = 'less than an hour';
        } else if (timeDifference.inHours == 1 && timeDifference.inDays < 1) {
          expiryString = 'about an hour';
        } else if (timeDifference.inHours > 1 && timeDifference.inDays < 1) {
          expiryString = '${timeDifference.inHours} hours';
        } else if (timeDifference.inDays == 1) {
          expiryString = '1 day and ${timeDifference.inHours % 24} hours';
          expiryColor = _themeProvider?.mainText;
        } else {
          expiryString = '${timeDifference.inDays} days and ${timeDifference.inHours % 24} hours';
          expiryColor = _themeProvider?.mainText;
        }

        // Ensure time difference is positive
        if (!timeDifference.isNegative) {
          final bankAmount = _miscModel?.money?.cityBank?.amount;
          bankWidget = Semantics(
            explicitChildNodes: true,
            child: Row(
              children: <Widget>[
                const Icon(MdiIcons.bankOutline),
                const SizedBox(width: 10),
                Flexible(
                  child: RichText(
                    text: TextSpan(
                      text: "Your bank investment of ",
                      style: DefaultTextStyle.of(context).style,
                      children: <TextSpan>[
                        TextSpan(
                          text: bankAmount != null ? "\$${moneyFormat.format(bankAmount)}" : "(error)",
                          style: TextStyle(
                            color: bankAmount != null
                                ? _themeProvider?.getTextColor(Colors.green)
                                : _themeProvider?.getTextColor(Colors.red),
                          ),
                        ),
                        const TextSpan(text: " will expire in "),
                        TextSpan(
                          text: expiryString,
                          style: TextStyle(color: expiryColor),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }
      }
    }

    // EDUCATION
    Widget educationWidget = const SizedBox.shrink();

    if (_tornEducationModel is TornEducationModel) {
      final currentEducation = _miscModel?.education?.current;

      if (currentEducation != null) {
        final timeExpiry = DateTime.fromMillisecondsSinceEpoch(currentEducation.until * 1000);
        final timeDifference = timeExpiry.difference(DateTime.now());

        if (!timeDifference.isNegative) {
          showMisc = true;
          educationActive = true;
          Color? expiryColor = Colors.orange[800];
          String expiryString;
          if (timeDifference.inHours < 1) {
            expiryString = 'less than an hour';
          } else if (timeDifference.inHours == 1 && timeDifference.inDays < 1) {
            expiryString = 'about an hour';
          } else if (timeDifference.inHours > 1 && timeDifference.inDays < 1) {
            expiryString = '${timeDifference.inHours} hours';
          } else if (timeDifference.inDays == 1) {
            expiryString = '1 day';
            expiryColor = _themeProvider!.mainText;
          } else {
            expiryString = '${timeDifference.inDays} days';
            expiryColor = _themeProvider!.mainText;
          }

          String? courseName;
          _tornEducationModel!.education.forEach((key, value) {
            if (key == currentEducation.id.toString()) {
              courseName = value.name;
            }
          });

          educationWidget = Semantics(
            explicitChildNodes: true,
            child: Row(
              children: <Widget>[
                const Icon(MdiIcons.schoolOutline),
                const SizedBox(width: 10),
                Flexible(
                  child: RichText(
                    text: TextSpan(
                      text: "Your course: ",
                      style: DefaultTextStyle.of(context).style,
                      children: <TextSpan>[
                        TextSpan(text: courseName ?? '(error)'),
                        const TextSpan(text: ", will end in "),
                        TextSpan(
                          text: expiryString,
                          style: TextStyle(color: expiryColor),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }
      }

      if (!educationActive) {
        final completedCourses = _miscModel?.education?.complete;
        if (completedCourses != null && completedCourses.length < _tornEducationModel!.education.length - 1) {
          showMisc = true;
          educationActive = true;
          educationWidget = Row(
            children: <Widget>[
              const Icon(MdiIcons.schoolOutline),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  "You are not enrolled in any education course!",
                  style: TextStyle(color: _themeProvider!.getTextColor(Colors.red[500])),
                ),
              ),
            ],
          );
        }
      }
    }

    // VIRUS
    Widget virusWidget = const SizedBox.shrink();

    if (_virusModel != null) {
      final timeExpiry = DateTime.fromMillisecondsSinceEpoch(_virusModel!.until * 1000);
      final timeDifference = timeExpiry.difference(DateTime.now());

      if (!timeDifference.isNegative) {
        showMisc = true;
        virusActive = true;
        Color? expiryColor = Colors.orange[800];
        String expiryString;
        if (timeDifference.inHours < 1) {
          expiryString = 'less than an hour';
        } else if (timeDifference.inHours == 1 && timeDifference.inDays < 1) {
          expiryString = 'about an hour';
        } else if (timeDifference.inHours > 1 && timeDifference.inDays < 1) {
          expiryString = '${timeDifference.inHours} hours';
        } else if (timeDifference.inDays == 1) {
          expiryString = '1 day';
          expiryColor = _themeProvider!.mainText;
        } else {
          expiryString = '${timeDifference.inDays} days';
          expiryColor = _themeProvider!.mainText;
        }

        virusWidget = Semantics(
          explicitChildNodes: true,
          child: Row(
            children: <Widget>[
              const Icon(MdiIcons.bug),
              const SizedBox(width: 10),
              Flexible(
                child: RichText(
                  text: TextSpan(
                    text: "Your virus: ",
                    style: DefaultTextStyle.of(context).style,
                    children: <TextSpan>[
                      TextSpan(text: _virusModel!.item.name),
                      const TextSpan(text: ", will finish coding in "),
                      TextSpan(
                        text: expiryString,
                        style: TextStyle(color: expiryColor),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }
    }

    // PROPERTIES
    if (_rentedProperties > 0) {
      showMisc = true;
      propertyActive = true;
    }

    // DONATOR
    Widget donatorWidget = const SizedBox.shrink();
    if (_user!.icons?.icon3 != null || _user!.icons?.icon4 != null) {
      showMisc = true;
      donatorActive = true;
      String? donatorString;

      if (_user!.icons?.icon3 != null) {
        donatorString = _user!.icons?.icon3;
      } else if (_user!.icons?.icon4 != null) {
        donatorString = _user!.icons?.icon4.replaceAll("Subscriber - Donator status:", "Donator:");
        donatorString = donatorString!.replaceAll("Donator status:", "Donator:");
      }

      donatorWidget = Semantics(
        explicitChildNodes: true,
        child: Row(
          children: <Widget>[
            const Icon(MdiIcons.starOutline),
            const SizedBox(width: 10),
            Flexible(child: Text(donatorString!, style: DefaultTextStyle.of(context).style)),
          ],
        ),
      );
    }

    if (!showMisc) {
      return const SizedBox.shrink();
    } else {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
        child: Semantics(
          label: 'Miscellaneous',
          explicitChildNodes: true,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(15.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Padding(
                    padding: EdgeInsets.only(bottom: 15),
                    child: Text(
                      'MISC',
                      semanticsLabel: "",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (joblessActive)
                    Padding(padding: const EdgeInsets.only(left: 8, top: 5, bottom: 5), child: joblessWidget),
                  if (addictionActive)
                    Padding(padding: const EdgeInsets.only(left: 8, top: 5, bottom: 5), child: addictionWidget),
                  if (racingActive)
                    Padding(padding: const EdgeInsets.only(left: 8, top: 5, bottom: 5), child: racingWidget),
                  if (factionCrimesActive && _settingsProvider!.oCrimesEnabled)
                    Padding(padding: const EdgeInsets.only(left: 8, top: 5, bottom: 5), child: factionCrimes),
                  if (bankActive)
                    Padding(padding: const EdgeInsets.only(left: 8, top: 5, bottom: 5), child: bankWidget),
                  if (educationActive)
                    Padding(padding: const EdgeInsets.only(left: 8, top: 5, bottom: 5), child: educationWidget),
                  if (virusActive)
                    Padding(padding: const EdgeInsets.only(left: 8, top: 5, bottom: 5), child: virusWidget),
                  if (propertyActive)
                    Padding(padding: const EdgeInsets.only(left: 8, top: 5, bottom: 5), child: _rentedPropertiesWidget),
                  if (donatorActive)
                    Padding(padding: const EdgeInsets.only(left: 8, top: 5, bottom: 5), child: donatorWidget),
                ],
              ),
            ),
          ),
        ),
      );
    }
  }

  Widget _netWorth() {
    // Currency configuration
    final moneyFormat = NumberFormat("#,##0", "en_US");

    // Total when folded
    final networth = _user!.networth;
    if (networth == null) return _unavailableCard('Networth');
    final total = networth['total']?.round();
    final totalString = total == null ? '(error)' : '\$${moneyFormat.format(total)}';

    // List for all sources in column
    final moneySources = <Widget>[];
    final moneyQuantities = <Widget>[];

    final timestamp = networth['timestamp']?.round();
    final formattedTimestamp = timestamp == null
        ? '(error)'
        : TimeFormatter(
            inputTime: DateTime.fromMillisecondsSinceEpoch(timestamp * 1000),
            timeFormatSetting: _settingsProvider!.currentTimeFormat,
            timeZoneSetting: _settingsProvider!.currentTimeZone,
          ).formatHourWithDaysElapsed(includeYesterday: true);

    // Loop all other sources
    for (final v in networth.entries) {
      String source;
      if (v.key == 'total' || v.key == 'parsetime' || v.key == 'timestamp') {
        continue;
      } else if (v.key == 'piggybank') {
        source = 'Piggy Bank';
      } else if (v.key == 'displaycase') {
        source = 'Display Case';
      } else if (v.key == 'stockmarket') {
        source = 'Stock Market';
      } else if (v.key == 'auctionhouse') {
        source = 'Auction House';
      } else if (v.key == 'unpaidfees') {
        source = 'Unpaid Fees';
      } else if (v.key == 'itemmarket') {
        source = 'Items Market';
      } else if (v.key == 'enlistedcars') {
        source = 'Enlisted Cars';
      } else {
        source = "${v.key[0].toUpperCase()}${v.key.substring(1)}";
      }

      final value = v.value;
      final amount = value == null ? '(error)' : moneyFormat.format(value.round());

      Widget pointsPrice = const SizedBox.shrink();
      if (v.key == "points" && value != null && _miscModel != null && (_miscModel?.money?.points ?? 0) > 0) {
        final points = _miscModel!.money!.points;
        if (points != null && points > 0) {
          String price = formatBigNumbers(((value.round()) / points).round());

          pointsPrice = Text(" @ \$$price", style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic));
        }
      }

      moneySources.add(
        SizedBox(
          width: 150,
          child: Row(
            children: [
              Semantics(
                label: "$source, $amount",
                child: Text(source, semanticsLabel: ""),
              ),
              pointsPrice,
            ],
          ),
        ),
      );

      moneyQuantities.add(
        Text(
          value == null ? amount : '\$$amount',
          style: TextStyle(
            color: value == null || value < 0
                ? _themeProvider!.getTextColor(Colors.red)
                : _themeProvider!.getTextColor(Colors.green),
          ),
        ),
      );
    }

    // Total Expanded
    Widget expandedNetworth = Padding(
      padding: const EdgeInsets.only(left: 25, top: 10, bottom: 20),
      child: Semantics(
        explicitChildNodes: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Total: ', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                ...moneySources,
                const SizedBox(height: 10),
                const Text('Updated at: ', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  totalString,
                  style: TextStyle(
                    color: total == null || total < 0
                        ? _themeProvider!.getTextColor(Colors.red)
                        : _themeProvider!.getTextColor(Colors.green),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                ...moneyQuantities,
                const SizedBox(height: 10),
                Text(formattedTimestamp, style: TextStyle(color: _themeProvider!.mainText, fontSize: 12)),
              ],
            ),
          ],
        ),
      ),
    );

    return Card(
      child: Semantics(
        label: "Networth",
        child: ExpandablePanel(
          theme: ExpandableThemeData(iconColor: _themeProvider!.mainText),
          controller: _networthExpController,
          header: const Padding(
            padding: EdgeInsets.all(15.0),
            child: ExcludeSemantics(
              child: Text('NETWORTH', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
          collapsed: Padding(
            padding: const EdgeInsets.fromLTRB(25, 5, 20, 20),
            child: Text(
              '$totalString (updated $formattedTimestamp)',
              softWrap: true,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: total == null || total <= 0
                    ? _themeProvider!.getTextColor(Colors.red)
                    : _themeProvider!.getTextColor(Colors.green),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          expanded: expandedNetworth,
        ),
      ),
    );
  }

  SpeedDial buildSpeedDial() {
    return SpeedDial(
      onOpen: () => pdaChat().windows.dialOpen.value = true,
      onClose: () => pdaChat().windows.dialOpen.value = false,
      animationDuration: const Duration(),
      direction: MediaQuery.orientationOf(context) == Orientation.portrait
          ? SpeedDialDirection.up
          : SpeedDialDirection.left,
      backgroundColor: Colors.transparent,
      overlayColor: Colors.transparent,
      curve: Curves.bounceIn,
      overlayOpacity: 0,
      children: [
        SpeedDialChild(
          onTap: () async {
            // Trying to get rid of errors switching to the browser
            await Future.delayed(const Duration(milliseconds: 200));
            _launchBrowser(url: 'https://www.torn.com/city.php', shortTap: true);
          },
          onLongPress: () async {
            await Future.delayed(const Duration(milliseconds: 200));
            _launchBrowser(url: 'https://www.torn.com/city.php', shortTap: false);
          },
          child: Container(
            width: 100,
            height: 100,
            color: Colors.transparent,
            child: const Icon(MdiIcons.cityVariantOutline, color: Colors.black),
          ),
          backgroundColor: Colors.purple[500],
          label: 'CITY',
          labelStyle: const TextStyle(fontWeight: FontWeight.w500, color: Colors.black),
          labelBackgroundColor: Colors.purple[500],
        ),
        SpeedDialChild(
          onTap: () async {
            await Future.delayed(const Duration(milliseconds: 200));
            _launchBrowser(url: 'https://www.torn.com/trade.php', shortTap: true);
          },
          onLongPress: () async {
            await Future.delayed(const Duration(milliseconds: 200));
            _launchBrowser(url: 'https://www.torn.com/trade.php', shortTap: false);
          },
          child: Container(
            width: 100,
            height: 100,
            color: Colors.transparent,
            child: const Icon(MdiIcons.accountSwitchOutline, color: Colors.black),
          ),
          backgroundColor: Colors.yellow[800],
          label: 'TRADES',
          labelStyle: const TextStyle(fontWeight: FontWeight.w500, color: Colors.black),
          labelBackgroundColor: Colors.yellow[800],
        ),
        SpeedDialChild(
          onTap: () async {
            await Future.delayed(const Duration(milliseconds: 200));
            _launchBrowser(url: 'https://www.torn.com/item.php', shortTap: true);
          },
          onLongPress: () async {
            await Future.delayed(const Duration(milliseconds: 200));
            _launchBrowser(url: 'https://www.torn.com/item.php', shortTap: false);
          },
          child: Container(
            width: 100,
            height: 100,
            color: Colors.transparent,
            child: const Icon(Icons.card_giftcard, color: Colors.black),
          ),
          backgroundColor: Colors.blue[400],
          label: 'ITEMS',
          labelStyle: const TextStyle(fontWeight: FontWeight.w500, color: Colors.black),
          labelBackgroundColor: Colors.blue[400],
        ),
        SpeedDialChild(
          onTap: () async {
            await Future.delayed(const Duration(milliseconds: 200));
            _launchBrowser(url: 'https://www.torn.com/crimes.php#/step=main', shortTap: true);
          },
          onLongPress: () async {
            await Future.delayed(const Duration(milliseconds: 200));
            _launchBrowser(url: 'https://www.torn.com/crimes.php#/step=main', shortTap: false);
          },
          child: Container(
            width: 100,
            height: 100,
            color: Colors.transparent,
            child: Center(
              child: Image.asset('images/icons/ic_pistol_black_48dp.png', width: 25, height: 25, color: Colors.black),
            ),
          ),
          backgroundColor: Colors.deepOrange[400],
          label: 'CRIMES',
          labelStyle: const TextStyle(fontWeight: FontWeight.w500, color: Colors.black),
          labelBackgroundColor: Colors.deepOrange[400],
        ),
        SpeedDialChild(
          onTap: () async {
            await Future.delayed(const Duration(milliseconds: 200));
            _launchBrowser(url: 'https://www.torn.com/gym.php', shortTap: true);
          },
          onLongPress: () async {
            await Future.delayed(const Duration(milliseconds: 200));
            _launchBrowser(url: 'https://www.torn.com/gym.php', shortTap: false);
          },
          child: Container(
            width: 100,
            height: 100,
            color: Colors.transparent,
            child: const Icon(Icons.fitness_center, color: Colors.black),
          ),
          backgroundColor: Colors.green[400],
          label: 'GYM',
          labelStyle: const TextStyle(fontWeight: FontWeight.w500, color: Colors.black),
          labelBackgroundColor: Colors.green[400],
        ),
        SpeedDialChild(
          onTap: () async {
            await Future.delayed(const Duration(milliseconds: 200));
            _launchBrowser(url: 'https://www.torn.com', shortTap: true);
          },
          onLongPress: () async {
            await Future.delayed(const Duration(milliseconds: 200));
            _launchBrowser(url: 'https://www.torn.com', shortTap: false);
          },
          child: Container(
            width: 100,
            height: 100,
            color: Colors.transparent,
            child: const Icon(Icons.home_outlined, color: Colors.black),
          ),
          backgroundColor: Colors.grey[400],
          label: 'HOME',
          labelStyle: const TextStyle(fontWeight: FontWeight.w500, color: Colors.black),
          labelBackgroundColor: Colors.grey[400],
        ),
      ],
      child: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey[800]!, width: 2),
          shape: BoxShape.circle,
          image: const DecorationImage(fit: BoxFit.fill, image: AssetImage("images/icons/torn_t_logo.png")),
        ),
      ),
    );
  }

  Future<void> _launchBrowser({required String? url, required bool? shortTap, bool recallLastSession = false}) async {
    if (url == null || shortTap == null) return;

    _webViewProvider.openBrowserPreference(
      context: context,
      url: url,
      browserTapType: shortTap ? BrowserTapType.short : BrowserTapType.long,
      recallLastSession: recallLastSession,
    );
  }

  Future _updateCallback() async {
    // Even if this implies calling the app twice, it enhances player
    // experience as the bars are updated quickly after a change
    // In turn, we only call the API every 30 seconds with the timer
    await Future.delayed(const Duration(seconds: 5));
    if (mounted) {
      _profileApi.fetchApi(trigger: "button-callback");
    }
    await Future.delayed(const Duration(seconds: 10));
    if (mounted) {
      _profileApi.fetchApi(trigger: "button-callback");
    }
  }

  Future<void> _scheduleNotification(ProfileNotification profileNotification) async {
    int? secondsToNotification;
    late String channelTitle;
    String? channelSubtitle;
    String? channelDescription;
    String? notificationTitle;
    String? notificationSubtitle;
    int? notificationId;
    String notificationIconAndroid = "notification_icon";
    Color notificationIconColor = Colors.grey;

    // Discreet is judged at fire time
    bool discreet() =>
        _settingsProvider!.discreetAt(DateTime.now().add(Duration(seconds: secondsToNotification!)));

    // We will add the timestamp to the payload
    String notificationPayload = '';

    switch (profileNotification) {
      case ProfileNotification.travel:
        notificationId = 201;
        secondsToNotification = _travelArrivalTime.difference(DateTime.now()).inSeconds - _travelNotificationAhead;
        channelTitle = 'Manual travel';
        channelSubtitle = 'Manual travel';
        channelDescription = 'Manual notifications for travel';
        notificationTitle = discreet() ? "T" : await Prefs().getTravelNotificationTitle();
        notificationSubtitle = discreet()
            ? " "
            : await Prefs().getTravelNotificationBody();
        notificationPayload += 'travel';
        notificationIconAndroid = "notification_travel";
        notificationIconColor = Colors.blue;
      case ProfileNotification.energy:
        notificationId = 101;
        secondsToNotification = _energyNotificationTime!.difference(DateTime.now()).inSeconds;
        channelTitle = 'Manual energy';
        channelSubtitle = 'Manual energy';
        channelDescription = 'Manual notifications for energy';
        notificationTitle = discreet() ? "E" : 'Energy bar';
        notificationSubtitle = discreet() ? "Full" : 'Here is your energy reminder!';
        final myTimeStamp = (_energyNotificationTime!.millisecondsSinceEpoch / 1000).floor();
        notificationPayload += '${profileNotification.string}-$myTimeStamp';
        notificationIconAndroid = "notification_energy";
        notificationIconColor = Colors.green;
      case ProfileNotification.nerve:
        notificationId = 102;
        secondsToNotification = _nerveNotificationTime!.difference(DateTime.now()).inSeconds;
        channelTitle = 'Manual nerve';
        channelSubtitle = 'Manual nerve';
        channelDescription = 'Manual notifications for nerve';
        notificationTitle = discreet() ? "N" : 'Nerve bar';
        notificationSubtitle = discreet() ? "Full" : 'Here is your nerve reminder!';
        final myTimeStamp = (_nerveNotificationTime!.millisecondsSinceEpoch / 1000).floor();
        notificationPayload += '${profileNotification.string}-$myTimeStamp';
        notificationIconAndroid = "notification_nerve";
        notificationIconColor = Colors.red;
      case ProfileNotification.life:
        notificationId = 103;
        secondsToNotification = _user!.life!.fulltime;
        channelTitle = 'Manual life';
        channelSubtitle = 'Manual life';
        channelDescription = 'Manual notifications for life';
        notificationTitle = discreet() ? "Lf" : 'Life bar';
        notificationSubtitle = discreet() ? "Full" : 'Here is your life reminder!';
        final myTimeStamp = (DateTime.now().millisecondsSinceEpoch / 1000).floor() + _user!.life!.fulltime!;
        notificationPayload += '${profileNotification.string}-$myTimeStamp';
        notificationIconAndroid = "notification_life";
        notificationIconColor = Colors.red;
      case ProfileNotification.drugs:
        notificationId = 104;
        secondsToNotification = _user!.cooldowns!.drug;
        channelTitle = 'Manual drugs';
        channelSubtitle = 'Manual drugs';
        channelDescription = 'Manual notifications for drugs';
        notificationTitle = discreet() ? "D" : 'Drug Cooldown';
        notificationSubtitle = discreet()
            ? "Exp"
            : 'Here is your drugs cooldown reminder!';
        final myTimeStamp = (DateTime.now().millisecondsSinceEpoch / 1000).floor() + _user!.cooldowns!.drug!;
        notificationPayload += '${profileNotification.string}-$myTimeStamp';
        notificationIconAndroid = "notification_drugs";
        notificationIconColor = Colors.green;
      case ProfileNotification.medical:
        notificationId = 105;
        secondsToNotification = _user!.cooldowns!.medical;
        channelTitle = 'Manual medical';
        channelSubtitle = 'Manual medical';
        channelDescription = 'Manual notifications for medical';
        notificationTitle = discreet() ? "Med" : 'Medical Cooldown';
        notificationSubtitle = discreet()
            ? "Exp"
            : 'Here is your medical cooldown reminder!';
        final myTimeStamp = (DateTime.now().millisecondsSinceEpoch / 1000).floor() + _user!.cooldowns!.medical!;
        notificationPayload += '${profileNotification.string}-$myTimeStamp';
        notificationIconAndroid = "notification_medical";
        notificationIconColor = Colors.yellow;
      case ProfileNotification.booster:
        notificationId = 106;
        secondsToNotification = _user!.cooldowns!.booster;
        channelTitle = 'Manual booster';
        channelSubtitle = 'Manual booster';
        channelDescription = 'Manual notifications for booster';
        notificationTitle = discreet() ? "B" : 'Booster Cooldown';
        notificationSubtitle = discreet()
            ? "Exp"
            : 'Here is your booster cooldown reminder!';
        final myTimeStamp = (DateTime.now().millisecondsSinceEpoch / 1000).floor() + _user!.cooldowns!.booster!;
        notificationPayload += '${profileNotification.string}-$myTimeStamp';
        notificationIconAndroid = "notification_booster";
        notificationIconColor = Colors.orange;
      case ProfileNotification.hospital:
        notificationId = 107;
        secondsToNotification = _hospitalReleaseTime.difference(DateTime.now()).inSeconds - _hospitalNotificationAhead;
        channelTitle = 'Manual hospital';
        channelSubtitle = 'Manual hospital';
        channelDescription = 'Manual notifications for hospital';
        notificationTitle = discreet() ? "H" : 'Hospital release';
        notificationSubtitle = discreet()
            ? "App"
            : 'You are about to be released from hospital!';
        final myTimeStamp = (_hospitalReleaseTime.millisecondsSinceEpoch / 1000).floor() - _hospitalNotificationAhead;
        notificationPayload += 'hospital-$myTimeStamp';
        notificationIconAndroid = "notification_hospital";
        notificationIconColor = Colors.yellow;
      case ProfileNotification.jail:
        notificationId = 108;
        secondsToNotification = _jailReleaseTime.difference(DateTime.now()).inSeconds - _jailNotificationAhead;
        channelTitle = 'Manual jail';
        channelSubtitle = 'Manual jail';
        channelDescription = 'Manual notifications for jail';
        notificationTitle = discreet() ? "J" : 'Jail release';
        notificationSubtitle = discreet()
            ? "App"
            : 'You are about to be released from jail!';
        final myTimeStamp = (_jailReleaseTime.millisecondsSinceEpoch / 1000).floor() - _jailNotificationAhead;
        notificationPayload += 'jail-$myTimeStamp';
        notificationIconAndroid = "notification_events";
        notificationIconColor = Colors.purple;
      case ProfileNotification.rankedWar:
        notificationId = 109;
        secondsToNotification = _rankedWarTime.difference(DateTime.now()).inSeconds - _rankedWarNotificationAhead;
        channelTitle = 'Manual war';
        channelSubtitle = 'Manual war';
        channelDescription = 'Manual notifications for war';
        notificationTitle = discreet() ? "W" : 'Ranked War';
        notificationSubtitle = discreet() ? "App" : 'Ranked war is about to start!';
        notificationPayload += 'war';
        notificationIconAndroid = "notification_assists";
        notificationIconColor = Colors.red;
      case ProfileNotification.raceStart:
        notificationId = 110;
        secondsToNotification = _raceStartTime.difference(DateTime.now()).inSeconds - _raceStartNotificationAhead;
        channelTitle = 'Manual race start';
        channelSubtitle = 'Manual race start';
        channelDescription = 'Manual notifications for race start';
        notificationTitle = discreet() ? "R" : 'Race Start';
        notificationSubtitle = discreet() ? "Start" : 'Lights out and here we go!';
        notificationPayload += 'raceStart';
        notificationIconAndroid = "notification_racing";
        notificationIconColor = Colors.blue;
      case ProfileNotification.education:
        notificationId = 113;
        if (_educationNotificationTime != null) {
          secondsToNotification = _educationNotificationTime!.difference(DateTime.now()).inSeconds;
          final myTimeStamp = (_educationNotificationTime!.millisecondsSinceEpoch / 1000).floor();
          notificationPayload += '${profileNotification.string}-$myTimeStamp';
        } else {
          secondsToNotification = 0;
        }
        channelTitle = 'Manual education';
        channelSubtitle = 'Manual education';
        channelDescription = 'Manual notifications for education';
        notificationTitle = discreet() ? "Edu" : 'Education Complete';
        notificationSubtitle = discreet()
            ? "Done"
            : 'Your education course has finished!';
        notificationIconAndroid = "notification_items";
        notificationIconColor = Colors.blueGrey;
      case ProfileNotification.virus:
        notificationId = 114;
        if (_virusNotificationTime != null) {
          secondsToNotification = _virusNotificationTime!.difference(DateTime.now()).inSeconds;
          final myTimeStamp = (_virusNotificationTime!.millisecondsSinceEpoch / 1000).floor();
          notificationPayload += '${profileNotification.string}-$myTimeStamp';
        } else {
          secondsToNotification = 0;
        }
        channelTitle = 'Manual virus';
        channelSubtitle = 'Manual virus';
        channelDescription = 'Manual notifications for virus coding';
        notificationTitle = discreet() ? "Vir" : 'Virus Coded';
        notificationSubtitle = discreet() ? "Done" : 'Your virus has finished coding!';
        notificationIconAndroid = "notification_items";
        notificationIconColor = Colors.deepPurple;
    }

    final modifier = await getNotificationChannelsModifiers();

    // Add s for custom sounds
    if (channelTitle.contains("travel")) {
      channelTitle = "$channelTitle ${modifier.channelIdModifier} s";
      channelSubtitle = "$channelSubtitle ${modifier.channelIdModifier} s";
    } else {
      channelTitle = "$channelTitle ${modifier.channelIdModifier}";
      channelSubtitle = "$channelSubtitle ${modifier.channelIdModifier}";
    }

    final androidPlatformChannelSpecifics = AndroidNotificationDetails(
      channelTitle,
      channelSubtitle,
      channelDescription: channelDescription,
      priority: Priority.high,
      visibility: NotificationVisibility.public,
      icon: notificationIconAndroid,
      color: notificationIconColor,
      ledColor: const Color.fromARGB(255, 255, 0, 0),
      ledOnMs: 1000,
      ledOffMs: 500,
    );

    var iOSPlatformChannelSpecifics = const DarwinNotificationDetails(
      presentSound: true,
      sound: 'slow_spring_board.aiff',
    );
    if (notificationId == 201) {
      iOSPlatformChannelSpecifics = const DarwinNotificationDetails(
        presentSound: true,
        sound: 'aircraft_seatbelt.aiff',
      );
    }

    final platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    if (Platform.isAndroid) {
      await assessExactAlarmsPermissionsAndroid(context, _settingsProvider!);
    }

    final int scheduleInSeconds = debugQuickProfileAlerts && kDebugMode
        ? debugQuickProfileLeadSeconds
        : secondsToNotification!;
    if (debugQuickProfileAlerts && kDebugMode) {
      log('Quick profile alert: notification moved to $scheduleInSeconds seconds');
    }

    await flutterLocalNotificationsPlugin.zonedSchedule(
      id: notificationId,
      title: notificationTitle,
      body: notificationSubtitle,
      scheduledDate: tz.TZDateTime.now(tz.local).add(Duration(seconds: scheduleInSeconds)),
      notificationDetails: platformChannelSpecifics,
      payload: notificationPayload,
      androidScheduleMode: exactAlarmsPermissionAndroid
          ? AndroidScheduleMode
                .exactAllowWhileIdle // Deliver at exact time (needs permission)
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );

    // DEBUG
    //print('Notification $notificationTitle @ '
    //    '${tz.TZDateTime.now(tz.local).add(Duration(seconds: secondsToNotification))}');

    _retrievePendingNotifications();
  }

  Future<void> _retrievePendingNotifications() async {
    bool travel = false;
    bool energy = false;
    bool nerve = false;
    bool life = false;
    bool drugs = false;
    bool medical = false;
    bool booster = false;
    bool hospital = false;
    bool jail = false;
    bool war = false;
    bool raceStart = false;
    bool education = false;
    bool virus = false;

    final pendingNotificationRequests = await flutterLocalNotificationsPlugin.pendingNotificationRequests();

    if (pendingNotificationRequests.isNotEmpty) {
      for (final notification in pendingNotificationRequests) {
        if (notification.id == 201) {
          travel = true;
        }
        if (notification.id == 101) {
          energy = true;
        }
        if (notification.id == 102) {
          nerve = true;
        }
        if (notification.id == 103) {
          life = true;
        }
        if (notification.id == 104) {
          drugs = true;
        }
        if (notification.id == 105) {
          medical = true;
        }
        if (notification.id == 106) {
          booster = true;
        }
        if (notification.id == 107) {
          hospital = true;
        }
        if (notification.id == 108) {
          jail = true;
        }
        if (notification.id == 109) {
          war = true;
        }
        if (notification.id == 110) {
          raceStart = true;
        }
        if (notification.id == 113) {
          education = true;
        }
        if (notification.id == 114) {
          virus = true;
        }
      }
    }

    if (mounted) {
      setState(() {
        _travelNotificationsPending = travel;
        _energyNotificationsPending = energy;
        _nerveNotificationsPending = nerve;
        _lifeNotificationsPending = life;
        _drugsNotificationsPending = drugs;
        _medicalNotificationsPending = medical;
        _boosterNotificationsPending = booster;
        _hospitalNotificationsPending = hospital;
        _jailNotificationsPending = jail;
        _rankedWarNotificationsPending = war;
        _raceStartNotificationsPending = raceStart;
        _educationNotificationsPending = education;
        _virusNotificationsPending = virus;
      });
    }

    await _refreshActiveAlarmKitIds();
  }

  Future<void> _cancelNotifications(ProfileNotification profileNotification) async {
    switch (profileNotification) {
      case ProfileNotification.travel:
        await flutterLocalNotificationsPlugin.cancel(id: 201);
      case ProfileNotification.energy:
        await flutterLocalNotificationsPlugin.cancel(id: 101);
      case ProfileNotification.nerve:
        await flutterLocalNotificationsPlugin.cancel(id: 102);
      case ProfileNotification.life:
        await flutterLocalNotificationsPlugin.cancel(id: 103);
      case ProfileNotification.drugs:
        await flutterLocalNotificationsPlugin.cancel(id: 104);
      case ProfileNotification.medical:
        await flutterLocalNotificationsPlugin.cancel(id: 105);
      case ProfileNotification.booster:
        await flutterLocalNotificationsPlugin.cancel(id: 106);
      case ProfileNotification.hospital:
        await flutterLocalNotificationsPlugin.cancel(id: 107);
      case ProfileNotification.jail:
        await flutterLocalNotificationsPlugin.cancel(id: 108);
      case ProfileNotification.rankedWar:
        await flutterLocalNotificationsPlugin.cancel(id: 109);
      case ProfileNotification.raceStart:
        await flutterLocalNotificationsPlugin.cancel(id: 110);
      case ProfileNotification.education:
        await flutterLocalNotificationsPlugin.cancel(id: 113);
      case ProfileNotification.virus:
        await flutterLocalNotificationsPlugin.cancel(id: 114);
    }

    _retrievePendingNotifications();
  }

  Future<void> _checkIfNotificationsAreCurrent() async {
    final pendingNotificationRequests = await flutterLocalNotificationsPlugin.pendingNotificationRequests();

    if (pendingNotificationRequests.isEmpty) {
      return;
    }

    bool triggered = false;
    final updatedTypes = <String>[];
    final updatedTimes = <String>[];

    final TimeFormatSetting timePrefs = _settingsProvider!.currentTimeFormat;
    DateFormat formatter;
    switch (timePrefs) {
      case TimeFormatSetting.h24:
        formatter = DateFormat('HH:mm');
      case TimeFormatSetting.h12:
        formatter = DateFormat('hh:mm a');
    }

    for (final notification in pendingNotificationRequests) {
      // Don't take into account notifications that don't split this way
      // Using this instead of try/catch
      final splitPayload = notification.payload!.split('-');
      if (splitPayload.length < 2) {
        continue;
      }
      final stringTs = splitPayload[1];
      final oldTimeStamp = int.tryParse(stringTs);
      if (oldTimeStamp == null) {
        continue;
      }

      // ENERGY
      if (notification.payload!.contains('energy')) {
        if (_user!.energy?.isComplete != true) continue;
        final customTriggerRoundedUp = _customEnergyTrigger! + 4;
        if (_user!.energy!.current! >= _user!.energy!.maximum! ||
            (!_customEnergyMaxOverride && _user!.energy!.current! > customTriggerRoundedUp)) {
          _cancelNotifications(ProfileNotification.energy);
          BotToast.showText(
            text: 'Energy notification expired, removing!',
            textStyle: const TextStyle(fontSize: 14, color: Colors.white),
            contentColor: Colors.grey[700]!,
            duration: const Duration(seconds: 5),
            contentPadding: const EdgeInsets.all(10),
          );
          continue;
        }
        // If override and still below it, we compare with full
        if (_customEnergyMaxOverride && _customEnergyTrigger! < _user!.energy!.current!) {
          final newCalculation =
              DateTime.now().add(Duration(seconds: _user!.energy!.fulltime!)).millisecondsSinceEpoch / 1000;
          final compareTimeStamps = (newCalculation - oldTimeStamp).abs().floor();
          if (compareTimeStamps > 120) {
            _cancelNotifications(ProfileNotification.energy);
            _scheduleNotification(ProfileNotification.energy);
            triggered = true;
            updatedTypes.add('energy');
            final energyCurrentSchedule = DateTime.now().add(Duration(seconds: _user!.energy!.fulltime!));
            updatedTimes.add(formatter.format(energyCurrentSchedule));
          }
        }
        // If no override, we take whatever value it is
        else {
          int? newSecondsToGo = 0;
          if (_customEnergyTrigger == _user!.energy!.maximum) {
            newSecondsToGo = _user!.energy!.fulltime;
          } else {
            final energyToGo = _customEnergyTrigger! - _user!.energy!.current!;
            final energyTicksToGo = energyToGo / _user!.energy!.increment!;
            if (energyTicksToGo > 1) {
              final consumedTick = _user!.energy!.interval! - _user!.energy!.ticktime!;
              newSecondsToGo = (energyTicksToGo * _user!.energy!.interval! - consumedTick).floor();
            } else if (energyTicksToGo > 0 && energyTicksToGo <= 1) {
              newSecondsToGo = _user!.energy!.ticktime;
            }
          }

          final newCalculation = DateTime.now().add(Duration(seconds: newSecondsToGo!)).millisecondsSinceEpoch / 1000;

          final compareTimeStamps = (newCalculation - oldTimeStamp).abs().floor();
          if (compareTimeStamps > 120) {
            _cancelNotifications(ProfileNotification.energy);
            _energyNotificationTime = DateTime.now().add(Duration(seconds: newSecondsToGo));
            _scheduleNotification(ProfileNotification.energy);
            triggered = true;
            updatedTypes.add('energy');
            final energyCurrentSchedule = DateTime.now().add(Duration(seconds: newSecondsToGo));
            updatedTimes.add(formatter.format(energyCurrentSchedule));
          }
        }
        // NERVE
      } else if (notification.payload!.contains('nerve')) {
        if (_user!.nerve?.isComplete != true) continue;
        if (_user!.nerve!.current! >= _user!.nerve!.maximum! ||
            (!_customNerveMaxOverride && _user!.nerve!.current! > _customNerveTrigger!)) {
          _cancelNotifications(ProfileNotification.nerve);
          BotToast.showText(
            text: 'Nerve notification expired, removing!',
            textStyle: const TextStyle(fontSize: 14, color: Colors.white),
            contentColor: Colors.grey[700]!,
            duration: const Duration(seconds: 5),
            contentPadding: const EdgeInsets.all(10),
          );
          continue;
        }
        // If override and still below it, we compare with full
        if (_customNerveMaxOverride && _customNerveTrigger! < _user!.nerve!.current!) {
          final newCalculation =
              DateTime.now().add(Duration(seconds: _user!.nerve!.fulltime!)).millisecondsSinceEpoch / 1000;
          final compareTimeStamps = (newCalculation - oldTimeStamp).abs().floor();
          if (compareTimeStamps > 120) {
            _cancelNotifications(ProfileNotification.nerve);
            _scheduleNotification(ProfileNotification.nerve);
            triggered = true;
            updatedTypes.add('nerve');
            final nerveCurrentSchedule = DateTime.now().add(Duration(seconds: _user!.nerve!.fulltime!));
            updatedTimes.add(formatter.format(nerveCurrentSchedule));
          }
        }
        // If no override, we take whatever value it is
        else {
          int? newSecondsToGo = 0;
          if (_customNerveTrigger == _user!.nerve!.maximum) {
            newSecondsToGo = _user!.nerve!.fulltime;
          } else {
            final nerveToGo = _customNerveTrigger! - _user!.nerve!.current!;
            final nerveTicksToGo = nerveToGo / _user!.nerve!.increment!;
            if (nerveTicksToGo > 1) {
              final consumedTick = _user!.nerve!.interval! - _user!.nerve!.ticktime!;
              newSecondsToGo = (nerveTicksToGo * _user!.nerve!.interval! - consumedTick).floor();
            } else if (nerveTicksToGo > 0 && nerveTicksToGo <= 1) {
              newSecondsToGo = _user!.nerve!.ticktime;
            }
          }

          final newCalculation = DateTime.now().add(Duration(seconds: newSecondsToGo!)).millisecondsSinceEpoch / 1000;

          final compareTimeStamps = (newCalculation - oldTimeStamp).abs().floor();
          if (compareTimeStamps > 120) {
            _cancelNotifications(ProfileNotification.nerve);
            _nerveNotificationTime = DateTime.now().add(Duration(seconds: newSecondsToGo));
            _scheduleNotification(ProfileNotification.nerve);
            triggered = true;
            updatedTypes.add('nerve');
            final nerveCurrentSchedule = DateTime.now().add(Duration(seconds: newSecondsToGo));
            updatedTimes.add(formatter.format(nerveCurrentSchedule));
          }
        }
        // LIFE
      } else if (notification.payload!.contains('life')) {
        if (_user!.life?.fulltime == null) continue;
        final newCalculation =
            DateTime.now().add(Duration(seconds: _user!.life!.fulltime!)).millisecondsSinceEpoch / 1000;
        final compareTimeStamps = (newCalculation - oldTimeStamp).abs().floor();
        if (compareTimeStamps > 120) {
          _cancelNotifications(ProfileNotification.life);
          _scheduleNotification(ProfileNotification.life);
          triggered = true;
          updatedTypes.add('life');
          final lifeCurrentSchedule = DateTime.now().add(Duration(seconds: _user!.life!.fulltime!));
          updatedTimes.add(formatter.format(lifeCurrentSchedule));
        }
        // DRUGS
      } else if (notification.payload!.contains('drugs')) {
        if (_user!.cooldowns?.drug == null) continue;
        final newCalculation =
            DateTime.now().add(Duration(seconds: _user!.cooldowns!.drug!)).millisecondsSinceEpoch / 1000;
        final compareTimeStamps = (newCalculation - oldTimeStamp).abs().floor();
        if (compareTimeStamps > 120) {
          _cancelNotifications(ProfileNotification.drugs);
          _scheduleNotification(ProfileNotification.drugs);
          triggered = true;
          updatedTypes.add('drugs');
          final drugsCurrentSchedule = DateTime.now().add(Duration(seconds: _user!.cooldowns!.drug!));
          updatedTimes.add(formatter.format(drugsCurrentSchedule));
        }
        // MEDICAL
      } else if (notification.payload!.contains('medical')) {
        if (_user!.cooldowns?.medical == null) continue;
        final newCalculation =
            DateTime.now().add(Duration(seconds: _user!.cooldowns!.medical!)).millisecondsSinceEpoch / 1000;
        final compareTimeStamps = (newCalculation - oldTimeStamp).abs().floor();
        if (compareTimeStamps > 120) {
          _cancelNotifications(ProfileNotification.medical);
          _scheduleNotification(ProfileNotification.medical);
          triggered = true;
          updatedTypes.add('medical');
          final medicalCurrentSchedule = DateTime.now().add(Duration(seconds: _user!.cooldowns!.medical!));
          updatedTimes.add(formatter.format(medicalCurrentSchedule));
        }
        // BOOSTER
      } else if (notification.payload!.contains('booster')) {
        if (_user!.cooldowns?.booster == null) continue;
        final newCalculation =
            DateTime.now().add(Duration(seconds: _user!.cooldowns!.booster!)).millisecondsSinceEpoch / 1000;
        final compareTimeStamps = (newCalculation - oldTimeStamp).abs().floor();
        if (compareTimeStamps > 120) {
          _cancelNotifications(ProfileNotification.booster);
          _scheduleNotification(ProfileNotification.booster);
          triggered = true;
          updatedTypes.add('booster');
          final boosterCurrentSchedule = DateTime.now().add(Duration(seconds: _user!.cooldowns!.booster!));
          updatedTimes.add(formatter.format(boosterCurrentSchedule));
        }
        // HOSPITAL AND JAIL
      } else if (notification.id == 107 || notification.id == 108) {
        final isHospital = notification.id == 107;
        final type = isHospital ? ProfileNotification.hospital : ProfileNotification.jail;
        final until = _user!.status?.until;
        if (until == null || _user!.status?.state == null) continue;
        final newTimeStamp = until - (isHospital ? _hospitalNotificationAhead : _jailNotificationAhead);
        final now = (DateTime.now().millisecondsSinceEpoch / 1000).floor();
        if (_user!.status!.state != (isHospital ? 'Hospital' : 'Jail') || newTimeStamp <= now + 1) {
          _cancelNotifications(type);
          BotToast.showText(
            text: '${isHospital ? 'Hospital' : 'Jail'} notification expired, removing!',
            textStyle: const TextStyle(fontSize: 14, color: Colors.white),
            contentColor: Colors.grey[700]!,
            duration: const Duration(seconds: 5),
            contentPadding: const EdgeInsets.all(10),
          );
          continue;
        }
        if ((newTimeStamp - oldTimeStamp).abs() > 120) {
          final releaseTime = DateTime.fromMillisecondsSinceEpoch(until * 1000);
          if (isHospital) {
            _hospitalReleaseTime = releaseTime;
          } else {
            _jailReleaseTime = releaseTime;
          }
          _cancelNotifications(type);
          _scheduleNotification(type);
          triggered = true;
          updatedTypes.add(isHospital ? 'hospital' : 'jail');
          updatedTimes.add(formatter.format(DateTime.fromMillisecondsSinceEpoch(newTimeStamp * 1000)));
        }
      }
    }

    if (triggered) {
      String thoseUpdated = '';
      for (var i = 0; i < updatedTypes.length; i++) {
        thoseUpdated += updatedTypes[i];
        thoseUpdated += ' (at ${updatedTimes[i]}';
        if (updatedTypes[i] == 'energy') {
          thoseUpdated += ' for E${_customEnergyTrigger!})';
        } else if (updatedTypes[i] == 'nerve') {
          thoseUpdated += ' for N${_customNerveTrigger!})';
        } else {
          thoseUpdated += ')';
        }
        if (i < updatedTypes.length - 1) {
          thoseUpdated += ", ";
        }
      }

      BotToast.showText(
        text: 'Some notifications have been updated: $thoseUpdated',
        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
        contentColor: Colors.grey[700]!,
        duration: const Duration(seconds: 5),
        contentPadding: const EdgeInsets.all(10),
      );
    }
  }

  String getSkillValueSafe(String slug) {
    try {
      if (_miscModel?.skills?.skillList != null) {
        final skill = _miscModel!.skills!.skillList!.firstWhere(
          (s) => s.slug == slug,
          orElse: () => throw StateError('Skill not found'),
        );

        String skillString = skill.level.toString();
        if (skillString == "100.0") skillString = "100";
        return skillString;
      }
      return "";
    } catch (e) {
      return "";
    }
  }

  void _shareMisc({String? shareType}) {
    final decimalFormat = NumberFormat("#,##0", "en_US");
    String format(num? value) => value == null ? '(error)' : decimalFormat.format(value);
    var playerString = "${_user!.name} [${_user!.playerId}]";

    String getBattle() {
      if (_miscModel!.battleStats?.total == null ||
          _miscModel!.battleStats?.strength?.value == null ||
          _miscModel!.battleStats?.defense?.value == null ||
          _miscModel!.battleStats?.speed?.value == null ||
          _miscModel!.battleStats?.dexterity?.value == null) {
        return "No battle stats available";
      }
      var battleString = "\n\nBATTLE STATS";
      battleString +=
          '\nStrength: ${decimalFormat.format(_miscModel!.battleStats!.strength!.value)} '
          '(${decimalFormat.format(_miscModel!.battleStats!.strength!.value * 100 / _miscModel!.battleStats!.total!)}%)';
      battleString +=
          '\nDefense: ${decimalFormat.format(_miscModel!.battleStats!.defense!.value)} '
          '(${decimalFormat.format(_miscModel!.battleStats!.defense!.value * 100 / _miscModel!.battleStats!.total!)}%)';
      battleString +=
          '\nSpeed: ${decimalFormat.format(_miscModel!.battleStats!.speed!.value)} '
          '(${decimalFormat.format(_miscModel!.battleStats!.speed!.value * 100 / _miscModel!.battleStats!.total!)}%)';
      battleString +=
          '\nDexterity: ${decimalFormat.format(_miscModel!.battleStats!.dexterity!.value)} '
          '(${decimalFormat.format(_miscModel!.battleStats!.dexterity!.value * 100 / _miscModel!.battleStats!.total!)}%)';
      battleString += '\n-------';
      battleString += '\nTotal: ${decimalFormat.format(_miscModel!.battleStats!.total)}';
      return battleString;
    }

    String getEffective() {
      var effectiveString = "\n\nEFFECTIVE STATS";
      effectiveString += '\n$_sharedEffStrength';
      effectiveString += '\n$_sharedEffDefense';
      effectiveString += '\n$_sharedEffSpeed';
      effectiveString += '\n$_sharedEffDexterity';
      effectiveString += '\n-------';
      effectiveString += '\n$_sharedEffTotal';
      return effectiveString;
    }

    String getWork() {
      var workString = "\n\nWORK STATS";
      workString += '\nManual labor: ${format(_miscModel!.workStats?.manualLabor)}';
      workString += '\nIntelligence: ${format(_miscModel!.workStats?.intelligence)}';
      workString += '\nEndurance: ${format(_miscModel!.workStats?.endurance)}';
      workString += '\n-------';
      workString += '\nTotal: ${format(_miscModel!.workStats?.total)}';
      return workString;
    }

    String getSkills() {
      var skillExist = false;
      var skillsString = "\n\nSKILLS";

      final hunting = getSkillValueSafe("hunting");
      final racing = getSkillValueSafe("racing");
      final reviving = getSkillValueSafe("reviving");

      if (racing.isNotEmpty) {
        skillsString += '\nRacing: $racing';
        skillExist = true;
      }
      if (reviving.isNotEmpty) {
        skillsString += '\nReviving: $reviving';
        skillExist = true;
      }
      if (hunting.isNotEmpty) {
        skillsString += '\nHunting: $hunting';
        skillExist = true;
      }
      if (!skillExist) skillsString = "";
      return skillsString;
    }

    String getCrimes() {
      var crimesExist = false;
      var crimesString = "\n\nCRIMES";

      final searchForCash = getSkillValueSafe("search_for_cash");
      final bootlegging = getSkillValueSafe("bootlegging");
      final graffiti = getSkillValueSafe("graffiti");
      final shoplifting = getSkillValueSafe("shoplifting");
      final pickpocketing = getSkillValueSafe("pickpocketing");
      final cardSkimming = getSkillValueSafe("card_skimming");
      final burglary = getSkillValueSafe("burglary");
      final hustling = getSkillValueSafe("hustling");
      final disposal = getSkillValueSafe("disposal");
      final cracking = getSkillValueSafe("cracking");
      final forgery = getSkillValueSafe("forgery");
      final scamming = getSkillValueSafe("scamming");
      final arson = getSkillValueSafe("arson");

      if (searchForCash.isNotEmpty) {
        crimesString += '\nSearch for Cash: $searchForCash';
        crimesExist = true;
      }
      if (bootlegging.isNotEmpty) {
        crimesString += '\nBootlegging: $bootlegging';
        crimesExist = true;
      }
      if (graffiti.isNotEmpty) {
        crimesString += '\nGraffiti: $graffiti';
        crimesExist = true;
      }
      if (shoplifting.isNotEmpty) {
        crimesString += '\nShoplifting: $shoplifting';
        crimesExist = true;
      }
      if (pickpocketing.isNotEmpty) {
        crimesString += '\nPickpocketing: $pickpocketing';
        crimesExist = true;
      }
      if (cardSkimming.isNotEmpty) {
        crimesString += '\nCard Skimming: $cardSkimming';
        crimesExist = true;
      }
      if (burglary.isNotEmpty) {
        crimesString += '\nBurglary: $burglary';
        crimesExist = true;
      }
      if (hustling.isNotEmpty) {
        crimesString += '\nHustling: $hustling';
        crimesExist = true;
      }
      if (disposal.isNotEmpty) {
        crimesString += '\nDisposal: $disposal';
        crimesExist = true;
      }
      if (cracking.isNotEmpty) {
        crimesString += '\nCracking: $cracking';
        crimesExist = true;
      }
      if (forgery.isNotEmpty) {
        crimesString += '\nForgery: $forgery';
        crimesExist = true;
      }
      if (scamming.isNotEmpty) {
        crimesString += '\nScamming: $scamming';
        crimesExist = true;
      }
      if (arson.isNotEmpty) {
        crimesString += '\nArson: $arson';
        crimesExist = true;
      }

      if (!crimesExist) crimesString = "";
      return crimesString;
    }

    switch (shareType) {
      case "battle":
        final battle = playerString += getBattle();
        _onShare(battle);
      //print(battle);
      case "effective":
        final effective = playerString += getEffective();
        _onShare(effective);
      //print(effective);
      case "work":
        final work = playerString += getWork();
        _onShare(work);
      //print(work);
      case "skills":
        String skills = playerString += getSkills();
        skills += getCrimes();
        _onShare(skills);
      //print(skills);
      default:
        var all = playerString;
        all += "\n\nCash: ${format(_user!.networth?["wallet"])}";
        all += "\nPoints: ${_miscModel!.money?.points ?? '(error)'}";
        all += "\n$_sharedJobPoints";
        all += getBattle();
        all += getEffective();
        all += getWork();
        all += getSkills();
        all += getCrimes();
        _onShare(all);
        //print(all);
        break;
    }
  }

  void _onShare(String shareText) async {
    await SharePlus.instance.share(
      ShareParams(
        text: shareText,
        sharePositionOrigin: Rect.fromLTWH(
          0,
          0,
          MediaQuery.of(context).size.width,
          MediaQuery.of(context).size.height / 2,
        ),
      ),
    );
  }

  Future _loadPreferences() async {
    //SharedPreferencesModel().setProfileSectionOrder([]);

    // SECTION ORDER
    final savedUserOrder = await Prefs().getProfileSectionOrder();
    // Ensures that new sections are added as high as possible
    bool sectionsModified = false;
    for (var i = 0; i < _originalSectionOrder.length; i++) {
      if (!savedUserOrder.contains(_originalSectionOrder[i])) {
        savedUserOrder.insert(i, _originalSectionOrder[i]);
        sectionsModified = true;
      }
    }
    if (sectionsModified) {
      Prefs().setProfileSectionOrder(savedUserOrder);
    }

    int normalizeAlarmAheadForIOS(int value) {
      if (!Platform.isIOS) return value;
      const allowedSeconds = <int>{20, 40, 60, 120, 300, 600, 1800, 3600, 21600};
      if (allowedSeconds.contains(value)) return value;

      switch (value) {
        case 0:
        case 1:
          return 60;
        case 2:
          return 120;
        case 5:
          return 300;
        case 10:
          return 600;
        case 30:
          return 1800;
        case 60:
          return 3600;
        case 360:
          return 21600;
        default:
          return 60;
      }
    }

    // TRAVEL
    final travel = await Prefs().getTravelNotificationType();
    final travelNotificationAhead = await Prefs().getTravelNotificationAhead();
    final travelAlarmAhead = await Prefs().getTravelAlarmAhead();
    final travelTimerAhead = await Prefs().getTravelTimerAhead();

    if (travelNotificationAhead == 'exact') {
      _travelNotificationAhead = 0;
    } else if (travelNotificationAhead == '0') {
      _travelNotificationAhead = 20;
    } else if (travelNotificationAhead == '1') {
      _travelNotificationAhead = 40;
    } else if (travelNotificationAhead == '2') {
      _travelNotificationAhead = 60;
    } else if (travelNotificationAhead == '3') {
      _travelNotificationAhead = 120;
    } else if (travelNotificationAhead == '4') {
      _travelNotificationAhead = 300;
    }

    if (Platform.isIOS) {
      if (travelAlarmAhead == 'exact') {
        _travelAlarmAhead = 0;
      } else if (travelAlarmAhead == '0' || travelAlarmAhead == '1') {
        _travelAlarmAhead = 60;
      } else if (travelAlarmAhead == '2') {
        _travelAlarmAhead = 120;
      } else if (travelAlarmAhead == '3') {
        _travelAlarmAhead = 300;
      } else if (travelAlarmAhead == '4') {
        _travelAlarmAhead = 600;
      } else {
        final parsedAlarmAhead = int.tryParse(travelAlarmAhead);
        if (parsedAlarmAhead == null) {
          _travelAlarmAhead = 60; // default to 1 minute before
        } else if (parsedAlarmAhead <= 12) {
          // Legacy minute-based values coming from Android defaults.
          _travelAlarmAhead = parsedAlarmAhead * 60;
        } else {
          // Already stored as seconds.
          _travelAlarmAhead = parsedAlarmAhead;
        }
      }
    } else {
      if (travelAlarmAhead == 'exact') {
        _travelAlarmAhead = 0;
      } else if (travelAlarmAhead == '0') {
        _travelAlarmAhead = 0;
      } else if (travelAlarmAhead == '1') {
        _travelAlarmAhead = 1;
      } else if (travelAlarmAhead == '2') {
        _travelAlarmAhead = 2;
      } else if (travelAlarmAhead == '3') {
        _travelAlarmAhead = 5;
      }
    }

    if (travelTimerAhead == 'exact') {
      _travelTimerAhead = 0;
    } else if (travelTimerAhead == '0') {
      // Time left is recalculated each 10 seconds, so we give here 20 + 10 extra, as otherwise
      // it's too tight. Worse case scenario: the user is quick and checks the travel screen when
      // there are still 25-30 seconds to go. Best case, he still has 20 seconds to spare.
      _travelTimerAhead = 30;
    } else if (travelTimerAhead == '1') {
      // Same as above but 40 + 5 seconds. Timer triggers between 35-45 seconds.
      _travelTimerAhead = 45;
    } else if (travelTimerAhead == '2') {
      _travelTimerAhead = 60;
    } else if (travelTimerAhead == '3') {
      _travelTimerAhead = 120;
    } else if (travelTimerAhead == '4') {
      _travelTimerAhead = 300;
    }
    // TRAVEL ENDS

    final energy = await Prefs().getEnergyNotificationType();
    _customEnergyTrigger = await Prefs().getEnergyNotificationValue();
    _customEnergyMaxOverride = await Prefs().getEnergyPercentageOverride();

    final nerve = await Prefs().getNerveNotificationType();
    _customNerveTrigger = await Prefs().getNerveNotificationValue();
    _customNerveMaxOverride = await Prefs().getNervePercentageOverride();

    final life = await Prefs().getLifeNotificationType();
    final drugs = await Prefs().getDrugNotificationType();
    final medical = await Prefs().getMedicalNotificationType();
    final education = await Prefs().getEducationNotificationType();
    final virus = await Prefs().getVirusNotificationType();
    final booster = await Prefs().getBoosterNotificationType();

    final hospital = await Prefs().getHospitalNotificationType();
    _hospitalNotificationAhead = await Prefs().getHospitalNotificationAhead();
    _hospitalAlarmAhead = normalizeAlarmAheadForIOS(await Prefs().getHospitalAlarmAhead());
    _hospitalTimerAhead = await Prefs().getHospitalTimerAhead();

    final jail = await Prefs().getJailNotificationType();
    _jailNotificationAhead = await Prefs().getJailNotificationAhead();
    _jailAlarmAhead = normalizeAlarmAheadForIOS(await Prefs().getJailAlarmAhead());
    _jailTimerAhead = await Prefs().getJailTimerAhead();

    final rankedWar = await Prefs().getRankedWarNotificationType();
    _rankedWarNotificationAhead = await Prefs().getRankedWarNotificationAhead();
    _rankedWarAlarmAhead = normalizeAlarmAheadForIOS(await Prefs().getRankedWarAlarmAhead());
    if (!Platform.isIOS && _rankedWarAlarmAhead == 0) {
      _rankedWarAlarmAhead = 1; // Correction from legacy shared prefs on Android
    }
    _rankedWarTimerAhead = await Prefs().getRankedWarTimerAhead();

    final raceStart = await Prefs().getRaceStartNotificationType();
    _raceStartNotificationAhead = await Prefs().getRaceStartNotificationAhead();
    _raceStartAlarmAhead = await Prefs().getRaceStartAlarmAhead();
    _raceStartTimerAhead = await Prefs().getRaceStartTimerAhead();

    _alarmSound = await Prefs().getManualAlarmSound();
    _alarmVibration = await Prefs().getManualAlarmVibration();

    _warnAboutChains = await Prefs().getWarnAboutChains();
    _showHeaderWallet = await Prefs().getShowHeaderWallet();
    _showHeaderIcons = await Prefs().getShowHeaderIcons();
    _showShortcutEditIcon = await Prefs().getShowShortcutEditIcon();
    _dedicatedTravelCard = await Prefs().getDedicatedTravelCard();
    _hideProfileFab = await Prefs().getHideProfileFab();

    if (Platform.isIOS) {
      _isAlarmKitAvailableIos = await AlarmKitServiceIos.isAvailable();
    }

    final expandEvents = await Prefs().getExpandEvents();
    final eventsNumber = await Prefs().getEventsShowNumber();
    final expandMessages = await Prefs().getExpandMessages();
    final messagesNumber = await Prefs().getMessagesShowNumber();
    final expandBasicInfo = await Prefs().getExpandBasicInfo();
    final expandNetworth = await Prefs().getExpandNetworth();

    if (!mounted) return;
    setState(() {
      _userSectionOrder = savedUserOrder;

      if (travel == '0') {
        _travelNotificationType = NotificationType.notification;
        _travelNotificationIcon = Icons.chat_bubble_outline;
      } else if (travel == '1') {
        _travelNotificationType = NotificationType.alarm;
        _travelNotificationIcon = Icons.notifications_none;
      } else if (travel == '2') {
        _travelNotificationType = NotificationType.timer;
        _travelNotificationIcon = Icons.timer_outlined;
      }

      if (energy == '0') {
        _energyNotificationType = NotificationType.notification;
        _energyNotificationIcon = Icons.chat_bubble_outline;
      } else if (energy == '1') {
        _energyNotificationType = NotificationType.alarm;
        _energyNotificationIcon = Icons.notifications_none;
      } else if (energy == '2') {
        _energyNotificationType = NotificationType.timer;
        _energyNotificationIcon = Icons.timer_outlined;
      }

      if (nerve == '0') {
        _nerveNotificationType = NotificationType.notification;
        _nerveNotificationIcon = Icons.chat_bubble_outline;
      } else if (nerve == '1') {
        _nerveNotificationType = NotificationType.alarm;
        _nerveNotificationIcon = Icons.notifications_none;
      } else if (nerve == '2') {
        _nerveNotificationType = NotificationType.timer;
        _nerveNotificationIcon = Icons.timer_outlined;
      }

      if (life == '0') {
        _lifeNotificationType = NotificationType.notification;
        _lifeNotificationIcon = Icons.chat_bubble_outline;
      } else if (life == '1') {
        _lifeNotificationType = NotificationType.alarm;
        _lifeNotificationIcon = Icons.notifications_none;
      } else if (life == '2') {
        _lifeNotificationType = NotificationType.timer;
        _lifeNotificationIcon = Icons.timer_outlined;
      }

      if (drugs == '0') {
        _drugsNotificationType = NotificationType.notification;
        _drugsNotificationIcon = Icons.chat_bubble_outline;
      } else if (drugs == '1') {
        _drugsNotificationType = NotificationType.alarm;
        _drugsNotificationIcon = Icons.notifications_none;
      } else if (drugs == '2') {
        _drugsNotificationType = NotificationType.timer;
        _drugsNotificationIcon = Icons.timer_outlined;
      }

      if (medical == '0') {
        _medicalNotificationType = NotificationType.notification;
        _medicalNotificationIcon = Icons.chat_bubble_outline;
      } else if (medical == '1') {
        _medicalNotificationType = NotificationType.alarm;
        _medicalNotificationIcon = Icons.notifications_none;
      } else if (medical == '2') {
        _medicalNotificationType = NotificationType.timer;
        _medicalNotificationIcon = Icons.timer_outlined;
      }

      if (education == '0') {
        _educationNotificationType = NotificationType.notification;
        _educationNotificationIcon = Icons.chat_bubble_outline;
      } else if (education == '1') {
        _educationNotificationType = NotificationType.alarm;
        _educationNotificationIcon = Icons.notifications_none;
      } else if (education == '2') {
        _educationNotificationType = NotificationType.timer;
        _educationNotificationIcon = Icons.timer_outlined;
      } else {
        _educationNotificationType = NotificationType.notification;
        _educationNotificationIcon = Icons.chat_bubble_outline;
      }

      if (virus == '0') {
        _virusNotificationType = NotificationType.notification;
        _virusNotificationIcon = Icons.chat_bubble_outline;
      } else if (virus == '1') {
        _virusNotificationType = NotificationType.alarm;
        _virusNotificationIcon = Icons.notifications_none;
      } else if (virus == '2') {
        _virusNotificationType = NotificationType.timer;
        _virusNotificationIcon = Icons.timer_outlined;
      } else {
        _virusNotificationType = NotificationType.notification;
        _virusNotificationIcon = Icons.chat_bubble_outline;
      }

      if (booster == '0') {
        _boosterNotificationType = NotificationType.notification;
        _boosterNotificationIcon = Icons.chat_bubble_outline;
      } else if (booster == '1') {
        _boosterNotificationType = NotificationType.alarm;
        _boosterNotificationIcon = Icons.notifications_none;
      } else if (booster == '2') {
        _boosterNotificationType = NotificationType.timer;
        _boosterNotificationIcon = Icons.timer_outlined;
      }

      if (hospital == '0') {
        _hospitalNotificationType = NotificationType.notification;
        _hospitalNotificationIcon = Icons.chat_bubble_outline;
      } else if (hospital == '1') {
        _hospitalNotificationType = NotificationType.alarm;
        _hospitalNotificationIcon = Icons.notifications_none;
      } else if (hospital == '2') {
        _hospitalNotificationType = NotificationType.timer;
        _hospitalNotificationIcon = Icons.timer_outlined;
      }

      if (jail == '0') {
        _jailNotificationType = NotificationType.notification;
        _jailNotificationIcon = Icons.chat_bubble_outline;
      } else if (jail == '1') {
        _jailNotificationType = NotificationType.alarm;
        _jailNotificationIcon = Icons.notifications_none;
      } else if (jail == '2') {
        _jailNotificationType = NotificationType.timer;
        _jailNotificationIcon = Icons.timer_outlined;
      }

      if (rankedWar == '0') {
        _rankedWarNotificationType = NotificationType.notification;
        _rankedWarNotificationIcon = Icons.chat_bubble_outline;
      } else if (rankedWar == '1') {
        _rankedWarNotificationType = NotificationType.alarm;
        _rankedWarNotificationIcon = Icons.notifications_none;
      } else if (rankedWar == '2') {
        _rankedWarNotificationType = NotificationType.timer;
        _rankedWarNotificationIcon = Icons.timer_outlined;
      }

      if (raceStart == '0') {
        _raceStartNotificationType = NotificationType.notification;
        _raceStartNotificationIcon = Icons.chat_bubble_outline;
      } else if (raceStart == '1') {
        _raceStartNotificationType = NotificationType.alarm;
        _raceStartNotificationIcon = Icons.notifications_none;
      } else if (raceStart == '2') {
        _raceStartNotificationType = NotificationType.timer;
        _raceStartNotificationIcon = Icons.timer_outlined;
      }

      _eventsExpController.expanded = expandEvents;
      _eventsShowNumber = eventsNumber;
      _messagesExpController.expanded = expandMessages;
      _messagesShowNumber = messagesNumber;
      _basicInfoExpController.expanded = expandBasicInfo;
      _networthExpController.expanded = expandNetworth;
      _profileApi.setShowNumbers(messagesNumber, eventsNumber);

      if (Platform.isIOS) {
        if (_travelNotificationType == NotificationType.timer) {
          _travelNotificationType = NotificationType.alarm;
          _travelNotificationIcon = Icons.notifications_none;
        }
        if (_energyNotificationType == NotificationType.timer) {
          _energyNotificationType = NotificationType.alarm;
          _energyNotificationIcon = Icons.notifications_none;
        }
        if (_nerveNotificationType == NotificationType.timer) {
          _nerveNotificationType = NotificationType.alarm;
          _nerveNotificationIcon = Icons.notifications_none;
        }
        if (_lifeNotificationType == NotificationType.timer) {
          _lifeNotificationType = NotificationType.alarm;
          _lifeNotificationIcon = Icons.notifications_none;
        }
        if (_drugsNotificationType == NotificationType.timer) {
          _drugsNotificationType = NotificationType.alarm;
          _drugsNotificationIcon = Icons.notifications_none;
        }
        if (_medicalNotificationType == NotificationType.timer) {
          _medicalNotificationType = NotificationType.alarm;
          _medicalNotificationIcon = Icons.notifications_none;
        }
        if (_boosterNotificationType == NotificationType.timer) {
          _boosterNotificationType = NotificationType.alarm;
          _boosterNotificationIcon = Icons.notifications_none;
        }
        if (_hospitalNotificationType == NotificationType.timer) {
          _hospitalNotificationType = NotificationType.alarm;
          _hospitalNotificationIcon = Icons.notifications_none;
        }
        if (_jailNotificationType == NotificationType.timer) {
          _jailNotificationType = NotificationType.alarm;
          _jailNotificationIcon = Icons.notifications_none;
        }
        if (_rankedWarNotificationType == NotificationType.timer) {
          _rankedWarNotificationType = NotificationType.alarm;
          _rankedWarNotificationIcon = Icons.notifications_none;
        }
        if (_raceStartNotificationType == NotificationType.timer) {
          _raceStartNotificationType = NotificationType.alarm;
          _raceStartNotificationIcon = Icons.notifications_none;
        }

        // If AlarmKit is not available (iOS < 26), normalize alarm to notification
        if (!_isAlarmKitAvailableIos) {
          if (_travelNotificationType == NotificationType.alarm) {
            _travelNotificationType = NotificationType.notification;
            _travelNotificationIcon = Icons.chat_bubble_outline;
          }
          if (_energyNotificationType == NotificationType.alarm) {
            _energyNotificationType = NotificationType.notification;
            _energyNotificationIcon = Icons.chat_bubble_outline;
          }
          if (_nerveNotificationType == NotificationType.alarm) {
            _nerveNotificationType = NotificationType.notification;
            _nerveNotificationIcon = Icons.chat_bubble_outline;
          }
          if (_lifeNotificationType == NotificationType.alarm) {
            _lifeNotificationType = NotificationType.notification;
            _lifeNotificationIcon = Icons.chat_bubble_outline;
          }
          if (_drugsNotificationType == NotificationType.alarm) {
            _drugsNotificationType = NotificationType.notification;
            _drugsNotificationIcon = Icons.chat_bubble_outline;
          }
          if (_medicalNotificationType == NotificationType.alarm) {
            _medicalNotificationType = NotificationType.notification;
            _medicalNotificationIcon = Icons.chat_bubble_outline;
          }
          if (_boosterNotificationType == NotificationType.alarm) {
            _boosterNotificationType = NotificationType.notification;
            _boosterNotificationIcon = Icons.chat_bubble_outline;
          }
          if (_hospitalNotificationType == NotificationType.alarm) {
            _hospitalNotificationType = NotificationType.notification;
            _hospitalNotificationIcon = Icons.chat_bubble_outline;
          }
          if (_jailNotificationType == NotificationType.alarm) {
            _jailNotificationType = NotificationType.notification;
            _jailNotificationIcon = Icons.chat_bubble_outline;
          }
          if (_rankedWarNotificationType == NotificationType.alarm) {
            _rankedWarNotificationType = NotificationType.notification;
            _rankedWarNotificationIcon = Icons.chat_bubble_outline;
          }
          if (_raceStartNotificationType == NotificationType.alarm) {
            _raceStartNotificationType = NotificationType.notification;
            _raceStartNotificationIcon = Icons.chat_bubble_outline;
          }
        }
      }
    });
  }

  Future<void> _setAlarm(ProfileNotification profileNotification, String alarmSetString, bool percentageError) async {
    bool moreThan24Hours = false;
    int? hour;
    int? minute;
    String? message;
    DateTime? alarmDateTime;
    final descriptor = AlarmKitServiceIos.profileDescriptor(profileNotification.string ?? '');

    DateTime currentTime = DateTime.now();

    final bool isIOS = Platform.isIOS;

    switch (profileNotification) {
      case ProfileNotification.travel:
        final alarmTime = _travelArrivalTime.add(
          Platform.isIOS ? Duration(seconds: -_travelAlarmAhead) : Duration(minutes: -_travelAlarmAhead),
        );
        hour = alarmTime.hour;
        minute = alarmTime.minute;
        message = isIOS ? 'Travel' : 'Torn PDA Travel';
        alarmDateTime = alarmTime;
        Duration difference = currentTime.difference(alarmTime);
        moreThan24Hours = difference.inMinutes.abs() > 1439;
      case ProfileNotification.energy:
        hour = _energyNotificationTime!.hour;
        minute = _energyNotificationTime!.minute;
        message = isIOS ? 'Energy' : 'Torn PDA Energy';
        alarmDateTime = _energyNotificationTime;
        Duration difference = currentTime.difference(_energyNotificationTime!);
        moreThan24Hours = difference.inMinutes.abs() > 1439;
      case ProfileNotification.nerve:
        hour = _nerveNotificationTime!.hour;
        minute = _nerveNotificationTime!.minute;
        message = isIOS ? 'Nerve' : 'Torn PDA Nerve';
        alarmDateTime = _nerveNotificationTime;
        Duration difference = currentTime.difference(_nerveNotificationTime!);
        moreThan24Hours = difference.inMinutes.abs() > 1439;
      case ProfileNotification.life:
        hour = _lifeNotificationTime!.hour;
        minute = _lifeNotificationTime!.minute;
        message = isIOS ? 'Life' : 'Torn PDA Life';
        alarmDateTime = _lifeNotificationTime;
        Duration difference = currentTime.difference(_lifeNotificationTime!);
        moreThan24Hours = difference.inMinutes.abs() > 1439;
      case ProfileNotification.drugs:
        hour = _drugsNotificationTime!.hour;
        minute = _drugsNotificationTime!.minute;
        message = isIOS ? 'Drugs CD' : 'Torn PDA Drugs';
        alarmDateTime = _drugsNotificationTime;
        Duration difference = currentTime.difference(_drugsNotificationTime!);
        moreThan24Hours = difference.inMinutes.abs() > 1439;
      case ProfileNotification.medical:
        hour = _medicalNotificationTime!.hour;
        minute = _medicalNotificationTime!.minute;
        message = isIOS ? 'Medical CD' : 'Torn PDA Medical';
        alarmDateTime = _medicalNotificationTime;
        Duration difference = currentTime.difference(_medicalNotificationTime!);
        moreThan24Hours = difference.inMinutes.abs() > 1439;
      case ProfileNotification.booster:
        hour = _boosterNotificationTime!.hour;
        minute = _boosterNotificationTime!.minute;
        message = isIOS ? 'Booster CD' : 'Torn PDA Booster';
        alarmDateTime = _boosterNotificationTime;
        Duration difference = currentTime.difference(_boosterNotificationTime!);
        moreThan24Hours = difference.inMinutes.abs() > 1439;
      case ProfileNotification.hospital:
        final alarmTime = _hospitalReleaseTime.add(
          Platform.isIOS ? Duration(seconds: -_hospitalAlarmAhead) : Duration(minutes: -_hospitalAlarmAhead),
        );
        hour = alarmTime.hour;
        minute = alarmTime.minute;
        message = isIOS ? 'Hospital' : 'Torn PDA Hospital';
        alarmDateTime = alarmTime;
        Duration difference = currentTime.difference(alarmTime);
        moreThan24Hours = difference.inMinutes.abs() > 1439;
      case ProfileNotification.jail:
        final alarmTime = _jailReleaseTime.add(
          Platform.isIOS ? Duration(seconds: -_jailAlarmAhead) : Duration(minutes: -_jailAlarmAhead),
        );
        hour = alarmTime.hour;
        minute = alarmTime.minute;
        message = isIOS ? 'Jail' : 'Torn PDA Jail';
        alarmDateTime = alarmTime;
        Duration difference = currentTime.difference(alarmTime);
        moreThan24Hours = difference.inMinutes.abs() > 1439;
      case ProfileNotification.rankedWar:
        final alarmTime = _rankedWarTime.add(
          Platform.isIOS ? Duration(seconds: -_rankedWarAlarmAhead) : Duration(minutes: -_rankedWarAlarmAhead),
        );
        hour = alarmTime.hour;
        minute = alarmTime.minute;
        message = isIOS ? 'Ranked War' : 'Torn PDA War';
        alarmDateTime = alarmTime;
        Duration difference = currentTime.difference(alarmTime);
        moreThan24Hours = difference.inMinutes.abs() > 1439;
      case ProfileNotification.raceStart:
        final alarmTime = _raceStartTime.add(Duration(minutes: -_raceStartAlarmAhead));
        hour = alarmTime.hour;
        minute = alarmTime.minute;
        message = isIOS ? 'Race Start' : 'Torn PDA Race Start';
        alarmDateTime = alarmTime;
        Duration difference = currentTime.difference(alarmTime);
        moreThan24Hours = difference.inMinutes.abs() > 1439;
      case ProfileNotification.education:
        if (_educationNotificationTime != null) {
          hour = _educationNotificationTime!.hour;
          minute = _educationNotificationTime!.minute;
          alarmDateTime = _educationNotificationTime;
          Duration difference = currentTime.difference(_educationNotificationTime!);
          moreThan24Hours = difference.inMinutes.abs() > 1439;
        } else {
          hour = currentTime.hour;
          minute = currentTime.minute;
          alarmDateTime = currentTime;
          moreThan24Hours = false;
        }
        message = isIOS ? 'Education' : 'Torn PDA Education';
      case ProfileNotification.virus:
        if (_virusNotificationTime != null) {
          hour = _virusNotificationTime!.hour;
          minute = _virusNotificationTime!.minute;
          alarmDateTime = _virusNotificationTime;
          Duration difference = currentTime.difference(_virusNotificationTime!);
          moreThan24Hours = difference.inMinutes.abs() > 1439;
        } else {
          hour = currentTime.hour;
          minute = currentTime.minute;
          alarmDateTime = currentTime;
          moreThan24Hours = false;
        }
        message = isIOS ? 'Virus' : 'Torn PDA Virus';
    }

    // Debug
    if (debugQuickProfileAlerts && kDebugMode) {
      alarmDateTime = DateTime.now().add(Duration(seconds: debugQuickProfileLeadSeconds));
      hour = alarmDateTime.hour;
      minute = alarmDateTime.minute;
      moreThan24Hours = true;
      log('Quick profile alert: alarm moved to $alarmDateTime, forcing the long wait branch');
    }

    // Beyond 24 hours the Android clock cannot hold the date, so Torn PDA sounds the alarm itself
    // AlarmKit takes any date, so iOS never needs this
    if (moreThan24Hours && Platform.isAndroid) {
      if (alarmDateTime == null) return;
      await assessExactAlarmsPermissionsAndroid(context, _settingsProvider!);
      await scheduleAlarmGradeNotificationAndroid(
        notificationId: 1000 + profileNotification.index,
        channelName: 'Profile alarms',
        channelDescription: 'Manual alarms for profile timers longer than 24 hours',
        title: message,
        body: _settingsProvider!.discreetAt(alarmDateTime) ? " " : 'Your wait is over!',
        targetTime: alarmDateTime,
        payload: descriptor.payload,
        sound: 'slow_spring_board',
        playSound: _alarmSound,
        vibrate: _alarmVibration,
      );

      BotToast.showText(
        text: '$alarmSetString (activated by Torn PDA, as it is over 24 hours away)',
        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
        contentColor: percentageError
            ? _themeProvider!.getTextColor(Colors.red)
            : _themeProvider!.getTextColor(Colors.green),
        duration: const Duration(seconds: 5),
        contentPadding: const EdgeInsets.all(10),
      );
      return;
    }

    if (Platform.isIOS) {
      if (alarmDateTime == null) return;
      final available = await AlarmKitServiceIos.isAvailable();
      if (!available) {
        BotToast.showText(
          text: 'Alarms are not available on this iOS device!',
          textStyle: const TextStyle(fontSize: 14, color: Colors.white),
          contentColor: _themeProvider!.getTextColor(Colors.red),
          duration: const Duration(seconds: 5),
          contentPadding: const EdgeInsets.all(10),
        );
        return;
      }

      try {
        await AlarmKitServiceIos.setAlarm(
          targetTime: alarmDateTime,
          label: message,
          id: descriptor.alarmId,
          metadata: AlarmKitServiceIos.buildMetadata(
            alarmId: descriptor.alarmId,
            context: descriptor.context,
            details:
                'Triggers at ${TimeFormatter(inputTime: alarmDateTime, timeFormatSetting: _settingsProvider!.currentTimeFormat, timeZoneSetting: _settingsProvider!.currentTimeZone).formatHourWithDaysElapsed()}',
            payload: descriptor.payload,
            timeMillis: alarmDateTime.millisecondsSinceEpoch,
          ),
        );
      } catch (e) {
        BotToast.showText(
          text: 'Could not schedule alarm!',
          textStyle: const TextStyle(fontSize: 14, color: Colors.white),
          contentColor: _themeProvider!.getTextColor(Colors.red),
          duration: const Duration(seconds: 5),
          contentPadding: const EdgeInsets.all(10),
        );
        return;
      }
      await _refreshActiveAlarmKitIds();
      return;
    }

    BotToast.showText(
      text: alarmSetString,
      textStyle: const TextStyle(fontSize: 14, color: Colors.white),
      contentColor: percentageError
          ? _themeProvider!.getTextColor(Colors.red)
          : _themeProvider!.getTextColor(Colors.green),
      duration: const Duration(seconds: 5),
      contentPadding: const EdgeInsets.all(10),
    );

    // Travel sound and vibration is configured from the travel section
    String thisSound;
    if (profileNotification == ProfileNotification.travel) {
      if (_alarmSound) {
        thisSound = '';
      } else {
        thisSound = 'silent';
      }
    } else {
      if (_alarmSound) {
        thisSound = '';
      } else {
        thisSound = 'silent';
      }
    }

    bool alarmVibration;
    if (profileNotification == ProfileNotification.travel) {
      if (_alarmVibration) {
        alarmVibration = true;
      } else {
        alarmVibration = false;
      }
    } else {
      if (_alarmVibration) {
        alarmVibration = true;
      } else {
        alarmVibration = false;
      }
    }

    final AndroidIntent intent = AndroidIntent(
      action: 'android.intent.action.SET_ALARM',
      arguments: <String, dynamic>{
        'android.intent.extra.alarm.HOUR': hour,
        'android.intent.extra.alarm.MINUTES': minute,
        'android.intent.extra.alarm.SKIP_UI': true,
        'android.intent.extra.alarm.VIBRATE': alarmVibration,
        'android.intent.extra.alarm.RINGTONE': thisSound,
        'android.intent.extra.alarm.MESSAGE': _settingsProvider!.discreetAt(alarmDateTime!)
            ? _getDiscreetAlarmMessage(profileNotification)
            : message,
      },
    );
    intent.launch();
  }

  void _setTimer(ProfileNotification profileNotification) {
    if (Platform.isIOS) {
      BotToast.showText(
        text: 'Timers are not supported on iOS',
        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
        contentColor: _themeProvider!.getTextColor(Colors.red),
        duration: const Duration(seconds: 5),
        contentPadding: const EdgeInsets.all(10),
      );
      return;
    }

    int? totalSeconds;
    String? message;

    switch (profileNotification) {
      case ProfileNotification.travel:
        totalSeconds = _travelArrivalTime.difference(DateTime.now()).inSeconds - _travelTimerAhead;
        message = 'Torn PDA Travel';
      case ProfileNotification.energy:
        totalSeconds = _energyNotificationTime!.difference(DateTime.now()).inSeconds;
        message = 'Torn PDA Energy';
      case ProfileNotification.nerve:
        totalSeconds = _nerveNotificationTime!.difference(DateTime.now()).inSeconds;
        message = 'Torn PDA Nerve';
      case ProfileNotification.life:
        totalSeconds = _lifeNotificationTime!.difference(DateTime.now()).inSeconds;
        message = 'Torn PDA Life';
      case ProfileNotification.drugs:
        totalSeconds = _drugsNotificationTime!.difference(DateTime.now()).inSeconds;
        message = 'Torn PDA Drugs';
      case ProfileNotification.medical:
        totalSeconds = _medicalNotificationTime!.difference(DateTime.now()).inSeconds;
        message = 'Torn PDA Medical';
      case ProfileNotification.booster:
        totalSeconds = _boosterNotificationTime!.difference(DateTime.now()).inSeconds;
        message = 'Torn PDA Booster';
      case ProfileNotification.hospital:
        totalSeconds = _hospitalReleaseTime.difference(DateTime.now()).inSeconds - _hospitalTimerAhead;
        message = 'Torn PDA Hospital';
      case ProfileNotification.jail:
        totalSeconds = _jailReleaseTime.difference(DateTime.now()).inSeconds - _jailTimerAhead;
        message = 'Torn PDA Jail';
      case ProfileNotification.rankedWar:
        totalSeconds = _rankedWarTime.difference(DateTime.now()).inSeconds - _rankedWarTimerAhead;
        message = 'Torn PDA War';
      case ProfileNotification.raceStart:
        totalSeconds = _raceStartTime.difference(DateTime.now()).inSeconds - _raceStartTimerAhead;
        message = 'Torn PDA Race Start';
      case ProfileNotification.education:
        totalSeconds = _educationNotificationTime?.difference(DateTime.now()).inSeconds ?? 0;
        message = 'Torn PDA Education';
      case ProfileNotification.virus:
        totalSeconds = _virusNotificationTime?.difference(DateTime.now()).inSeconds ?? 0;
        message = 'Torn PDA Virus';
    }

    // SET_TIMER is capped at 86400 seconds, same limit the alarm path already enforces
    if (totalSeconds > 86400) {
      BotToast.showText(
        text: "Timers can't be set for a period longer than 24 hours!",
        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
        contentColor: _themeProvider!.getTextColor(Colors.red),
        duration: const Duration(seconds: 5),
        contentPadding: const EdgeInsets.all(10),
      );
      return;
    }

    final timerEnd = DateTime.now().add(Duration(seconds: totalSeconds));
    final AndroidIntent intent = AndroidIntent(
      action: 'android.intent.action.SET_TIMER',
      arguments: <String, dynamic>{
        'android.intent.extra.alarm.LENGTH': totalSeconds,
        'android.intent.extra.alarm.SKIP_UI': true,
        'android.intent.extra.alarm.MESSAGE': _settingsProvider!.discreetAt(timerEnd)
            ? _getDiscreetTimerMessage(profileNotification)
            : message,
      },
    );
    intent.launch();
  }

  String _getDiscreetAlarmMessage(ProfileNotification profileNotification) {
    switch (profileNotification) {
      case ProfileNotification.travel:
        return "T";
      case ProfileNotification.energy:
        return "E";
      case ProfileNotification.nerve:
        return "N";
      case ProfileNotification.life:
        return "Lf";
      case ProfileNotification.drugs:
        return "D";
      case ProfileNotification.medical:
        return "Med";
      case ProfileNotification.booster:
        return "B";
      case ProfileNotification.hospital:
        return "H";
      case ProfileNotification.jail:
        return "J";
      case ProfileNotification.rankedWar:
        return "W";
      case ProfileNotification.raceStart:
        return "R";
      case ProfileNotification.education:
        return "Edu";
      case ProfileNotification.virus:
        return "Vir";
    }
  }

  String _getDiscreetTimerMessage(ProfileNotification profileNotification) {
    switch (profileNotification) {
      case ProfileNotification.travel:
        return "T";
      case ProfileNotification.energy:
        return "E";
      case ProfileNotification.nerve:
        return "N";
      case ProfileNotification.life:
        return "Lf";
      case ProfileNotification.drugs:
        return "D";
      case ProfileNotification.medical:
        return "Med";
      case ProfileNotification.booster:
        return "B";
      case ProfileNotification.hospital:
        return "H";
      case ProfileNotification.jail:
        return "J";
      case ProfileNotification.rankedWar:
        return "W";
      case ProfileNotification.raceStart:
        return "R";
      case ProfileNotification.education:
        return "Edu";
      case ProfileNotification.virus:
        return "Vir";
    }
  }

  Future<void> _callBackFromNotificationOptions() async {
    await _loadPreferences();
    _checkIfNotificationsAreCurrent();
  }

  Future<void> _openWalletDialog() {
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
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                          child: ElevatedButton(
                            child: Row(
                              children: [
                                Image.asset(
                                  'images/icons/home/vault.png',
                                  width: 15,
                                  height: 15,
                                  color: Colors.white70,
                                ),
                                const SizedBox(width: 15),
                                const Text("Personal vault"),
                              ],
                            ),
                            onPressed: () async {
                              const url = "https://www.torn.com/properties.php#/p=options&tab=vault";
                              Navigator.of(context).pop();
                              _launchBrowser(url: url, shortTap: true);
                            },
                            onLongPress: () async {
                              const url = "https://www.torn.com/properties.php#/p=options&tab=vault";
                              Navigator.of(context).pop();
                              _launchBrowser(url: url, shortTap: false);
                            },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                          child: ElevatedButton(
                            child: Row(
                              children: [
                                Image.asset('images/icons/faction.png', width: 15, height: 15, color: Colors.white70),
                                const SizedBox(width: 15),
                                const Text("Faction vault"),
                              ],
                            ),
                            onPressed: () async {
                              const url = 'https://www.torn.com/factions.php?step=your#/tab=armoury';
                              Navigator.of(context).pop();
                              _launchBrowser(url: url, shortTap: true);
                            },
                            onLongPress: () async {
                              const url = "https://www.torn.com/factions.php?step=your#/tab=armoury";
                              Navigator.of(context).pop();
                              _launchBrowser(url: url, shortTap: false);
                            },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                          child: ElevatedButton(
                            child: Row(
                              children: [
                                Image.asset('images/icons/home/job.png', width: 15, height: 15, color: Colors.white70),
                                const SizedBox(width: 15),
                                const Text("Company vault"),
                              ],
                            ),
                            onPressed: () async {
                              const url = 'https://www.torn.com/companies.php#/option=funds';
                              Navigator.of(context).pop();
                              _launchBrowser(url: url, shortTap: true);
                            },
                            onLongPress: () async {
                              const url = "https://www.torn.com/companies.php#/option=funds";
                              Navigator.of(context).pop();
                              _launchBrowser(url: url, shortTap: false);
                            },
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          child: const Text("Cancel"),
                          onPressed: () {
                            Navigator.of(context).pop();
                          },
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
                      child: const SizedBox(height: 34, width: 34, child: Icon(MdiIcons.cash100, color: Colors.green)),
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

  Future<void> _showLifeBarDialog(BuildContext ctx, {bool longPress = false}) {
    return showDialog<void>(
      context: ctx,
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
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                          child: ElevatedButton(
                            child: const Row(children: [Icon(Icons.person), SizedBox(width: 15), Text("Inventory")]),
                            onPressed: () async {
                              const url = "https://www.torn.com/item.php#medical-items";
                              if (longPress) {
                                Navigator.of(context).pop();
                                _launchBrowser(url: url, shortTap: false);
                              } else {
                                Navigator.of(context).pop();
                                _launchBrowser(url: url, shortTap: true);
                              }
                            },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                          child: ElevatedButton(
                            child: Row(
                              children: [
                                Image.asset('images/icons/faction.png', width: 25, height: 15, color: Colors.white70),
                                const SizedBox(width: 15),
                                const Text("Faction"),
                              ],
                            ),
                            onPressed: () async {
                              const url =
                                  'https://www.torn.com/factions.php?step=your#/tab=armoury&start=0&sub=medical';
                              if (longPress) {
                                Navigator.of(context).pop();
                                _launchBrowser(url: url, shortTap: false);
                              } else {
                                Navigator.of(context).pop();
                                _launchBrowser(url: url, shortTap: true);
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          child: const Text("Cancel"),
                          onPressed: () {
                            Navigator.of(context).pop();
                          },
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
                        child: Icon(MdiIcons.hospitalBox, color: Colors.red),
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

  Widget _jobPoints() {
    final userJob = _user?.job;
    final jobData = _miscModel?.jobpoints;
    final companyJobPoints = jobData?.companies;
    final personalJobPoints = jobData?.jobs;

    if (userJob == null || personalJobPoints == null || companyJobPoints == null) {
      return const SizedBox.shrink();
    }

    int currentPoints = 0;
    bool unemployed = false;

    if (userJob.companyId == 0) {
      if (userJob.job?.toLowerCase() == 'none') {
        unemployed = true;
      } else {
        switch (userJob.job?.toLowerCase()) {
          case 'army':
            currentPoints = personalJobPoints.army ?? 0;
            break;
          case 'medical':
            currentPoints = personalJobPoints.medical ?? 0;
            break;
          case 'casino':
            currentPoints = personalJobPoints.casino ?? 0;
            break;
          case 'education':
            currentPoints = personalJobPoints.education ?? 0;
            break;
          case 'law':
            currentPoints = personalJobPoints.law ?? 0;
            break;
          case 'grocer':
            currentPoints = personalJobPoints.grocer ?? 0;
            break;
          default:
            currentPoints = 0;
        }
      }
    } else {
      final companyKey = int.tryParse(userJob.companyType.toString());
      if (companyKey != null) {
        final currentCompany = companyJobPoints.firstWhereOrNull((company) => company.company.id == companyKey);
        if (currentCompany != null) {
          currentPoints = currentCompany.points;
        }
      }
    }

    final headerString = unemployed ? 'Unemployed' : '$currentPoints job point${currentPoints == 1 ? '' : 's'}';

    _sharedJobPoints = headerString;

    return Row(
      children: [
        Semantics(
          label: "Open job points dialog",
          child: GestureDetector(
            onLongPress: () {
              _launchBrowser(url: 'https://www.torn.com/companies.php', shortTap: false);
            },
            onTap: () => _launchBrowser(url: 'https://www.torn.com/companies.php', shortTap: true),
            child: Icon(Icons.work, color: Colors.brown[300], size: 23),
          ),
        ),
        const SizedBox(width: 6),
        Semantics(
          label: headerString,
          child: SelectionArea(child: Text(headerString)),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: () => showDialog(
            useRootNavigator: false,
            context: context,
            barrierDismissible: true,
            builder: (_) => JobPointsDialog(
              currentType: userJob.companyType,
              currentPoints: currentPoints,
              jobpoints: jobData,
              job: userJob,
              unemployed: unemployed,
            ),
          ),
          child: const Icon(Icons.info_outline, size: 20),
        ),
      ],
    );
  }

  Widget _companyAddictionWidget() {
    try {
      if (_companyAddiction == null) return const SizedBox.shrink();

      Color? c = _themeProvider!.mainText;
      if (_companyAddiction! < -1) c = _themeProvider!.getTextColor(Colors.orange[700]);
      if (_companyAddiction! < -12) c = _themeProvider!.getTextColor(Colors.red[700]);

      return Padding(
        padding: const EdgeInsets.only(left: 2),
        child: Semantics(
          container: true,
          label: "Company addition is $_companyAddiction",
          child: Row(
            children: [
              Image.asset('images/icons/chart_down.png', height: 18, color: Colors.brown[300]),
              const SizedBox(width: 9),
              const Text("Company Addiction: "),
              Text("$_companyAddiction", style: TextStyle(color: c)),
            ],
          ),
        ),
      );
    } catch (e) {
      return const SizedBox.shrink();
    }
  }

  Widget _flagImage() {
    String flagFile;
    switch (_user!.travel?.destination) {
      case "Torn":
        flagFile = 'images/flags/travel/torn.png';
      case "Argentina":
        flagFile = 'images/flags/stock/argentina.png';
      case "Canada":
        flagFile = 'images/flags/stock/canada.png';
      case "Cayman Islands":
        flagFile = 'images/flags/stock/cayman.png';
      case "China":
        flagFile = 'images/flags/stock/china.png';
      case "Hawaii":
        flagFile = 'images/flags/stock/hawaii.png';
      case "Japan":
        flagFile = 'images/flags/stock/japan.png';
      case "Mexico":
        flagFile = 'images/flags/stock/mexico.png';
      case "South Africa":
        flagFile = 'images/flags/stock/south-africa.png';
      case "Switzerland":
        flagFile = 'images/flags/stock/switzerland.png';
      case "UAE":
        flagFile = 'images/flags/stock/uae.png';
      case "United Kingdom":
        flagFile = 'images/flags/stock/uk.png';
      default:
        return const SizedBox.shrink();
    }

    return Image(image: AssetImage(flagFile), height: 30, width: 40);
  }

  String _flagBallAsset() {
    final description = _user!.status?.description ?? '';
    switch (_user!.travel?.destination) {
      case "Torn":
        if (description.contains("to Torn from Argentina")) {
          return 'images/flags/ball/ball_argentina.png';
        } else if (description.contains("to Torn from Canada")) {
          return 'images/flags/ball/ball_canada.png';
        } else if (description.contains("to Torn from Cayman Islands")) {
          return 'images/flags/ball/ball_cayman.png';
        } else if (description.contains("to Torn from China")) {
          return 'images/flags/ball/ball_china.png';
        } else if (description.contains("to Torn from Hawaii")) {
          return 'images/flags/ball/ball_hawaii.png';
        } else if (description.contains("to Torn from Japan")) {
          return 'images/flags/ball/ball_japan.png';
        } else if (description.contains("to Torn from Mexico")) {
          return 'images/flags/ball/ball_mexico.png';
        } else if (description.contains("to Torn from South Africa")) {
          return 'images/flags/ball/ball_south-africa.png';
        } else if (description.contains("to Torn from Switzerland")) {
          return 'images/flags/ball/ball_switzerland.png';
        } else if (description.contains("to Torn from UAE")) {
          return 'images/flags/ball/ball_uae.png';
        } else if (description.contains("to Torn from United Kingdom")) {
          return 'images/flags/ball/ball_uk.png';
        } else {
          return '';
        }
      case "Argentina":
        return 'images/flags/ball/ball_argentina.png';
      case "Canada":
        return 'images/flags/ball/ball_canada.png';
      case "Cayman Islands":
        return 'images/flags/ball/ball_cayman.png';
      case "China":
        return 'images/flags/ball/ball_china.png';
      case "Hawaii":
        return 'images/flags/ball/ball_hawaii.png';
      case "Japan":
        return 'images/flags/ball/ball_japan.png';
      case "Mexico":
        return 'images/flags/ball/ball_mexico.png';
      case "South Africa":
        return 'images/flags/ball/ball_south-africa.png';
      case "Switzerland":
        return 'images/flags/ball/ball_switzerland.png';
      case "UAE":
        return 'images/flags/ball/ball_uae.png';
      case "United Kingdom":
        return 'images/flags/ball/ball_uk.png';
    }
    return '';
  }

  bool get _showTicker =>
      _settingsProvider!.factionTickerInProfile && _factionHeadlines != null && (_user?.faction?.factionId ?? 0) > 0;

  ({List<ChatFactionHeadline> top, List<ChatFactionHeadline>? inPlace}) _splitTicker(DateTime now) {
    return splitHeadlines(
      _factionHeadlines!,
      now,
      onlyUrgent: _settingsProvider!.factionTickerOnlyUrgent,
      urgentOnTop: _settingsProvider!.factionTickerUrgentOnTop,
      hidden: _profileApi.hiddenHeadlines,
    );
  }

  Widget _urgentStrip() {
    return HeadlinesClock(
      headlines: _factionHeadlines!,
      builder: (now) {
        final urgent = _splitTicker(now).top;
        if (urgent.isEmpty) return const SizedBox.shrink();
        return UrgentHeadlinesStrip(
          headlines: urgent,
          now: now,
          themeProvider: _themeProvider!,
          openUrl: (url, shortTap) => _launchBrowser(url: url, shortTap: shortTap),
          onHide: _profileApi.hideHeadline,
        );
      },
    );
  }

  Widget _tickerCard() {
    return HeadlinesClock(
      headlines: _factionHeadlines!,
      builder: (now) {
        final headlines = _splitTicker(now).inPlace;
        if (headlines == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 5, 20, 5),
          child: FactionTickerCard(
            headlines: headlines,
            now: now,
            themeProvider: _themeProvider!,
            openUrl: (url, shortTap) => _launchBrowser(url: url, shortTap: shortTap),
            onHide: _profileApi.hideHeadline,
          ),
        );
      },
    );
  }

  List<Widget> _returnSections() {
    final sectionSort = <Widget>[];

    for (final section in _userSectionOrder!) {
      if (section == "Shortcuts" && _settingsProvider!.shortcutsEnabledProfile) {
        sectionSort.add(_paddedSection(section, _shortcutsCarrousel));
      } else if (section == "Status") {
        sectionSort.add(_paddedSection(section, _playerStatus));
      } else if (section == "Travel" && _dedicatedTravelCard) {
        sectionSort.add(_paddedSection(section, _travelCard));
      } else if (section == "Bars") {
        sectionSort.add(_paddedSection(section, _basicBars));
      } else if (section == "Cooldowns") {
        sectionSort.add(_paddedSection(section, _coolDowns));
      } else if (section == "Faction ticker" && _showTicker) {
        sectionSort.add(_tickerCard());
      } else if (section == "Events") {
        sectionSort.add(_paddedSection(section, _eventsTimeline));
      } else if (section == "Messages") {
        sectionSort.add(_paddedSection(section, _messagesTimeline));
      } else if (section == "Basic Info" && _miscApiFetchedOnce) {
        sectionSort.add(_paddedSection(section, _playerStats));
      } else if (section == "Misc") {
        sectionSort.add(_guarded(section, _miscellaneous));
      } else if (section == "Networth") {
        sectionSort.add(_paddedSection(section, _netWorth));
      }
    }
    return sectionSort;
  }

  // Check whether we actually need to call the API (we call every 10 minutes for properties to easy API usage)
  Future<void> _checkProperties(OwnProfileMisc miscApiResponse, bool forcedUpdate) async {
    final now = DateTime.now();

    final propertyInfoIsObsolete =
        _rentedPropertiesLastChecked == null || now.difference(_rentedPropertiesLastChecked!).inMinutes >= 10;

    if (forcedUpdate || propertyInfoIsObsolete) {
      _rentedPropertiesLastChecked = now;
      await _fetchAndUpdateProperties(miscApiResponse);
    }
  }

  Future<void> _fetchAndUpdateProperties(OwnProfileMisc miscApiResponse) async {
    final thisRented = <String, Map<String, String>>{};
    final propertyModel = miscApiResponse.properties;

    List<PropertyV2> rentedProperties = [];

    if (!_settingsProvider!.showAllRentedOutProperties) {
      // This shows only the properties rented by the user
      // (the user is the one renting, not the owner)
      rentedProperties = propertyModel.where((p) {
        if (p.status != null &&
            p.status!.contains("rented") &&
            p.rentedBy != null &&
            p.rentedBy!.id == _user!.playerId) {
          return true;
        }
        return false;
      }).toList();
    } else {
      // This shows all properties rented by the user
      // (the user is the one renting AND also if he is the owner)
      rentedProperties = propertyModel.where((p) {
        if (p.status != null && p.status!.contains("rented") && p.rentedBy != null) {
          return true;
        }
        return false;
      }).toList();
    }

    if (rentedProperties.isEmpty) {
      if (mounted) {
        setState(() {
          _rentedProperties = 0;
          _rentedPropertiesWidget = const SizedBox.shrink();
        });
      }
      return;
    }

    final List<Future<void>> futures = [];
    for (final property in rentedProperties) {
      futures.add(() async {
        try {
          if (property.rentalPeriodRemaining != null && property.id != null && property.property?.name != null) {
            final timeLeft = property.rentalPeriodRemaining!;
            final daysString = timeLeft > 1 ? "$timeLeft days" : "less than a day";
            if (timeLeft > 0) {
              if (property.rentedBy!.id == _user!.playerId) {
                thisRented[property.id.toString()] = {
                  "time": timeLeft.toString(),
                  "text":
                      "Your ${property.property!.name!.toLowerCase()}'s "
                      "rent will end in $daysString!",
                  'rentedOut': 'false',
                };
              } else {
                thisRented[property.id.toString()] = {
                  "time": timeLeft.toString(),
                  "text":
                      "Your ${property.property!.name!.toLowerCase()}'s "
                      "rental agreement with ${property.rentedBy!.name!.toLowerCase()} will end in $daysString!",
                  'rentedOut': 'true',
                };
              }
            }
          }
        } catch (e) {
          //
        }
      }());
    }
    await Future.wait(futures);

    // Convert to a widget
    final propertyLines = <Widget>[];
    var currentItem = 0;
    thisRented.forEach((key, value) {
      final int? numberDays = int.tryParse(value["time"]!);
      if (numberDays == null) return; // Skip if can't parse days

      Icon houseIcon = const Icon(Icons.house_outlined);
      if (value["rentedOut"] == "true") {
        houseIcon = const Icon(Icons.house, color: Colors.blueGrey);
      }

      final Widget prop = Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Row(
              children: [
                houseIcon,
                const SizedBox(width: 10),
                Flexible(
                  child: Consumer<ThemeProvider>(
                    builder: (context, tP, child) {
                      return Text(
                        value["text"]!,
                        style: TextStyle(
                          color: numberDays <= 5
                              ? numberDays <= 2
                                    ? _themeProvider!.getTextColor(Colors.red[500])
                                    : _themeProvider!.getTextColor(Colors.orange[800])
                              : tP.mainText,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(100),
            onLongPress: () {
              _launchBrowser(
                url: 'https://www.torn.com/properties.php#/p=options&ID=$key&tab=customize',
                shortTap: false,
              );
            },
            onTap: () {
              _launchBrowser(
                url: 'https://www.torn.com/properties.php#/p=options&ID=$key&tab=customize',
                shortTap: true,
              );
            },
            child: const Padding(padding: EdgeInsets.only(left: 5), child: Icon(MdiIcons.openInApp, size: 18)),
          ),
        ],
      );

      // Add the property
      propertyLines.add(prop);

      // Add some space if we have more properties
      if (currentItem + 1 < thisRented.length) {
        propertyLines.add(const SizedBox(height: 10));
      }
      currentItem++;
    });

    // Pass to global widget
    if (mounted) {
      setState(() {
        _rentedProperties = currentItem;
        _rentedPropertiesWidget = Semantics(explicitChildNodes: true, child: Column(children: propertyLines));
      });
    }
  }

  void _disregardCrimeCallback() {
    _profileApi.disregardSimpleCrime();
  }

  DateTime? _parseRaceTime(String input) {
    final int? totalSeconds = RacingLiveActivityParser.parseRelativeSeconds(input);
    if (totalSeconds == null) return null;
    return DateTime.now().add(Duration(seconds: totalSeconds));
  }
}
