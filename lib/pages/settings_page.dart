// Dart imports:
import 'dart:async';
import 'dart:developer';
import 'dart:io';

// Flutter imports:
import 'package:android_intent_plus/android_intent.dart';
import 'package:bot_toast/bot_toast.dart';
// Package imports:
import 'package:device_info_plus/device_info_plus.dart';
import 'package:expandable/expandable.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/drawer.dart';
// Project imports:
import 'package:torn_pda/main.dart';
import 'package:torn_pda/models/api_ping_summary.dart';
import 'package:torn_pda/models/oc/ts_members_model.dart';
import 'package:torn_pda/models/profile/own_profile_basic.dart';
import 'package:torn_pda/pages/profile/shortcuts_page.dart';
import 'package:torn_pda/pages/settings/app_icon_menu_page.dart';
import 'package:torn_pda/pages/settings/alternative_keys_page.dart';
import 'package:torn_pda/pages/chat/chat_settings_page.dart';
import 'package:torn_pda/pages/settings/drawer_sections_page.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';
import 'package:torn_pda/widgets/player_notes_list_dialog.dart';
import 'package:torn_pda/widgets/settings/backup_local/prefs_backup_section.dart';
import 'package:torn_pda/pages/settings/settings_browser.dart';
import 'package:torn_pda/pages/settings/split_links_examples_page.dart';
import 'package:torn_pda/providers/api/api_caller.dart';
import 'package:torn_pda/providers/api/api_utils.dart';
import 'package:torn_pda/providers/api/api_v1_calls.dart';
import 'package:torn_pda/providers/chain_status_controller.dart';
import 'package:torn_pda/providers/inventory_provider.dart';
import 'package:torn_pda/providers/pip_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/shortcuts_provider.dart';
import 'package:torn_pda/providers/spies_controller.dart';
import 'package:torn_pda/providers/squawk_controller.dart';
import 'package:torn_pda/providers/territory_alerts_controller.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/user_controller.dart';
import 'package:torn_pda/models/discreet_schedule.dart';
import 'package:torn_pda/utils/user_helper.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/torn-pda-native/auth/native_login_widget.dart';
import 'package:torn_pda/torn-pda-native/stats/stats_controller.dart';
import 'package:torn_pda/utils/appwidget/installed_widgets_info.dart';
import 'package:torn_pda/utils/appwidget/pda_widget.dart';
import 'package:torn_pda/utils/firebase_auth.dart';
import 'package:torn_pda/utils/firebase_firestore.dart';
import 'package:torn_pda/utils/notification.dart';
import 'package:torn_pda/utils/alarm_kit_service_ios.dart';
import 'package:torn_pda/utils/time_formatter.dart';
import 'package:torn_pda/models/chaining/war_settings.dart';
import 'package:torn_pda/models/drawer_section.dart';
import 'package:torn_pda/models/menu_header/celebrations.dart';
import 'package:torn_pda/widgets/menu_header/sky.dart';
import 'package:torn_pda/providers/war_controller.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/widgets/alerts/discreet_info.dart';
import 'package:torn_pda/widgets/settings/api_auth_widget.dart';
import 'package:torn_pda/widgets/settings/api_error_history_dialog.dart';
import 'package:torn_pda/widgets/settings/applinks_browser_dialog.dart';
import 'package:torn_pda/widgets/settings/backup_online/backup_delete_dialog.dart';
import 'package:torn_pda/widgets/settings/backup_online/backup_restore_dialog.dart';
import 'package:torn_pda/widgets/settings/backup_online/backup_save_dialog.dart';
import 'package:torn_pda/widgets/settings/backup_online/backup_share_dialog.dart';
import 'package:torn_pda/widgets/settings/browser_info_dialog.dart';
import 'package:torn_pda/widgets/settings/reviving_services_dialog.dart';
import 'package:torn_pda/widgets/spies/spies_management_dialog.dart';
import 'package:torn_pda/widgets/stats/ffscouter_info.dart';
import 'package:torn_pda/widgets/territory_map/squawk_quality_setting.dart';
import 'package:torn_pda/providers/ffscouter_cache_controller.dart';
import 'package:torn_pda/providers/ffscouter_notes_controller.dart';
import 'package:torn_pda/providers/ffscouter_premium_controller.dart';
import 'package:torn_pda/widgets/pda_browser_icon.dart';
import 'package:vibration/vibration.dart';

class SettingsPage extends StatefulWidget {
  final StatsController statsController;

  const SettingsPage({
    required this.statsController,
    super.key,
  });

  @override
  SettingsPageState createState() => SettingsPageState();
}

class SettingsPageState extends State<SettingsPage> {
  final _formKey = GlobalKey<FormState>();
  Timer? _ticker;

  bool _apiError = false;
  String _errorReason = '';
  String _errorDetails = '';
  bool _apiIsLoading = false;
  OwnProfileBasic? _userProfile;

  Future? _preferencesRestored;

  String? _openSectionValue;
  String? _onAppExitValue;
  String? _openBrowserValue;
  String? _timeFormatValue;
  String? _timeZoneValue;
  String? _vibrationValue;
  late bool _manualAlarmSound;
  late bool _manualAlarmVibration;
  late bool _removeNotificationsLaunch;

  late SettingsProvider _settingsProvider;

  late ThemeProvider _themeProvider;
  late ShortcutsProvider _shortcutsProvider;
  late WebViewProvider _webViewProvider;
  var _flightShown = false;
  final ApiCallerController _apiController = Get.find<ApiCallerController>();
  final SpiesController _spyController = Get.find<SpiesController>();

  final _expandableController = ExpandableController();

  final _apiKeyInputController = TextEditingController();

  String? _appBarPosition = "top";

  int _androidSdk = 0;

  double _extraMargin = 0.0;

  final _apiFormKey = GlobalKey<FormState>();

  // Refresh rate control
  Map<String, dynamic> _refreshRateInfo = {};
  bool _isUpdatingRefreshRate = false;

  Future<List<Map<String, dynamic>>>? _iosAlarmsFuture;

  // SEARCH ##########
  bool _isSearching = false;
  bool _inventoryAutoLoad = false;
  String _searchText = '';
  final FocusNode _searchFocusNode = FocusNode();
  final TextEditingController _searchController = TextEditingController();

  List<Widget> buildFilteredSections() {
    List<Widget> sections = [
      _browserSection(),
      _chatSection(),
      _shortcutsSection(),
      _timeSection(),
      _notificationsSection(),
      if (Platform.isAndroid || Platform.isIOS) _appWidgetSection(),
      if (Platform.isAndroid && Get.find<PipController>().supported) _floatingWindowSection(),
      _spiesSection(),
      _playerNotesSection(),
      _ffScouterSection(),
      _yataSection(),
      _ocSection(),
      _revivingServicesSection(),
      _screenConfigurationSection(),
      _themeSection(),
      if (Platform.isIOS) _appIconSection(),
      _miscSection(),
      _externalPartnersSection(),
      _apiRateSection(),
      _saveSettingsOnlineSection(),
      _saveSettingsLocalSection(),
      _troubleshootingSection(),
    ];

    // Filter out empty sections
    sections = sections.where((widget) => widget is! SizedBox).toList();

    if (sections.isEmpty) return sections;

    // If only one section is visible, return it without any divider
    if (sections.length == 1) return sections;

    List<Widget> finalSections = [];
    for (int i = 0; i < sections.length; i++) {
      if (i > 0) {
        finalSections.add(
          const Column(
            children: [
              SizedBox(height: 20),
              Divider(),
              SizedBox(height: 10),
            ],
          ),
        );
      }

      finalSections.add(sections[i]);
    }
    return finalSections;
  }
  // SEARCH ENDS ##########

  @override
  void initState() {
    super.initState();

    _settingsProvider = Provider.of<SettingsProvider>(context, listen: false);
    _shortcutsProvider = Provider.of<ShortcutsProvider>(context, listen: false);
    _webViewProvider = Provider.of<WebViewProvider>(context, listen: false);
    _preferencesRestored = _restorePreferences();
    _loadRefreshRateInfo();

    routeWithDrawer = true;
    routeName = "settings";
  }

  void _refreshIosAlarms() {
    setState(() {
      _iosAlarmsFuture = AlarmKitServiceIos.listAlarms();
    });
  }

  Future<void> _clearAllIosAlarms() async {
    await AlarmKitServiceIos.cancelAllAlarms();
    _refreshIosAlarms();
  }

  AppBar buildAppBar() {
    return AppBar(
      iconTheme: const IconThemeData(color: Colors.white),
      elevation: _settingsProvider.appBarTop ? 2 : 0,
      toolbarHeight: 50,
      leadingWidth: _isSearching ? 56 : (_webViewProvider.appCanOpenBrowser ? 88 : 50),
      leading: !_isSearching
          ? Row(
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
                if (_webViewProvider.appCanOpenBrowser) const PdaBrowserIcon(),
              ],
            )
          : IconButton(
              icon: const Icon(Icons.cancel_outlined),
              onPressed: () {
                setState(() {
                  _isSearching = false;
                  _searchController.clear();
                  _searchText = '';
                  FocusScope.of(context).unfocus();
                });
              },
            ),
      title: _isSearching
          ? Padding(
              padding: const EdgeInsets.only(left: 20.0),
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                decoration: const InputDecoration(
                  hintText: 'Search settings...',
                  border: InputBorder.none,
                  hintStyle: TextStyle(color: Colors.white70),
                ),
                style: const TextStyle(color: Colors.white, fontSize: 18),
                onChanged: (text) {
                  setState(() {
                    _searchText = text;
                  });
                },
              ),
            )
          : const Text('Settings', style: TextStyle(color: Colors.white)),
      actions: _isSearching
          ? [
              if (_searchController.text.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {
                      _searchText = '';
                    });
                  },
                ),
            ]
          : [
              IconButton(
                icon: const Icon(Icons.search),
                onPressed: () {
                  setState(() {
                    _isSearching = true;
                  });
                  Future.delayed(const Duration(milliseconds: 50), () {
                    FocusScope.of(context).requestFocus(_searchFocusNode);
                  });
                },
              ),
            ],
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _expandableController.dispose();
    _apiKeyInputController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _themeProvider = Provider.of<ThemeProvider>(context);
    _webViewProvider = Provider.of<WebViewProvider>(context);
    _flightShown = context.select<SquawkController, bool>((squawk) => squawk.shown);

    return Scaffold(
      backgroundColor: _themeProvider.canvas,
      drawer: !_webViewProvider.splitScreenAndBrowserLeft() ? const Drawer() : null,
      appBar: _settingsProvider.appBarTop ? buildAppBar() : null,
      bottomNavigationBar: !_settingsProvider.appBarTop
          ? SizedBox(
              height: AppBar().preferredSize.height,
              child: buildAppBar(),
            )
          : null,
      body: Container(
        color: _themeProvider.canvas,
        child: FutureBuilder(
          future: _preferencesRestored,
          builder: (BuildContext context, AsyncSnapshot<dynamic> snapshot) {
            if (snapshot.connectionState == ConnectionState.done) {
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => FocusScope.of(context).requestFocus(FocusNode()),
                child: SingleChildScrollView(
                  child: Column(
                    children: <Widget>[
                      SizedBox(height: _extraMargin),
                      if (!_isSearching)
                        ApiKeySectionWidget(
                          apiIsLoading: _apiIsLoading,
                          userProfile: _userProfile,
                          apiError: _apiError,
                          errorReason: _errorReason,
                          errorDetails: _errorDetails,
                          formKey: _formKey,
                          apiFormKey: _apiFormKey,
                          apiKeyInputController: _apiKeyInputController,
                          expandableController: _expandableController,
                          getApiDetails: _getApiDetails,
                          setStateOnParent: () => setState(() {}),
                          changeApiError: (val) => setState(() => _apiError = val),
                          changeUserProfile: (val) => setState(() => _userProfile = val),
                        ),
                      //if (_userProfile != null && !_isSearching)
                      const Column(
                        children: [
                          NativeLoginWidget(),
                          SizedBox(height: 15),
                        ],
                      ),
                      const SizedBox(height: 20),
                      ...buildFilteredSections(),
                      const SizedBox(height: 50),
                    ],
                  ),
                ),
              );
            } else {
              return const Center(child: CircularProgressIndicator());
            }
          },
        ),
      ),
    );
  }

  Widget _browserSection() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Web browser",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20, bottom: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Flexible(child: Text("Web browser")),
                  IconButton(
                    icon: const Icon(Icons.info_outline),
                    onPressed: () {
                      showDialog(
                        useRootNavigator: false,
                        context: context,
                        builder: (BuildContext context) {
                          return BrowserInfoDialog();
                        },
                      );
                    },
                  ),
                ],
              ),
              _openBrowserDropdown(),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Advanced browser settings",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Advanced browser settings"),
              IconButton(
                icon: const Icon(MdiIcons.web),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      settings: const RouteSettings(name: 'settings_browser'),
                      builder: (BuildContext context) => const SettingsBrowserPage(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    ];
    return buildSectionWithRows(
      title: "BROWSER",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _chatSection() {
    if (!pdaChat().session.compiled) return const SizedBox.shrink();
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Chat settings",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Chat settings"),
              IconButton(
                icon: const Icon(Icons.forum_rounded),
                onPressed: () => showChatSettingsFrom(context),
              ),
            ],
          ),
        ),
      ),
    ];
    return buildSectionWithRows(
      title: "CHAT",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _shortcutsSection() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Configure shortcuts",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Configure shortcuts"),
              IconButton(
                icon: const Icon(Icons.switch_access_shortcut_outlined),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      settings: const RouteSettings(name: 'shortcuts'),
                      builder: (BuildContext context) => ShortcutsPage(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "App icon menu",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("App icon menu"),
              IconButton(
                icon: const Icon(Icons.apps_rounded),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      settings: const RouteSettings(name: 'app_icon_menu'),
                      builder: (BuildContext context) => const AppIconMenuPage(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Use Profile section shortcuts",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Use Profile section shortcuts"),
                  Switch(
                    value: _settingsProvider.shortcutsEnabledProfile,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.shortcutsEnabledProfile = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Enable configurable shortcuts in the Profile section to quickly access your favorite sections in Torn',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              )
            ],
          ),
        ),
      ),
      if (_settingsProvider.shortcutsEnabledProfile)
        SearchableRow(
          label: "Profile shortcuts menu",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 30, right: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Flexible(child: Text("Profile shortcuts menu")),
                Flexible(child: _shortcutMenuDropdown()),
              ],
            ),
          ),
        ),
      if (_settingsProvider.shortcutsEnabledProfile)
        SearchableRow(
          label: "Profile tile type",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 30, right: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Flexible(child: Text("Profile tile type")),
                Flexible(child: _shortcutTileDropdown()),
              ],
            ),
          ),
        ),
      if (_settingsProvider.shortcutsEnabledProfile)
        SearchableRow(
          label: "Show shortcuts edit icon",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 30, right: 20, top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Show shortcuts edit icon")),
                    Switch(
                      value: _settingsProvider.showShortcutEditIcon,
                      onChanged: (value) {
                        setState(() {
                          _settingsProvider.showShortcutEditIcon = value;
                        });
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  'Adds a dedicated icon at the end of the Profile shortcuts list to open the editor quickly.',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
    ];

    return buildSectionWithRows(
      title: "SHORTCUTS",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _timeSection() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Time format",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20, bottom: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(child: Text("Time format")),
              Flexible(child: _timeFormatDropdown()),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Time zone",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(child: Text("Time zone")),
              Flexible(flex: 2, child: _timeZoneDropdown()),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Show date in clock",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Show date in clock")),
                  Flexible(flex: 2, child: _dateInClockDropdown()),
                ],
              ),
              Text(
                'Add an extra row for the date wherever the TCT clock is shown. You can also specify the desired format (day/month or month/day)',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              )
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Seconds in clock",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(child: Text("Seconds in clock")),
              Flexible(flex: 2, child: _secondsInClockDropdown()),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Highlight events",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Highlight events")),
                  Switch(
                    value: _settingsProvider.tctClockHighlightsEvents,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.tctClockHighlightsEvents = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'If enabled, the TCT Clock will be highlighted whenever there is an event or competition active in Torn',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              )
            ],
          ),
        ),
      ),
    ];
    return buildSectionWithRows(
      title: 'TIME',
      rows: rows,
      searchText: _searchText,
    );
  }

  bool get _h12 => _settingsProvider.currentTimeFormat == TimeFormatSetting.h12;

  Widget _discreetHourLabel(int minutes) {
    final at = DateTime(2000, 1, 1, minutes ~/ 60, minutes % 60);
    return Text(DateFormat(_h12 ? 'h:mm a' : 'HH:mm').format(at));
  }

  Future<void> _pickDiscreetHour({required bool from}) async {
    final current = _settingsProvider.discreetSchedule;
    final minutes = from ? current.from : current.to;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: !_h12),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    final value = picked.hour * 60 + picked.minute;
    setState(() {
      _settingsProvider.discreetSchedule = DiscreetSchedule(
        enabled: current.enabled,
        from: from ? value : current.from,
        to: from ? current.to : value,
      );
    });
  }

  Widget _notificationsSection() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Discreet local notifications",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Row(
                  children: [
                    const Flexible(child: Text("Discreet local notifications")),
                    IconButton(
                      icon: const Icon(Icons.info_outline),
                      onPressed: () {
                        showDialog(
                          useRootNavigator: false,
                          context: context,
                          builder: (BuildContext context) {
                            return DiscreetInfo();
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
              Switch(
                value: _settingsProvider.discreetNotificationsOption,
                onChanged: (value) {
                  setState(() {
                    _settingsProvider.discreetNotifications = value;
                  });
                },
                activeTrackColor: Colors.lightGreenAccent,
                activeThumbColor: Colors.green,
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Discreet schedule",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Schedule")),
                  Switch(
                    value: _settingsProvider.discreetSchedule.enabled,
                    onChanged: (value) {
                      final current = _settingsProvider.discreetSchedule;
                      setState(() {
                        _settingsProvider.discreetSchedule = DiscreetSchedule(
                          enabled: value,
                          from: current.from,
                          to: current.to,
                        );
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              if (_settingsProvider.discreetSchedule.enabled) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("From"),
                    TextButton(
                      onPressed: () => _pickDiscreetHour(from: true),
                      child: _discreetHourLabel(_settingsProvider.discreetSchedule.from),
                    ),
                    const Text("To"),
                    TextButton(
                      onPressed: () => _pickDiscreetHour(from: false),
                      child: _discreetHourLabel(_settingsProvider.discreetSchedule.to),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    "Covers notifications created by Torn PDA on this phone and Torn PDA server alerts. "
                    "Not covered: Torn private messages on iOS while the app is in the background or closed, "
                    "other apps and the Torn website",
                    style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      if (Platform.isAndroid)
        SearchableRow(
          label: "Remove notifications on launch",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, right: 20),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Remove notifications on launch")),
                    Switch(
                      value: _removeNotificationsLaunch,
                      onChanged: (value) {
                        _settingsProvider.changeRemoveNotificationsOnLaunch = value;
                        setState(() {
                          _removeNotificationsLaunch = value;
                        });
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  'This will remove all Torn PDA notifications from your notifications bar when you launch the app. Deactivate it if you prefer to clear them manually.',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                )
              ],
            ),
          ),
        ),
      if (Platform.isAndroid)
        SearchableRow(
          label: "Alerts vibration",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Alerts vibration")),
                    Flexible(flex: 2, child: _vibrationDropdown()),
                  ],
                ),
                Text(
                  'This vibration applies to automatic alerts while the app is active or in the background.',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
        ),
      if (Platform.isAndroid)
        SearchableRow(
          label: "Manual alarm sound",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Manual alarm sound"),
                Switch(
                  value: _manualAlarmSound,
                  onChanged: (value) {
                    setState(() {
                      _manualAlarmSound = value;
                    });
                    Prefs().setManualAlarmSound(value);
                  },
                  activeTrackColor: Colors.lightGreenAccent,
                  activeThumbColor: Colors.green,
                ),
              ],
            ),
          ),
        ),
      if (Platform.isAndroid)
        SearchableRow(
          label: "Manual alarm vibration",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Manual alarm vibration"),
                    Switch(
                      value: _manualAlarmVibration,
                      onChanged: (value) {
                        setState(() {
                          _manualAlarmVibration = value;
                        });
                        Prefs().setManualAlarmVibration(value);
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                RichText(
                  text: TextSpan(
                    text:
                        'Applies to manually activated alarms in all sections (Travel, Loot, Profile, etc.). Some Android clock apps have issues with multiple timers or distinguishing between sound and vibration. If you experience issues, consider installing ',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                    children: <TextSpan>[
                      TextSpan(
                        text: "Google's Clock application",
                        style: const TextStyle(color: Colors.blue),
                        recognizer: TapGestureRecognizer()
                          ..onTap = () async {
                            const AndroidIntent intent = AndroidIntent(
                              action: 'action_view',
                              data: 'https://play.google.com/store/apps/details?id=com.google.android.deskclock',
                            );
                            await intent.launch();
                          },
                      ),
                    ],
                  ),
                )
              ],
            ),
          ),
        ),
      if (Platform.isIOS)
        SearchableRow(
          label: "Active Alarms",
          searchText: _searchText,
          child: FutureBuilder<bool>(
            future: AlarmKitServiceIos.isAvailable(),
            builder: (context, snapshot) {
              if (!snapshot.hasData || !snapshot.data!) {
                return const SizedBox.shrink();
              }
              _iosAlarmsFuture ??= AlarmKitServiceIos.listAlarms();
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text("Active Alarms", style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(width: 6),
                        IconButton(
                          icon: const Icon(Icons.info_outline, size: 18, color: Colors.grey),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          tooltip: 'What is this?',
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('Active alarms'),
                                content: const Text(
                                  'These are the alarms scheduled by Torn PDA. On iOS they are handled directly by the app.'
                                  '\n\nYou can clear them here if you no longer need them.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.of(context).pop(),
                                    child: const Text('Got it'),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const Spacer(),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.refresh, size: 18),
                          tooltip: 'Refresh',
                          onPressed: _refreshIosAlarms,
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.delete_sweep, size: 18),
                          tooltip: 'Clear all',
                          onPressed: () async {
                            await _clearAllIosAlarms();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FutureBuilder<List<Map<String, dynamic>>>(
                      future: _iosAlarmsFuture,
                      builder: (context, alarmSnapshot) {
                        if (alarmSnapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (!alarmSnapshot.hasData || alarmSnapshot.data!.isEmpty) {
                          return const Text("No active alarms");
                        }
                        return Column(
                          children: alarmSnapshot.data!.map((alarm) {
                            final display = AlarmKitServiceIos.displayInfoFromAlarm(alarm);
                            final scheduledMillis = alarm['scheduledMillis'] as int?;
                            DateTime? scheduledTime;
                            if (scheduledMillis != null) {
                              scheduledTime = DateTime.fromMillisecondsSinceEpoch(scheduledMillis);
                            } else {
                              final hour = alarm['hour'] as int?;
                              final minute = alarm['minute'] as int?;
                              if (hour != null && minute != null) {
                                final now = DateTime.now();
                                scheduledTime = DateTime(now.year, now.month, now.day, hour, minute);
                                if (scheduledTime.isBefore(DateTime.now())) {
                                  scheduledTime = scheduledTime.add(const Duration(days: 1));
                                }
                              }
                            }

                            String timeString = '';
                            if (scheduledTime != null) {
                              timeString = TimeFormatter(
                                inputTime: scheduledTime,
                                timeFormatSetting: _settingsProvider.currentTimeFormat,
                                timeZoneSetting: _settingsProvider.currentTimeZone,
                              ).formatHourWithSeconds();
                            }

                            String? detailsText = display.details;
                            if (detailsText != null && detailsText.toLowerCase().startsWith('triggers at')) {
                              detailsText = null; // Avoid repeating the scheduled time twice
                            }

                            return Material(
                              type: MaterialType.transparency,
                              child: ListTile(
                                leading: CircleAvatar(
                                  radius: 18,
                                  backgroundColor: Colors.green[700],
                                  child: const Icon(Icons.notifications_active, color: Colors.white, size: 18),
                                ),
                                title: Text(display.label),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (timeString.isNotEmpty)
                                      Text(
                                        timeString,
                                        style: const TextStyle(fontWeight: FontWeight.w600),
                                      ),
                                    if (detailsText != null)
                                      Text(
                                        detailsText,
                                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                                      ),
                                  ],
                                ),
                                trailing: IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.red),
                                  onPressed: () async {
                                    await AlarmKitServiceIos.cancelAlarm(alarm['id']);
                                    _refreshIosAlarms();
                                  },
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ),
    ];
    return buildSectionWithRows(
      title: "NOTIFICATIONS",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _appWidgetSection() {
    final destinationRow = SearchableRow(
      label: "Cooldown tap destination",
      searchText: _searchText,
      child: _appWidgetCooldownTapDestinationSelector(),
    );
    final cooldownModeRow = SearchableRow(
      label: "Cooldowns show",
      searchText: _searchText,
      child: Padding(
        padding: const EdgeInsets.only(left: 20, right: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Flexible(child: Text("Cooldowns show")),
            DropdownButton<String>(
              value: _settingsProvider.appwidgetCooldownMode,
              items: const [
                DropdownMenuItem(value: "remaining", child: Text("Time left", style: TextStyle(fontSize: 14))),
                DropdownMenuItem(value: "endTime", child: Text("End time", style: TextStyle(fontSize: 14))),
              ],
              onChanged: (value) {
                setState(() {
                  _settingsProvider.appwidgetCooldownMode = value!;
                });
              },
            ),
          ],
        ),
      ),
    );
    if (Platform.isIOS) {
      return buildSectionWithRows(
        title: "HOME SCREEN WIDGET",
        rows: [cooldownModeRow, destinationRow],
        searchText: _searchText,
      );
    }

    List<SearchableRow> rows = [
      SearchableRow(
        label: "Dark mode",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(child: Text("Dark mode")),
              Switch(
                value: _settingsProvider.appwidgetDarkMode,
                onChanged: (value) {
                  setState(() {
                    _settingsProvider.appwidgetDarkMode = value;
                  });
                },
                activeTrackColor: Colors.lightGreenAccent,
                activeThumbColor: Colors.green,
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Remove shortcuts from short layout",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Remove shortcuts from short layout")),
                  Switch(
                    value: _settingsProvider.appwidgetRemoveShortcutsOneRowLayout,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.appwidgetRemoveShortcutsOneRowLayout = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'By default, the short, one-row layout accommodates a couple of shortcuts by sacrificing chaining information and moving the reload icon to the top. Enabling this option removes shortcuts to free up space for the chaining bar',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              )
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Show wallet money",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Show wallet money")),
                  Switch(
                    value: _settingsProvider.appwidgetMoneyEnabled,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.appwidgetMoneyEnabled = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'This is only applicable for the tall widget layout',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              )
            ],
          ),
        ),
      ),
      cooldownModeRow,
      SearchableRow(
        label: "Cooldown tap launches browser",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Cooldown tap launches browser")),
                  Switch(
                    value: _settingsProvider.appwidgetCooldownTapOpenBrowser,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.appwidgetCooldownTapOpenBrowser = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'If enabled, a tap on any cooldown icon will launch the app and browser to your personal or faction items. Otherwise, the remaining cooldown time is displayed. NOTE: you may need to try a couple of times after switching for the widget to update properly.',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      if (_settingsProvider.appwidgetCooldownTapOpenBrowser) destinationRow,
      SearchableRow(
        label: "Racing tap opens browser",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Racing tap opens browser")),
                  Switch(
                    value: _settingsProvider.appwidgetRacingTapOpenBrowser,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.appwidgetRacingTapOpenBrowser = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'If enabled, tapping the racing icon will open the racing page in the browser. Otherwise, the racing status text is displayed.  NOTE: you may need to try a couple of times after switching for the widget to update properly.',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
    ];
    return buildSectionWithRows(
      title: "HOME SCREEN WIDGET",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _floatingWindowSection() {
    SearchableRow row(String label, String hint, bool value, void Function(bool)? onChanged, {double indent = 20}) {
      return SearchableRow(
        label: label,
        searchText: _searchText,
        child: Padding(
          padding: EdgeInsets.only(left: indent, right: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: Text(label)),
                  Switch(
                    value: value,
                    onChanged: onChanged == null
                        ? null
                        : (on) {
                            setState(() => onChanged(on));
                            Get.find<PipController>().syncAutoEnter();
                          },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              if (hint.isNotEmpty)
                Text(hint, style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic)),
            ],
          ),
        ),
      );
    }

    final enabled = _settingsProvider.pipEnabled;
    List<SearchableRow> rows = [
      row(
        "Floating window",
        "Off hides every floating window button",
        enabled,
        (value) => _settingsProvider.pipEnabled = value,
      ),
      row(
        "Chain widget button",
        "",
        _settingsProvider.pipChainButton,
        enabled ? (value) => _settingsProvider.pipChainButton = value : null,
        indent: 40,
      ),
      row(
        "Player lists button",
        "Targets, war, retals, attacks, FFScouter",
        _settingsProvider.pipPlayerButtons,
        enabled ? (value) => _settingsProvider.pipPlayerButtons = value : null,
        indent: 40,
      ),
      row(
        "Stakeouts button",
        "",
        _settingsProvider.pipStakeoutsButton,
        enabled ? (value) => _settingsProvider.pipStakeoutsButton = value : null,
        indent: 40,
      ),
      row(
        "Open when leaving the app with the chain watcher on",
        "No button needed",
        _settingsProvider.pipAutoEnter,
        enabled ? (value) => _settingsProvider.pipAutoEnter = value : null,
        indent: 40,
      ),
    ];
    return buildSectionWithRows(
      title: "FLOATING WINDOW",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _spiesSection() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Spies source",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Spies source")),
                  Flexible(flex: 2, child: _spiesSourceDropdown()),
                ],
              ),
              Text(
                'Choose the source of spied stats. This affects the stats shown when you visit a profile in the browser, as well as those shown in the War section (Chaining)',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              )
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Spies",
        searchText: _searchText,
        child: GetBuilder<SpiesController>(
          builder: (s) {
            String lastUpdated = "Never updated";
            int lastUpdatedTs = 0;
            if (_spyController.spiesSource == SpiesSource.yata && _spyController.yataSpiesTime != null) {
              lastUpdatedTs = _spyController.yataSpiesTime!.millisecondsSinceEpoch;
              if (lastUpdatedTs > 0) {
                lastUpdated = _spyController.statsOld((lastUpdatedTs / 1000).round());
              }
            } else if (_spyController.spiesSource == SpiesSource.tornStats &&
                _spyController.tornStatsSpiesTime != null) {
              lastUpdatedTs = _spyController.tornStatsSpiesTime!.millisecondsSinceEpoch;
              if (lastUpdatedTs > 0) {
                lastUpdated = _spyController.statsOld((lastUpdatedTs / 1000).round());
              }
            }
            Color spiesUpdateColor = Colors.blue;
            if (lastUpdatedTs > 0) {
              final currentTime = DateTime.now().millisecondsSinceEpoch;
              final oneMonthAgo = currentTime - (30.44 * 24 * 60 * 60 * 1000).round();
              spiesUpdateColor = (lastUpdatedTs < oneMonthAgo) ? Colors.red : context.read<ThemeProvider>().mainText;
            }
            return Padding(
              padding: const EdgeInsets.only(top: 15, left: 40),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(right: 5),
                        child: Icon(MdiIcons.accountMultipleOutline, size: 18),
                      ),
                      Text(
                        "${s.spiesSource == SpiesSource.yata ? 'YATA' : 'Torn Stats'} database: ${s.spiesSource == SpiesSource.yata ? s.yataSpies.length : s.tornStatsSpies.spies.length} spies",
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(right: 5),
                        child: Icon(MdiIcons.clockOutline, size: 18),
                      ),
                      Text(lastUpdated, style: TextStyle(color: spiesUpdateColor)),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
      SearchableRow(
        label: "Manage spies",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(child: Text("Manage spies")),
              IconButton(
                icon: const Icon(MdiIcons.incognito),
                onPressed: () {
                  showDialog(
                    barrierDismissible: false,
                    useRootNavigator: false,
                    context: context,
                    builder: (BuildContext context) {
                      return SpiesManagementDialog();
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Allow mixed sources",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Allow mixed sources")),
                  Switch(
                    value: _spyController.allowMixedSpiesSources,
                    onChanged: (enabled) {
                      setState(() {
                        _spyController.allowMixedSpiesSources = enabled;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Whilst enabled, if a target's spy info cannot be found in the preferred source, it will also be taken from the other source if available. Switching sources preserves info unless the new source also contains a spy for the target.",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              )
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Delete spies",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Delete spies")),
                  ElevatedButton(
                    child: const Icon(Icons.delete_outlined),
                    onPressed: () async {
                      _spyController.deleteSpies();
                      BotToast.showText(
                        text: "Spies deleted!",
                        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                        contentColor: Colors.blue,
                        duration: const Duration(seconds: 1),
                        contentPadding: const EdgeInsets.all(10),
                      );
                    },
                  ),
                ],
              ),
              Text(
                'Deletes all spies information from the local database if you prefer not to use spies info or if there is an issue with the downloaded stats.',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              )
            ],
          ),
        ),
      ),
    ];
    return buildSectionWithRows(
      title: "SPIES",
      rows: rows,
      searchText: _searchText,
    );
  }

  void _showFFScouterPremiumFeaturesDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text("FFScouter premium features", style: TextStyle(fontSize: 16)),
          content: GetBuilder<FFScouterPremiumController>(
            builder: (p) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text("Stat distribution"),
                  value: p.distributionEnabled,
                  onChanged: (v) => p.distributionEnabled = v,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text("Travel / landing timers"),
                  value: p.flightsEnabled,
                  onChanged: (v) => p.flightsEnabled = v,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text("Activity tracker"),
                  value: p.activityEnabled,
                  onChanged: (v) => p.activityEnabled = v,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text("Hit calling"),
                  subtitle: const Text("Call war targets for your faction", style: TextStyle(fontSize: 12)),
                  value: p.hitCallingEnabled,
                  onChanged: (v) => p.hitCallingEnabled = v,
                ),
              ],
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text("Close"))],
        );
      },
    );
  }

  Widget _playerNotesSection() {
    List<SearchableRow> rows = [];

    // Player Notes Manager
    rows.add(
      SearchableRow(
        label: "Player Notes",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Player notes database',
                      style: TextStyle(
                        color: _themeProvider.mainText,
                      ),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => const PlayerNotesListDialog(),
                      );
                    },
                    child: const Text('Manage Notes'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'View and edit all your player notes, including those from targets, friends, stakeouts, and war members.',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return buildSectionWithRows(
      title: "PLAYER NOTES",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _ffScouterSection() {
    List<SearchableRow> rows = [];

    // FFScouter Block
    if (_settingsProvider.ffScouterEnabledStatusRemoteConfig) {
      rows.add(
        SearchableRow(
          label: "Use FFScouter",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Row(
                        children: [
                          const Flexible(child: Text("Use FFScouter")),
                          const SizedBox(width: 8),
                          GestureDetector(
                            child: const Icon(Icons.info_outline, size: 18),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => FFScouterInfoPage(
                                    settingsProvider: _settingsProvider,
                                    themeProvider: _themeProvider,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _settingsProvider.ffScouterEnabledStatus == 1,
                      onChanged: (enabled) async {
                        if (_settingsProvider.ffScouterEnabledStatus != 1) {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => FFScouterInfoPage(
                                settingsProvider: _settingsProvider,
                                themeProvider: _themeProvider,
                              ),
                            ),
                          );
                          if (_settingsProvider.ffScouterEnabledStatus == 1) {
                            setState(() {}); // Force update
                          }
                        } else {
                          setState(() {
                            _settingsProvider.ffScouterEnabledStatus = 0;
                          });
                        }
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  'Enable FFScouter battle stats estimations in player profiles, war/retal cards and the FFScouter tab in the Chaining section',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                if (_settingsProvider.ffScouterEnabledStatus == 1) ...[
                  _ffScouterStatusLine(),
                  const FFScouterPolicyNotice(),
                ],
              ],
            ),
          ),
        ),
      );
    } else {
      rows.add(
        SearchableRow(
          label: "Use FFScouter",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
            child: Text(
              "FFScouter temporarily deactivated",
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ),
      );
    }

    // FFScouter premium features, opened via a sync/check
    if (_settingsProvider.ffScouterEnabledStatusRemoteConfig && _settingsProvider.ffScouterEnabledStatus == 1) {
      rows.add(
        SearchableRow(
          label: "FFScouter premium features",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 32, top: 0, right: 20, bottom: 5),
            child: GetBuilder<FFScouterPremiumController>(
              builder: (ffsPremium) => Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Premium features")),
                  if (ffsPremium.isPremium)
                    OutlinedButton.icon(
                      onPressed: _showFFScouterPremiumFeaturesDialog,
                      icon: const Icon(Icons.tune, size: 16),
                      label: const Text("Select"),
                    )
                  else
                    ElevatedButton.icon(
                      onPressed: () async {
                        await ffsPremium.refreshPremiumStatus(force: true);
                        if (!mounted) return;
                        if (ffsPremium.isPremium) {
                          _showFFScouterPremiumFeaturesDialog();
                        } else {
                          BotToast.showText(text: "No active FFScouter premium found for your key");
                        }
                      },
                      icon: const Icon(Icons.sync, size: 16),
                      label: const Text("SYNC"),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // FFScouter shared notes
    if (_settingsProvider.ffScouterEnabledStatusRemoteConfig &&
        _settingsProvider.ffScouterEnabledStatus == 1 &&
        Get.find<FFScouterNotesController>().remoteConfigEnabled) {
      rows.add(
        SearchableRow(
          label: "FFScouter shared notes",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 32, top: 0, right: 20, bottom: 5),
            child: GetBuilder<FFScouterNotesController>(
              builder: (notes) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(child: Text("Shared notes")),
                      Switch(
                        value: notes.enabled,
                        onChanged: (enabled) {
                          notes.enabled = enabled;
                          if (enabled) notes.resetKeyProblem();
                        },
                        activeTrackColor: Colors.lightGreenAccent,
                        activeThumbColor: Colors.green,
                      ),
                    ],
                  ),
                  Text(
                    'Shows the personal and faction notes stored in FFScouter in the notes dialog, and a counter '
                    'next to the notes of war, target and profile cards',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  if (notes.enabled) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Flexible(child: Text("Note shown on cards")),
                        DropdownButton<bool>(
                          value: notes.preferOnCards,
                          items: const [
                            DropdownMenuItem(value: false, child: Text("Torn PDA", style: TextStyle(fontSize: 14))),
                            DropdownMenuItem(value: true, child: Text("FFScouter", style: TextStyle(fontSize: 14))),
                          ],
                          onChanged: (value) => notes.preferOnCards = value ?? false,
                        ),
                      ],
                    ),
                    Text(
                      'When a player has both a Torn PDA note and FFScouter notes, cards show this one. Tap the '
                      'notebook icon to open your Torn PDA note, or the FFS counter to open the FFScouter ones',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    // FFScouter Bounty Board
    if (_settingsProvider.ffScouterEnabledStatusRemoteConfig &&
        _settingsProvider.ffScouterEnabledStatus == 1 &&
        _settingsProvider.ffScouterBountiesEnabledRemoteConfig) {
      rows.add(
        SearchableRow(
          label: "FFScouter Bounty Board",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 32, top: 0, right: 20, bottom: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Bounty Board")),
                    Switch(
                      value: _settingsProvider.ffScouterBountiesEnabled,
                      onChanged: (enabled) {
                        setState(() {
                          _settingsProvider.ffScouterBountiesEnabled = enabled;
                        });
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  'Shows the Bounty Board tab in the FFScouter section of Chaining, where you can hit the players '
                  'with a bounty on them and place your own',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // FFScouter: prefer BS estimates over range-based estimates
    if (_settingsProvider.ffScouterEnabledStatusRemoteConfig && _settingsProvider.ffScouterEnabledStatus == 1) {
      rows.add(
        SearchableRow(
          label: "Prefer FFScouter battle score",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 32, top: 0, right: 20, bottom: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(
                      child: Text("Prefer FFScouter battle score"),
                    ),
                    Switch(
                      value: _settingsProvider.preferFFScouterOverEstimated,
                      onChanged: (enabled) {
                        setState(() {
                          _settingsProvider.preferFFScouterOverEstimated = enabled;
                          if (!enabled) {
                            Get.find<FFScouterCacheController>().clearCache();
                          }
                          if (Get.isRegistered<WarController>()) {
                            Get.find<WarController>().reloadFFScouterSettings();
                          }
                        });
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  'When enabled, war/retal cards and profile checks will show the FFScouter battle score '
                  'estimate (~12.5M) instead of the vague range (2M-25M) for unspied targets. '
                  'Disabling this clears the cache.',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                if (_settingsProvider.preferFFScouterOverEstimated) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _settingsProvider.ffsOverrideSpyMonths == 0
                              ? "Override old spies: Off"
                              : "Override spies older than ${_settingsProvider.ffsOverrideSpyMonths} month${_settingsProvider.ffsOverrideSpyMonths == 1 ? '' : 's'}",
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _settingsProvider.ffsOverrideSpyMonths.toDouble(),
                    min: 0,
                    max: 12,
                    divisions: 12,
                    label: _settingsProvider.ffsOverrideSpyMonths == 0
                        ? "Off"
                        : "${_settingsProvider.ffsOverrideSpyMonths}m",
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.ffsOverrideSpyMonths = value.round();
                        if (Get.isRegistered<WarController>()) {
                          Get.find<WarController>().reloadFFScouterSettings();
                        }
                      });
                    },
                  ),
                  Text(
                    'When set, FFS will replace spied stats on cards if the spy is older '
                    'than the selected number of months. Sorting, filters, and SmartScore '
                    'will also use FFS in that case.',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return buildSectionWithRows(
      title: "FFSCOUTER",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _ffScouterStatusLine() {
    return GetBuilder<FFScouterPremiumController>(
      builder: (premium) {
        final dedicatedKey = Get.find<UserController>().alternativeFFScouterKeyEnabled;
        final keyProblem =
            Get.find<FFScouterCacheController>().keyNotRegistered || Get.find<FFScouterNotesController>().keyProblem;
        final status = [
          dedicatedKey ? "Dedicated FFScouter key" : "Using your Torn PDA key",
          if (premium.isPremium) "Premium",
        ].join(" · ");
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              Icon(
                keyProblem ? Icons.error_outline : Icons.check_circle_outline,
                size: 14,
                color: keyProblem ? Colors.orange : Colors.green,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  keyProblem ? "Your key is not registered with FFScouter" : status,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              if (keyProblem)
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FFScouterInfoPage(
                        settingsProvider: _settingsProvider,
                        themeProvider: _themeProvider,
                        jumpToKeySetup: true,
                      ),
                    ),
                  ),
                  child: const Text("Register", style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _yataSection() {
    List<SearchableRow> rows = [];

    // YATA Block
    if (_settingsProvider.yataStatsEnabledStatusRemoteConfig) {
      rows.add(
        SearchableRow(
          label: "Use YATA stats estimates",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(
                      child: Row(
                        children: [
                          Flexible(child: Text("Use YATA stats estimates")),
                        ],
                      ),
                    ),
                    Switch(
                      value: _settingsProvider.yataStatsEnabledStatus == 1,
                      onChanged: (enabled) async {
                        setState(() {
                          _settingsProvider.yataStatsEnabledStatus = enabled ? 1 : 0;
                        });
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  'Enable YATA stats estimations in sections where spied or estimated stats are shown (e.g.: war targets cards, retal cards or profile widget)',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      rows.add(
        SearchableRow(
          label: "Use YATA stats estimates",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
            child: Text(
              "YATA stats temporarily deactivated",
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ),
      );
    }

    return buildSectionWithRows(
      title: "YATA",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _ocSection() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Nerve bar source",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Nerve bar source")),
                  Flexible(flex: 2, child: _naturalNerveBarSourceDropdown()),
                ],
              ),
              Text(
                'Choose the source of the Natural Nerve Bar (NNB) that will be shown for each member of your faction available to plan an organized crime',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              )
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Organized Crimes v2 in use",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Row(
                      children: [Flexible(child: Text("Organized Crimes v2 in use"))],
                    ),
                  ),
                  Switch(
                    value: _settingsProvider.playerInOCv2,
                    onChanged: (enabled) async {
                      setState(() {
                        _settingsProvider.playerInOCv2 = enabled;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Torn PDA will try to identify if your faction has changed to OC v2. If you would like to remain in OC v1 (e.g.: if you join an OC1 faction), revert back by using this toggle',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              )
            ],
          ),
        ),
      ),
    ];

    return buildSectionWithRows(
      title: "ORGANIZED CRIMES",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _revivingServicesSection() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Choose reviving providers",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Choose reviving providers"),
                  IconButton(
                    icon: const Icon(MdiIcons.hospitalBoxOutline),
                    color: _themeProvider.getTextColor(Colors.red.shade600),
                    onPressed: () {
                      showDialog(
                        useRootNavigator: false,
                        context: context,
                        builder: (BuildContext context) {
                          return RevivingServicesDialog();
                        },
                      );
                    },
                  ),
                ],
              ),
              Text(
                "Choose which reviving services you might want to use. If enabled, when you are in hospital you'll have the option to call one of their revivers from several places (e.g., Profile and Chaining sections).",
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
    ];

    return buildSectionWithRows(
      title: "REVIVING SERVICES",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _screenConfigurationSection() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Allow auto rotation",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Allow auto rotation")),
                  Switch(
                    value: _settingsProvider.allowScreenRotation,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.changeAllowScreenRotation = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'If enabled, the interface will rotate from portrait to landscape if the device is rotated. Be aware that landscape might not be comfortable on narrow mobile devices.',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Split screen",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Split screen")),
                  Flexible(flex: 2, child: _splitScreenDropdown()),
                ],
              ),
              Text(
                'If enabled, the device screen will be split to show the main app and the browser simultaneously. A minimum width of 800 dpi is required.',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
              if (!_settingsProvider.allowScreenRotation &&
                  _webViewProvider.splitScreenPosition != WebViewSplitPosition.off)
                Text(
                  'Allow auto rotation to use split screen on phones and foldables',
                  style: TextStyle(
                    color: Colors.orange[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Split reverts to",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Split reverts to")),
                  Flexible(flex: 2, child: _splitScreenRevertionDropdown()),
                ],
              ),
              Text(
                'When split screen is no longer active (e.g., device rotated to a width lower than 800 dpi), this option determines whether the webview or the app remains in the foreground.',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
      if (_settingsProvider.useTabsFullBrowser &&
          _webViewProvider.splitBrowsersAllowedRC &&
          _webViewProvider.splitScreenPosition != WebViewSplitPosition.off)
        SearchableRow(
          label: "Links from the app in split screen",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Links from the app in split screen")),
                    DropdownButton<SplitAppLinkTarget>(
                      value: _settingsProvider.splitAppLinkTarget,
                      items: [
                        for (final (target, label) in [
                          (SplitAppLinkTarget.browserTab, "Current tab"),
                          (SplitAppLinkTarget.browserNewTab, "New tab"),
                          (SplitAppLinkTarget.appSideTab, "Tab behind app"),
                          (SplitAppLinkTarget.appSideNewTab, "New tab, app side"),
                        ])
                          DropdownMenuItem(
                            value: target,
                            child: SizedBox(
                              width: 110,
                              child: Text(label, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12)),
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() {
                          _settingsProvider.splitAppLinkTarget = value;
                        });
                      },
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    "When the app and a browser are side by side, links tapped in the app open in the current tab or a new tab of the browser next to it, or on the app's side, which then shows the tab it was covering or a new one",
                    style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    icon: const Icon(Icons.play_circle_outline, size: 18),
                    label: const Text("See examples"),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (BuildContext context) => const SplitLinksExamplesPage()),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      SearchableRow(
        label: "High refresh rate",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(top: 10, left: 20, right: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("High refresh rate"),
                        if (_refreshRateInfo.isNotEmpty)
                          Text(
                            'Current: ${_refreshRateInfo['currentRefreshRate']?.round().toString() ?? 'Unknown'} Hz',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        if (_refreshRateInfo.isNotEmpty && _refreshRateInfo['maximumFramesPerSecond'] != null)
                          Text(
                            'Max: ${_refreshRateInfo['maximumFramesPerSecond']?.toString() ?? 'Unknown'} Hz',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                      ],
                    ),
                  ),
                  _isUpdatingRefreshRate
                      ? const SizedBox(
                          width: 48,
                          height: 28,
                          child: Center(
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            ),
                          ),
                        )
                      : Switch(
                          value: _settingsProvider.highRefreshRateEnabled,
                          onChanged: (value) {
                            setState(() {
                              _settingsProvider.changeHighRefreshRateEnabled = value;
                            });
                            _updateRefreshRateAfterChange();
                          },
                          activeTrackColor: Colors.lightGreenAccent,
                          activeThumbColor: Colors.green,
                        ),
                ],
              ),
              Text(
                Platform.isAndroid
                    ? 'Requests the highest available refresh rate for smoother scrolling. Android may lower it '
                        'when idle or to save power. Higher rates may increase battery use and device heat.'
                    : 'Enables the highest available refresh rate on supported devices (e.g., 90Hz, 120Hz). '
                        'May increase battery consumption and device heat but provides smoother animations.'
                        '\n\nNOTE: it might be necessary to restart the app after disabling this feature.',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
    ];

    return buildSectionWithRows(
      title: "SCREEN CONFIGURATION",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _themeSection() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Theme description",
        searchText: _searchText,
        filterable: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: Text(
            "Please note that the main theme selector switch is located in the drawer menu of Torn PDA. Here you will be able to select other theming options",
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 12,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      ),
      SearchableRow(
        label: "Use Material theme",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(child: Text("Use Material theme")),
              Switch(
                value: _themeProvider.useMaterial3,
                onChanged: (enabled) async {
                  _themeProvider.useMaterial3 = enabled;
                },
                activeTrackColor: Colors.lightGreenAccent,
                activeThumbColor: Colors.green,
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Sync app with device theme",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(child: Text("Sync app with device theme")),
              Switch(
                value: _settingsProvider.syncDeviceTheme,
                onChanged: (enabled) async {
                  setState(() {
                    _settingsProvider.syncDeviceTheme = enabled;
                    if (enabled) {
                      final brightness = WidgetsBinding.instance.platformDispatcher.platformBrightness;
                      if (brightness == Brightness.dark && _themeProvider.currentTheme == AppTheme.light) {
                        _themeProvider.changeTheme = AppTheme.dark;
                      } else if (brightness == Brightness.light && _themeProvider.currentTheme != AppTheme.light) {
                        _themeProvider.changeTheme = AppTheme.light;
                      }
                    }
                  });
                },
                activeTrackColor: Colors.lightGreenAccent,
                activeThumbColor: Colors.green,
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Sync app and web themes",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(child: Text("Sync app and web themes")),
              Switch(
                value: _settingsProvider.syncTornWebTheme,
                onChanged: (enabled) async {
                  setState(() {
                    _settingsProvider.syncTornWebTheme = enabled;
                  });
                },
                activeTrackColor: Colors.lightGreenAccent,
                activeThumbColor: Colors.green,
              ),
            ],
          ),
        ),
      ),
      if (_settingsProvider.syncTornWebTheme)
        SearchableRow(
          label: "Dark theme equivalent",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, right: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Dark theme equivalent")),
                    Flexible(flex: 2, child: _themeToSyncDropdown()),
                  ],
                ),
                Text(
                  "Specifies which dark theme is activated when the web or device switches to dark mode",
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
      SearchableRow(
        label: "Accesible text colors",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Accesible text colors")),
                  Switch(
                    value: _themeProvider.accesibilityNoTextColors,
                    onChanged: (enabled) async {
                      _themeProvider.accesibilityNoTextColors = enabled;
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Replaces colored texts with the default color for improved accessibility; applies only to the app, not the web.",
                style: TextStyle(
                  color: _themeProvider.mainText,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
      if (_settingsProvider.menuHeaderAnimationRemoteConfig) ...[
        SearchableRow(
          label: "Animated menu header",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, right: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Animated menu header")),
                    Switch(
                      value: _settingsProvider.animatedMenuHeader,
                      onChanged: (enabled) {
                        setState(() {
                          _settingsProvider.animatedMenuHeader = enabled;
                        });
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  "Shows a moving Torn City skyline behind the logo in the side menu. It stays still if your device "
                  "asks for reduced motion",
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
        SearchableRow(
          label: "Keep the header still",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 30, right: 20, top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Keep the header still")),
                    Switch(
                      value: _settingsProvider.stillMenuHeader,
                      onChanged: !_settingsProvider.animatedMenuHeader
                          ? null
                          : (still) {
                              setState(() {
                                _settingsProvider.stillMenuHeader = still;
                              });
                            },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  "Shows the skyline and its decorations without movement",
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
        SearchableRow(
          label: "Header theme",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 30, right: 20, top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Header theme"),
                _menuHeaderThemeDropdown(),
                Text(
                  switch (_menuHeaderTheme) {
                    menuHeaderAuto =>
                      "Shows the event of the day following Torn's calendar, or the city when there is none",
                    menuHeaderCity => "Always shows the city as usual, with no event decorations",
                    final fixed => "Always shows ${TornCelebration.values.byName(fixed).title}, whatever the date",
                  },
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ];

    return buildSectionWithRows(
      title: "THEME",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _appIconSection() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Dynamic app icons",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Dynamic app icons")),
                  Switch(
                    value: !_settingsProvider.dynamicAppIconEnabledRemoteConfig
                        ? false
                        : _settingsProvider.dynamicAppIcons,
                    onChanged: !_settingsProvider.dynamicAppIconEnabledRemoteConfig
                        ? null
                        : (enabled) async {
                            setState(() {
                              _settingsProvider.dynamicAppIcons = enabled;
                            });
                            if (enabled) {
                              _settingsProvider.appIconChangeBasedOnCondition();
                            } else {
                              _settingsProvider.appIconResetDefault();
                            }
                          },
                    activeTrackColor: _settingsProvider.dynamicAppIconEnabledRemoteConfig
                        ? Colors.lightGreenAccent
                        : Colors.grey[700],
                    activeThumbColor:
                        _settingsProvider.dynamicAppIconEnabledRemoteConfig ? Colors.green : Colors.grey[700],
                    inactiveThumbColor: !_settingsProvider.dynamicAppIconEnabledRemoteConfig ? Colors.grey[800] : null,
                  ),
                ],
              ),
              Text(
                "Allows Torn PDA to change the main app icon based on certain conditions",
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
              if (!_settingsProvider.dynamicAppIconEnabledRemoteConfig)
                Text(
                  "Deactivated remotely for the time being",
                  style: TextStyle(
                    color: Colors.orange[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
            ],
          ),
        ),
      ),
      if (_settingsProvider.dynamicAppIconEnabledRemoteConfig && _settingsProvider.dynamicAppIcons)
        SearchableRow(
          label: "Override icon",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, right: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Override icon"),
                    Flexible(child: _manualAppIconDropdown()),
                  ],
                ),
                Text(
                  "By using this option, you can manually trigger (some) app icons even if the conditions are not met",
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                if (!_settingsProvider.dynamicAppIconEnabledRemoteConfig)
                  Text(
                    "Deactivated remotely for the time being",
                    style: TextStyle(
                      color: Colors.orange[600],
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
              ],
            ),
          ),
        ),
    ];

    return buildSectionWithRows(
      title: "APP ICON",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _miscSection() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Show status color counter",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Show status color counter")),
                  Switch(
                    value: Get.find<ChainStatusController>().statusColorWidgetEnabled,
                    onChanged: (value) {
                      setState(() {
                        Get.find<ChainStatusController>().statusColorWidgetEnabled = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Shows a player status counter attached to the Torn PDA icon in the main app sections and in the browser three-dotted icon, whenever the player is hospitalised, jailed or traveling',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              )
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "App bar position",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("App bar position")),
                  Flexible(flex: 2, child: _appBarPositionDropdown()),
                ],
              ),
              Text(
                'Note: this will affect other quick access items such as the quick crimes bar in the browser',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              )
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Default launch section",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(child: Text("Default launch section")),
              Flexible(child: _openSectionDropdown()),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Drawer sections",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(child: Text("Drawer sections")),
              Flexible(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (BuildContext context) => DrawerSectionsPage(),
                      ),
                    );
                  },
                  child: const Text("Configure"),
                ),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Disable territory map",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Disable territory map")),
                  Switch(
                    value: _settingsProvider.disableTerritoryMap,
                    onChanged: (disable) {
                      setState(() => setTerritoryMapDisabled(context, disable));
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Hides the map from the menu, the city and the wars page. Also turns off its alerts and flight sharing",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      if (_flightShown && !_settingsProvider.disableTerritoryMap)
        SearchableRow(label: "Flight quality", searchText: _searchText, child: const SquawkQualitySetting()),
      SearchableRow(
        label: "Back button exits app",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Back button exits app")),
                  Flexible(child: _backButtonAppExitDropdown()),
                ],
              ),
              Text(
                "This will only have effect on certain devices, depending on your configuration. Dictates how to proceed when the app detects a back button press or swipe that would otherwise close the app. Note: in the browser, the back button always triggers backwards navigation",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              )
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Disable update notification",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Disable update notification")),
                  Switch(
                    value: _settingsProvider.disableUpdateDialog,
                    onChanged: (enabled) {
                      setState(() {
                        _settingsProvider.disableUpdateDialog = enabled;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Disable the dialog that notifies you about new PDA versions and features when the app starts",
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
    ];

    return buildSectionWithRows(
      title: "MISC",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _externalPartnersSection() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Alternative API keys",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Alternative API keys"),
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_right_outlined),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (BuildContext context) => const AlternativeKeysPage(),
                        ),
                      );
                    },
                  ),
                ],
              ),
              Text(
                "Use this section to configure alternative API keys for the external partners that Torn PDA connects with. CAUTION: ensure these other keys are working correctly, as Torn PDA is unable to check for errors and certain sections may stop working",
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              )
            ],
          ),
        ),
      ),
    ];
    return buildSectionWithRows(
      title: "EXTERNAL PARTNERS",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _apiRateSection() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Display API call rate",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Display API call rate")),
                  Switch(
                    value: _apiController.showApiRateInDrawer.value,
                    onChanged: (enabled) async {
                      setState(() {
                        _apiController.showApiRateInDrawer = RxBool(enabled);
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Enables a small progress bar on top of Torn PDA's logo in the main drawer menu, with real-time count of the number of API calls performed in the last minute",
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Warn max. call rate",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Warn max. call rate")),
                  Switch(
                    value: _apiController.showApiMaxCallWarning,
                    onChanged: (enabled) async {
                      setState(() {
                        _apiController.showApiMaxCallWarning = enabled;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "If enabled, a quick message will be shown when approaching (95 calls in 60 seconds) the maximum API call rate. This message will be then inhibited for 30 seconds",
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Delay API calls",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Delay API calls")),
                  Switch(
                    value: _apiController.delayCalls,
                    onChanged: (enabled) async {
                      setState(() {
                        _apiController.delayCalls = enabled;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Artificially delay API calls above 95 in 60 seconds to avoid hitting the max API rate. If enabled, the current queue information will be shown in the main drawer menu API bar. NOTE: this option cannot take into account API calls generated outside of Torn PDA",
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Load inventory automatically",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Load inventory automatically")),
                  Switch(
                    value: _inventoryAutoLoad,
                    onChanged: (enabled) {
                      setState(() {
                        _inventoryAutoLoad = enabled;
                      });
                      Prefs().setInventoryAutoLoad(enabled);
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "If enabled, your inventory is loaded as soon as you open Items or Foreign Stocks. Torn serves inventory "
                "by item category, one API call each (up to 25 in Items), cached for an hour. If disabled, inventory "
                "is only loaded when you tap the box icon in those sections",
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
    ];

    return buildSectionWithRows(
      title: "API CALL RATE",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _saveSettingsOnlineSection() {
    List<SearchableRow> rows = [
      if (!_settingsProvider.backupPrefsEnabledStatusRemoteConfig)
        SearchableRow(
          label: "Backup",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Text(
                      "Online backup is temporarily disabled, please check in game or Discord for more information",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.red[600],
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      if (_settingsProvider.backupPrefsEnabledStatusRemoteConfig) ...[
        SearchableRow(
          label: "Upload settings",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Upload settings")),
                    ElevatedButton(
                      child: const Icon(Icons.upload),
                      onPressed: _userProfile == null
                          ? null
                          : () {
                              showDialog(
                                useRootNavigator: false,
                                context: context,
                                builder: (BuildContext context) {
                                  return BackupSaveDialog(userProfile: _userProfile!);
                                },
                              );
                            },
                    ),
                  ],
                ),
                Text(
                  "This will allow you to backup your main app settings (e.g.: scripts, shortcuts, etc.) locally so that you can later restore them if needed or share them across different devices",
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                )
              ],
            ),
          ),
        ),
        SearchableRow(
          label: "Restore settings",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Restore settings")),
                    ElevatedButton(
                      child: const Icon(Icons.download),
                      onPressed: _userProfile == null
                          ? null
                          : () {
                              showDialog(
                                useRootNavigator: false,
                                context: context,
                                builder: (BuildContext context) {
                                  return BackupRestoreDialog(userProfile: _userProfile!);
                                },
                              );
                            },
                    ),
                  ],
                ),
                Text(
                  "This will download your saved settings and restore them in the app. Please be aware that this will overwrite your current preferences",
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                )
              ],
            ),
          ),
        ),
        SearchableRow(
          label: "Share settings",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Share settings")),
                    ElevatedButton(
                      child: const Icon(Icons.share),
                      onPressed: _userProfile == null
                          ? null
                          : () {
                              showDialog(
                                useRootNavigator: false,
                                context: context,
                                builder: (BuildContext context) {
                                  return BackupShareDialog(
                                    userProfile: _userProfile!,
                                    themeProvider: _themeProvider,
                                  );
                                },
                              );
                            },
                    ),
                  ],
                ),
                Text(
                  "This will allow you to share your settings and receive settings from other players using the player ID and a password",
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                )
              ],
            ),
          ),
        ),
        SearchableRow(
          label: "Clear backup",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Clear backup")),
                    ElevatedButton(
                      child: const Icon(Icons.delete_outline),
                      onPressed: _userProfile == null
                          ? null
                          : () async {
                              showDialog(
                                useRootNavigator: false,
                                context: context,
                                builder: (BuildContext context) {
                                  return BackupDeleteDialog(userProfile: _userProfile!);
                                },
                              );
                            },
                    ),
                  ],
                ),
                Text(
                  "In case there is an issue with your online backup when restoring or if you simply want to clear it, this will delete the online saved data",
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ];
    return buildSectionWithRows(
      title: "ONLINE BACKUP",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _saveSettingsLocalSection() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Save settings locally",
        searchText: _searchText,
        child: const Padding(
          padding: EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: PrefsBackupWidget(),
        ),
      ),
    ];

    return buildSectionWithRows(
      title: "LOCAL BACKUP",
      rows: rows,
      searchText: _searchText,
    );
  }

  Widget _troubleshootingSection() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Memory menu",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Row(
                      children: [
                        Icon(Icons.memory),
                        SizedBox(width: 5),
                        Flexible(child: Text("Show memory in drawer menu")),
                      ],
                    ),
                  ),
                  Switch(
                    value: _settingsProvider.showMemoryInDrawer,
                    onChanged: (enabled) async {
                      setState(() {
                        _settingsProvider.showMemoryInDrawer = enabled;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'This will show a small memory usage bar on below the Torn PDA\'s logo in the main drawer menu, with real-time count of the app\'s memory usage',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              )
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Memory browser",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Row(
                      children: [
                        Icon(Icons.memory),
                        SizedBox(width: 5),
                        Flexible(child: Text("Show memory in browser")),
                      ],
                    ),
                  ),
                  Switch(
                    value: _settingsProvider.showMemoryInWebview,
                    onChanged: (enabled) async {
                      setState(() {
                        _settingsProvider.showMemoryInWebview = enabled;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "This will show an icon in the browser's appbar with which you can toggle real-time information of the app's memory usage where the page title normally goes",
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
              if (_webViewProvider.bottomBarStyleEnabled)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    "NOTE: this option only works in the 'default' browser style. If have currently selected a different style!",
                    style: TextStyle(
                      color: _themeProvider.getTextColor(Colors.red),
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Test API",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Test API")),
                  ElevatedButton(
                    child: const Text("PING"),
                    onPressed: () async {
                      BotToast.showText(
                        text: "Please wait...",
                        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                        contentColor: Colors.blue,
                        duration: const Duration(seconds: 1),
                        contentPadding: const EdgeInsets.all(10),
                      );
                      final client = http.Client();
                      final times = <int>[];
                      Object? lastError;
                      for (int i = 0; i < 4; i++) {
                        final stopwatch = Stopwatch()..start();
                        try {
                          // A redirect means the API answered
                          final request = http.Request("GET", Uri.parse("https://api.torn.com/"))
                            ..followRedirects = false;
                          await client
                              .send(request)
                              .then((response) => response.stream.drain())
                              .timeout(const Duration(seconds: 15));
                          times.add(stopwatch.elapsedMilliseconds);
                        } catch (e) {
                          lastError = e;
                        }
                      }
                      client.close();

                      BotToast.showText(
                        clickClose: true,
                        text: apiPingMessage(times, 4, lastError),
                        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                        contentColor: Colors.blue,
                        duration: const Duration(seconds: 10),
                        contentPadding: const EdgeInsets.all(10),
                      );
                    },
                  ),
                ],
              ),
              Text(
                "In case you are facing connection problems, this will ping Torn's API and show whether it is reachable from your device. If it isn't, it might be due to your DNS servers (try switching from WiFi to mobile data).",
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              )
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "API Error Log",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("API Error Log")),
                  ElevatedButton.icon(
                    label: const Text("View"),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => ApiErrorDialog(),
                      );
                    },
                  ),
                ],
              ),
              Text(
                "If you ever need to inspect recent API failures (v1 or v2), open the error history here.",
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Enable debug messages",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Enable debug messages")),
                  Switch(
                    value: _settingsProvider.debugMessages,
                    onChanged: (enabled) async {
                      setState(() {
                        _settingsProvider.debugMessages = enabled;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Enable specific debug messages for app failure testing. This is an advanced feature that may generate extra error messages; do not use unless requested.',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              )
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Reset tutorials",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Reset tutorials")),
                  ElevatedButton(
                    child: const Text("CLEAR"),
                    onPressed: () async {
                      _settingsProvider.clearShowCases();
                    },
                  ),
                ],
              ),
              Text(
                "This will clear all the app's tutorial pop-ups so you can review them again. Note that some tutorials (e.g., those in the browser) require an app restart to fully reset.",
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              )
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Reset Chaining Settings",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Reset Chaining Settings")),
                  ElevatedButton(
                    child: const Text("RESET", style: TextStyle(color: Colors.white)),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (BuildContext context) {
                          return AlertDialog(
                            title: const Text("Reset Chaining Settings"),
                            content: const Text("This will reset all your War/Chaining sorting preferences, "
                                "smart score weights, and filters to their default values."),
                            actions: [
                              TextButton(
                                child: const Text("Cancel"),
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                              TextButton(
                                child: const Text("Reset", style: TextStyle(color: Colors.red)),
                                onPressed: () async {
                                  Navigator.of(context).pop();
                                  var defaultSettings = WarSettings();
                                  await Prefs().setWarSettings(defaultSettings);

                                  try {
                                    if (Get.isRegistered<WarController>()) {
                                      var warController = Get.find<WarController>();
                                      warController.warSettings = defaultSettings;
                                      warController.update();
                                    }
                                  } catch (e) {
                                    //
                                  }

                                  BotToast.showText(
                                    text: "Chaining settings reset to defaults",
                                    textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                                    contentColor: Colors.green,
                                    duration: const Duration(seconds: 3),
                                  );
                                },
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
              Text(
                "If you experience issues with sorting or filters in the War page, use this button to restore default values.",
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
    ];

    return buildSectionWithRows(
      title: "TROUBLESHOOTING",
      rows: rows,
      searchText: _searchText,
    );
  }

  DropdownButton _splitScreenDropdown() {
    return DropdownButton<WebViewSplitPosition>(
      value: _webViewProvider.splitScreenPosition,
      items: const [
        DropdownMenuItem(
          value: WebViewSplitPosition.off,
          child: SizedBox(
            width: 120,
            child: Text(
              "Off",
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 14),
            ),
          ),
        ),
        DropdownMenuItem(
          value: WebViewSplitPosition.left,
          child: SizedBox(
            width: 120,
            child: Text(
              "Browser left",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: WebViewSplitPosition.right,
          child: SizedBox(
            width: 120,
            child: Text(
              "Browser right",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) {
        setState(() {
          _webViewProvider.splitScreenPosition = value!;
          if (value == WebViewSplitPosition.off) {
            _webViewProvider.browserShowInForeground = false;
          } else {
            if (MediaQuery.sizeOf(context).width >= kSplitScreenMinWidth) {
              _webViewProvider.webViewSplitActive = true;

              // Force stackview convertion from Container if it still hasn't happened
              _webViewProvider.browserForegroundWithSplitTransition();
            }
          }
        });
      },
    );
  }

  DropdownButton _manualAppIconDropdown() {
    return DropdownButton<String>(
      value: _settingsProvider.dynamicAppIconsManual,
      items: const [
        DropdownMenuItem(
          value: "off",
          child: SizedBox(
            width: 120,
            child: Text(
              "Off",
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 14),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "awareness",
          child: SizedBox(
            width: 120,
            child: Text(
              "Awareness",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "halloween",
          child: SizedBox(
            width: 120,
            child: Text(
              "Halloween",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "christmas",
          child: SizedBox(
            width: 120,
            child: Text(
              "Christmas",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "stvalentine",
          child: SizedBox(
            width: 120,
            child: Text(
              "Valentine's Day",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "stpatrick",
          child: SizedBox(
            width: 120,
            child: Text(
              "St. Patrick's Day",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "easter",
          child: SizedBox(
            width: 120,
            child: Text(
              "Easter Egg Hunt",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          _settingsProvider.dynamicAppIconsManual = value;
          _settingsProvider.appIconChangeBasedOnCondition();
        });
      },
    );
  }

  DropdownButton _splitScreenRevertionDropdown() {
    return DropdownButton<bool>(
      value: _webViewProvider.splitScreenRevertsToApp,
      items: const [
        DropdownMenuItem(
          value: true,
          child: SizedBox(
            width: 80,
            child: Text(
              "App",
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 14),
            ),
          ),
        ),
        DropdownMenuItem(
          value: false,
          child: SizedBox(
            width: 80,
            child: Text(
              "Browser",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) {
        setState(() {
          _webViewProvider.splitScreenRevertsToApp = value!;
        });
      },
    );
  }

  DropdownButton _openSectionDropdown() {
    return DropdownButton<String>(
      value: _openSectionValue,
      items: [
        const DropdownMenuItem(
          value: "browser",
          child: SizedBox(
            width: 80,
            child: Text(
              "Browser",
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 14, fontStyle: FontStyle.italic),
            ),
          ),
        ),
        const DropdownMenuItem(
          value: "browser_full",
          child: SizedBox(
            width: 80,
            child: Text(
              "Browser (full screen)",
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 14, fontStyle: FontStyle.italic),
            ),
          ),
        ),
        ...DrawerSection.values.where((section) => !section.hiddenHere).map((section) {
          return DropdownMenuItem(
            value: section.name,
            child: SizedBox(
              width: 80,
              child: Text(
                section.title,
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 14),
              ),
            ),
          );
        }),
      ],
      onChanged: (value) {
        Prefs().setDefaultSection(value!);
        setState(() {
          _openSectionValue = value;
        });
      },
    );
  }

  DropdownButton _backButtonAppExitDropdown() {
    return DropdownButton<String>(
      value: _onAppExitValue,
      items: const [
        DropdownMenuItem(
          value: "stay",
          child: SizedBox(
            width: 60,
            child: Text(
              "Stay",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "exit",
          child: SizedBox(
            width: 60,
            child: Text(
              "Exit",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) {
        _settingsProvider.changeOnAppExit = value;
        setState(() {
          _onAppExitValue = value;
        });
      },
    );
  }

  DropdownButton _openBrowserDropdown() {
    return DropdownButton<String>(
      value: _openBrowserValue,
      items: const [
        DropdownMenuItem(
          value: "0",
          child: SizedBox(
            width: 65,
            child: Text(
              "In-App",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "1",
          child: SizedBox(
            width: 65,
            child: Text(
              "External",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) async {
        if (value == '0') {
          _settingsProvider.changeBrowser = BrowserSetting.app;
        } else {
          _settingsProvider.changeBrowser = BrowserSetting.external;

          if (Platform.isAndroid) {
            await showDialog(
              useRootNavigator: false,
              context: context,
              barrierDismissible: false,
              builder: (context) {
                return AppLinksBrowserDialog();
              },
            );
          }
        }
        setState(() {
          _openBrowserValue = value;
        });
      },
    );
  }

  DropdownButton _timeFormatDropdown() {
    return DropdownButton<String>(
      value: _timeFormatValue,
      items: const [
        DropdownMenuItem(
          value: "0",
          child: SizedBox(
            width: 60,
            child: Text(
              "24 hours",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "1",
          child: SizedBox(
            width: 60,
            child: Text(
              "12 hours",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) {
        if (value == '0') {
          _settingsProvider.changeTimeFormat = TimeFormatSetting.h24;
        } else {
          _settingsProvider.changeTimeFormat = TimeFormatSetting.h12;
        }
        setState(() {
          _timeFormatValue = value;
        });
      },
    );
  }

  DropdownButton _timeZoneDropdown() {
    return DropdownButton<String>(
      value: _timeZoneValue,
      items: const [
        DropdownMenuItem(
          value: "0",
          child: SizedBox(
            width: 135,
            child: Text(
              "Local Time (LT)",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "1",
          child: SizedBox(
            width: 135,
            child: Text(
              "Torn City Time (TCT)",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) {
        if (value == '0') {
          _settingsProvider.changeTimeZone = TimeZoneSetting.localTime;
        } else {
          _settingsProvider.changeTimeZone = TimeZoneSetting.tornTime;
        }
        setState(() {
          _timeZoneValue = value;
        });
      },
    );
  }

  DropdownButton _dateInClockDropdown() {
    return DropdownButton<String>(
      value: _settingsProvider.showDateInClock,
      items: const [
        DropdownMenuItem(
          value: "off",
          child: SizedBox(
            width: 80,
            child: Text(
              "Off",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "dayfirst",
          child: SizedBox(
            width: 80,
            child: Text(
              "On (d/m)",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "monthfirst",
          child: SizedBox(
            width: 80,
            child: Text(
              "On (m/d)",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) {
        setState(() {
          _settingsProvider.changeShowDateInClock = value!;
        });
      },
    );
  }

  DropdownButton _secondsInClockDropdown() {
    return DropdownButton<bool>(
      value: _settingsProvider.showSecondsInClock,
      items: const [
        DropdownMenuItem(
          value: true,
          child: SizedBox(
            width: 60,
            child: Text(
              "Show",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: false,
          child: SizedBox(
            width: 60,
            child: Text(
              "Hide",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) {
        setState(() {
          _settingsProvider.changeShowSecondsInClock = value!;
        });
      },
    );
  }

  Widget _vibrationDropdown() {
    if (_androidSdk < 26) {
      return const Text(
        'This functionality is only available in Android 8 (API 26 - Oreo) or higher, sorry!',
        style: TextStyle(
          color: Colors.red,
          fontSize: 10,
        ),
      );
    }

    return DropdownButton<String>(
      value: _vibrationValue,
      items: const [
        DropdownMenuItem(
          value: "no-vib",
          child: SizedBox(
            width: 80,
            child: Text(
              "Off",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "short",
          child: SizedBox(
            width: 80,
            child: Text(
              "Short",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "medium",
          child: SizedBox(
            width: 80,
            child: Text(
              "Medium",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "long",
          child: SizedBox(
            width: 80,
            child: Text(
              "Long",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) async {
        // Deletes current channels and create new ones
        reconfigureNotificationChannels(mod: value);
        // Update channel preferences
        FirestoreHelper().setVibrationPattern(value);
        Prefs().setVibrationPattern(value!);
        setState(() {
          _vibrationValue = value;
        });

        if ((await Vibration.hasVibrator())) {
          if (value == 'short') {
            Vibration.vibrate(pattern: [0, 400]);
          } else if (value == 'medium') {
            Vibration.vibrate(pattern: [0, 400, 400, 400, 400]);
          } else if (value == 'long') {
            Vibration.vibrate(pattern: [0, 400, 400, 600, 400, 800, 400, 1000]);
          }
        }
      },
    );
  }

  DropdownButton _spiesSourceDropdown() {
    return DropdownButton<SpiesSource>(
      value: _spyController.spiesSource,
      items: const [
        DropdownMenuItem(
          value: SpiesSource.yata,
          child: SizedBox(
            width: 85,
            child: Text(
              "YATA",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: SpiesSource.tornStats,
          child: SizedBox(
            width: 85,
            child: Text(
              "Torn Stats",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) {
        setState(() {
          if (value == SpiesSource.yata) {
            _spyController.spiesSource = SpiesSource.yata;
          } else {
            _spyController.spiesSource = SpiesSource.tornStats;
          }
        });
      },
    );
  }

  DropdownButton _naturalNerveBarSourceDropdown() {
    return DropdownButton<NaturalNerveBarSource>(
      value: _settingsProvider.naturalNerveBarSource,
      items: const [
        DropdownMenuItem(
          value: NaturalNerveBarSource.off,
          child: SizedBox(
            width: 85,
            child: Text(
              "Disabled",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: NaturalNerveBarSource.yata,
          child: SizedBox(
            width: 85,
            child: Text(
              "YATA",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: NaturalNerveBarSource.tornStats,
          child: SizedBox(
            width: 85,
            child: Text(
              "Torn Stats",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) {
        setState(() {
          if (value == NaturalNerveBarSource.yata) {
            _settingsProvider.naturalNerveBarSource = NaturalNerveBarSource.yata;
          } else if (value == NaturalNerveBarSource.tornStats) {
            _settingsProvider.naturalNerveBarSource = NaturalNerveBarSource.tornStats;
          } else {
            _settingsProvider.naturalNerveBarSource = NaturalNerveBarSource.off;
          }
        });
      },
    );
  }

  DropdownButton _themeToSyncDropdown() {
    return DropdownButton<String>(
      value: _settingsProvider.darkThemeToSyncFromWeb,
      items: const [
        DropdownMenuItem(
          value: "dark",
          child: SizedBox(
            width: 100,
            child: Text(
              "Dark",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "extraDark",
          child: SizedBox(
            width: 100,
            child: Text(
              "Extra Dark",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          _settingsProvider.darkThemeToSyncFromWeb = value;
        });
      },
    );
  }

  // A saved theme without a sky counts as city
  String get _menuHeaderTheme {
    final saved = _settingsProvider.menuHeaderTheme;
    final drawn = skyThemes.keys.any((celebration) => celebration.name == saved);
    return saved == menuHeaderAuto || drawn ? saved : menuHeaderCity;
  }

  DropdownButton _menuHeaderThemeDropdown() {
    const style = TextStyle(fontSize: 14);
    return DropdownButton<String>(
      isExpanded: true,
      value: _menuHeaderTheme,
      items: [
        const DropdownMenuItem(value: menuHeaderAuto, child: Text("Automatic (Torn's calendar)", style: style)),
        const DropdownMenuItem(value: menuHeaderCity, child: Text("City only", style: style)),
        for (final celebration in skyThemes.keys)
          DropdownMenuItem(
            value: celebration.name,
            child: Text("Always: ${celebration.title}", style: style),
          ),
      ],
      onChanged: !_settingsProvider.animatedMenuHeader
          ? null
          : (value) {
              if (value == null) return;
              setState(() {
                _settingsProvider.menuHeaderTheme = value;
              });
            },
    );
  }

  DropdownButton _appBarPositionDropdown() {
    return DropdownButton<String>(
      value: _appBarPosition,
      items: const [
        DropdownMenuItem(
          value: "top",
          child: SizedBox(
            width: 58,
            child: Text(
              "Top",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "bottom",
          child: SizedBox(
            width: 58,
            child: Text(
              "Bottom",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) {
        if (value == "top") {
          _settingsProvider.changeAppBarTop = true;
        } else {
          _settingsProvider.changeAppBarTop = false;
        }
        setState(() {
          _appBarPosition = value;
          if (value == "bottom") {
            _extraMargin = 50;
          }
        });
      },
    );
  }

  Future<void> _getApiDetails({required bool userTriggered, required String currentKey}) async {
    final InventoryProvider inventoryProvider = context.read<InventoryProvider>();
    final territoryAlerts = context.read<TerritoryAlertsController>();
    int errorPlayerId = 0;
    dynamic firebaseErrorUser;

    try {
      setState(() {
        _apiIsLoading = true;
      });

      final dynamic myProfile = await ApiCallsV1.getOwnProfileBasic(forcedApiKey: currentKey);
      if (myProfile is OwnProfileBasic) {
        myProfile
          ..userApiKey = currentKey
          ..userApiKeyValid = true;
        UserHelper.setUserDetails(userDetails: myProfile);
        if (userTriggered) inventoryProvider.clear();

        setState(() {
          _apiIsLoading = false;
          _apiError = false;
          _userProfile = myProfile;
        });

        final uc = Get.find<UserController>();
        if (uc.playerId == 0 && myProfile.playerId != null) {
          uc.playerId = myProfile.playerId!;
          uc.apiKey = myProfile.userApiKey;
          uc.playerName = myProfile.name!;
          uc.factionId = myProfile.faction?.factionId ?? 0;
          uc.companyId = myProfile.job?.companyId ?? 0;
        }
        if (userTriggered) territoryAlerts.resubscribe();

        errorPlayerId = uc.playerId;

        // Firestore uploading, but only if "Load" pressed by user
        if (userTriggered) {
          setState(() {
            _expandableController.expanded = false;
          });

          if (!Platform.isWindows) analytics?.logEvent(name: "api_key_loaded");

          if (!Platform.isWindows) {
            try {
              // See note in [firebase_auth.dart]
              final reusedSession = await FirestoreHelper().waitForKeyRemoval();
              final firebaseUser = firebaseErrorUser = await firebaseAuth.getUID();
              bool newSession = reusedSession;
              // Only sign in if there is currently no user registered (to avoid duplicates)
              if (firebaseUser == null || (firebaseUser is User && firebaseUser.uid.isEmpty)) {
                final User? newFirebaseUser = await (firebaseAuth.signInAnon());

                if (newFirebaseUser == null) {
                  log("Settings: Firebase anonymous sign-in failed, continuing without Firebase");
                } else {
                  newSession = true;
                  FirestoreHelper().markSignedIn();
                  log("Settings: signed in with UID ${newFirebaseUser.uid}");
                }
              } else {
                log("Settings: existing user UID ${firebaseUser.uid}");
              }

              final restored = await FirestoreHelper().restoreAlertsFromLocalSnapshot(
                myProfile.playerId,
                newSession: newSession,
              );
              if (restored != null && restored.activeAlerts.isNotEmpty) {
                BotToast.showText(
                  text: "Your alerts have been restored",
                  textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                  contentColor: Colors.green,
                  duration: const Duration(seconds: 5),
                  contentPadding: const EdgeInsets.all(10),
                );
              }

              await FirestoreHelper().uploadUsersProfileDetail(myProfile, userTriggered: true);
              await FirestoreHelper().uploadLastActiveTimeAndTokensToFirebase(DateTime.now().millisecondsSinceEpoch);
              if (Platform.isAndroid) {
                FirestoreHelper().setVibrationPattern(_vibrationValue);
              }
            } catch (firebaseError) {
              log("Settings: Firebase/Firestore operations failed, continuing: $firebaseError");
            }
          } else {
            log("Windows: skipping Firestore sign up!");
          }

          // Signal stat counter initialization
          widget.statsController.logFirstLoginEver();

          // Update the home widget if it's installed
          if (Platform.isAndroid) {
            if ((await getInstalledWidgetsInfo()).anyWidgetInstalled) {
              fetchAndPersistWidgetData();
            }
          } else if (Platform.isIOS) {
            refreshIosWidget();
          }
        }
      } else if (myProfile is ApiError) {
        setState(() {
          _apiIsLoading = false;
          _userProfile = null;
          _apiError = true;
          _errorReason = myProfile.errorReason;
          _errorDetails = myProfile.pdaErrorDetails;
          _expandableController.expanded = true;
        });
        // We'll only remove the user if the key is invalid, otherwise we
        // risk removing it if we access the Settings page with no internet
        // connectivity
        if (myProfile.errorId == 2) {
          UserHelper.removeUser();
          inventoryProvider.clear();
        }
      }
    } catch (e, stack) {
      if (!Platform.isWindows) {
        FirebaseCrashlytics.instance.log("PDA Crash at LOAD API KEY. Error: $e. Stack: $stack");
        FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          information: ['ID: $errorPlayerId', 'Firebase User UID: ${firebaseErrorUser?.uid}'],
        );
      }
    }
  }

  Future _restorePreferences() async {
    if (Platform.isAndroid) {
      final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
      final AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;
      _androidSdk = androidInfo.version.sdkInt;
    }

    await Prefs().getDefaultSection().then((onValue) {
      // Migrate old numeric default section to symbolic names
      String migrated = onValue;
      final numericTry = int.tryParse(onValue);
      if (numericTry != null) {
        migrated = DrawerSection.fromIndex(numericTry).name;
      }
      setState(() {
        _openSectionValue = migrated;
      });
    });

    if (UserHelper.isApiKeyValid) {
      String savedKey = UserHelper.apiKey;
      setState(() {
        _apiKeyInputController.text = UserHelper.apiKey;
        _apiIsLoading = true;
      });
      _getApiDetails(userTriggered: false, currentKey: savedKey);
    }

    final onAppExit = _settingsProvider.onBackButtonAppExit;
    setState(() {
      switch (onAppExit) {
        case 'exit':
          _onAppExitValue = 'exit';
        case 'stay':
          _onAppExitValue = 'stay';
      }
    });

    final browser = _settingsProvider.currentBrowser;
    setState(() {
      switch (browser) {
        case BrowserSetting.app:
          _openBrowserValue = '0';
        case BrowserSetting.external:
          _openBrowserValue = '1';
      }
    });

    final timeFormat = _settingsProvider.currentTimeFormat;
    setState(() {
      switch (timeFormat) {
        case TimeFormatSetting.h24:
          _timeFormatValue = '0';
        case TimeFormatSetting.h12:
          _timeFormatValue = '1';
      }
    });

    final timeZone = _settingsProvider.currentTimeZone;
    setState(() {
      switch (timeZone) {
        case TimeZoneSetting.localTime:
          _timeZoneValue = '0';
        case TimeZoneSetting.tornTime:
          _timeZoneValue = '1';
      }
    });

    final appBarPosition = _settingsProvider.appBarTop;
    setState(() {
      appBarPosition ? _appBarPosition = 'top' : _appBarPosition = 'bottom';
    });

    final alertsVibration = await Prefs().getVibrationPattern();
    final manualAlarmSound = await Prefs().getManualAlarmSound();
    final manualAlarmVibration = await Prefs().getManualAlarmVibration();
    final inventoryAutoLoad = await Prefs().getInventoryAutoLoad();

    setState(() {
      _inventoryAutoLoad = inventoryAutoLoad;
      _removeNotificationsLaunch = _settingsProvider.removeNotificationsOnLaunch;
      _vibrationValue = alertsVibration;
      _manualAlarmSound = manualAlarmSound;
      _manualAlarmVibration = manualAlarmVibration;
    });
  }

  DropdownButton _shortcutTileDropdown() {
    return DropdownButton<String>(
      value: _shortcutsProvider.shortcutTile,
      items: const [
        DropdownMenuItem(
          value: "both",
          child: SizedBox(
            width: 90,
            child: Text(
              "Icon and text",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "icon",
          child: SizedBox(
            width: 90,
            child: Text(
              "Only icon",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "text",
          child: SizedBox(
            width: 90,
            child: Text(
              "Only text",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) {
        setState(() {
          _shortcutsProvider.changeShortcutTile(value!);
        });
      },
    );
  }

  DropdownButton _shortcutMenuDropdown() {
    return DropdownButton<String>(
      value: _shortcutsProvider.shortcutMenu,
      items: const [
        DropdownMenuItem(
          value: "carousel",
          child: SizedBox(
            width: 67,
            child: Text(
              "Carousel",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "grid",
          child: SizedBox(
            width: 67,
            child: Text(
              "Grid",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
        DropdownMenuItem(
          value: "gridcarousel",
          child: SizedBox(
            width: 100,
            child: Text(
              "Grid carousel",
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
      onChanged: (value) {
        setState(() {
          _shortcutsProvider.changeShortcutMenu(value!);
        });
      },
    );
  }

  Widget _appWidgetCooldownTapDestinationSelector() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(25, 0, 20, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          const Flexible(
            child: Row(
              children: [
                Icon(Icons.keyboard_arrow_right_outlined),
                Flexible(
                  child: Padding(
                    padding: EdgeInsets.only(left: 10),
                    child: Text(
                      "Cooldown tap opens",
                      style: TextStyle(
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          DropdownButton<String>(
            value: _settingsProvider.appwidgetCooldownTapOpenBrowserDestination,
            items: const [
              DropdownMenuItem(
                value: "own",
                child: SizedBox(
                  width: 110,
                  child: Text(
                    "Own items",
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              DropdownMenuItem(
                value: "faction",
                child: SizedBox(
                  width: 110,
                  child: Text(
                    "Faction items",
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
            onChanged: (value) async {
              setState(() {
                _settingsProvider.appwidgetCooldownTapOpenBrowserDestination = value!;
              });
            },
          ),
        ],
      ),
    );
  }

  Future<void> _loadRefreshRateInfo() async {
    try {
      final info = await _settingsProvider.getRefreshRateInfo();
      if (mounted) {
        setState(() {
          _refreshRateInfo = info;
        });
      }
    } catch (e) {
      log('Error loading refresh rate info: $e');
    }
  }

  Future<void> _updateRefreshRateAfterChange() async {
    setState(() {
      _isUpdatingRefreshRate = true;
    });

    // Wait for the settings to take effect
    await Future.delayed(const Duration(milliseconds: 1000));
    await _loadRefreshRateInfo();

    if (mounted) {
      setState(() {
        _isUpdatingRefreshRate = false;
      });
    }
  }
}

class SearchableRow extends StatelessWidget {
  // [filterable] allows certain rows (such as explanatory text)
  // to be excluded from filtering, so they only show when there's no active query
  final String label;
  final bool filterable;
  final Widget child;
  final String searchText;

  const SearchableRow({
    super.key,
    required this.label,
    required this.child,
    required this.searchText,
    this.filterable = true,
  });

  @override
  Widget build(BuildContext context) {
    return child;
  }
}

Widget buildSectionWithRows({
  required String title,
  required List<SearchableRow> rows,
  required String searchText,
}) {
  // "showAll" forces all rows to be visible if the section title matches the search text
  // This ensures a search for the section name displays all rows in that section.
  bool showAll = searchText.isNotEmpty && title.toLowerCase().contains(searchText.toLowerCase());

  // For each filterable row, we show it if there's no search query,
  // or if its label contains the search text, or if showAll is true
  List<bool> isVisible = List.filled(rows.length, false);
  for (int i = 0; i < rows.length; i++) {
    SearchableRow row = rows[i];
    if (row.filterable) {
      isVisible[i] = searchText.isEmpty || row.label.toLowerCase().contains(searchText.toLowerCase()) || showAll;
    } else {
      isVisible[i] = searchText.isEmpty || (i > 0 && isVisible[i - 1]);
    }
  }

  List<Widget> visibleWidgets = [];
  for (int i = 0; i < rows.length; i++) {
    if (isVisible[i]) {
      visibleWidgets.add(rows[i].child);
    }
  }

  if (visibleWidgets.isEmpty) return const SizedBox.shrink();

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // Section title is always displayed when the section has visible content
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(title, style: const TextStyle(fontSize: 10)),
        ],
      ),
      ...visibleWidgets,
    ],
  );
}
