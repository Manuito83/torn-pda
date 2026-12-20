// Dart imports:
import 'dart:async';
import 'dart:io';

// Flutter imports:
import 'package:bot_toast/bot_toast.dart';
import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';

// Package imports:
import 'package:provider/provider.dart';
import 'package:torn_pda/models/webview/hcpp_decision.dart';
import 'package:torn_pda/drawer.dart';
import 'package:torn_pda/main.dart';

// Project imports:
import 'package:torn_pda/pages/settings/friendly_factions.dart';
import 'package:torn_pda/pages/settings/userscripts_page.dart';
import 'package:torn_pda/pages/settings_page.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/userscripts_provider.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/utils/script_storage.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/user_helper.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';
import 'package:torn_pda/widgets/settings/chat_highlight_word_dialog.dart';
import 'package:torn_pda/widgets/pda_browser_icon.dart';
import 'package:torn_pda/pages/settings/locked_tab_exceptions_page.dart';
import 'package:torn_pda/widgets/pda_scaffold.dart';
import 'package:torn_pda/widgets/webviews/browser_text_live_panel.dart';
import 'package:torn_pda/widgets/webviews/tabs_wipe_dialog.dart';
import 'package:torn_pda/widgets/webviews/fullscreen_header_doubletap_warning.dart';
import 'package:torn_pda/widgets/webviews/webview_fab.dart';

class SettingsBrowserPage extends StatefulWidget {
  const SettingsBrowserPage({super.key, this.highlightItem});

  /// Optional item key to auto-scroll to and highlight (e.g. 'clear-cache').
  final String? highlightItem;

  @override
  SettingsBrowserPageState createState() => SettingsBrowserPageState();
}

class SettingsBrowserPageState extends State<SettingsBrowserPage> {
  Timer? _ticker;

  Future? _preferencesRestored;

  late bool _highlightChat;
  Color _highlightColor = const Color(0xff7ca900);

  int? _browserStyle = 0;

  final _travelMoneyWarningFormKey = GlobalKey<FormState>();

  // Scroll-to-highlight support
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _highlightTargetKey = GlobalKey();
  bool _showHighlight = false;

  late ThemeProvider _themeProvider;
  late SettingsProvider _settingsProvider;
  late UserScriptsProvider _userScriptsProvider;
  late WebViewProvider _webViewProvider;

  final List<TabsWipeTimeRange> tabsRemoveTimeRangesList = [
    TabsWipeTimeRange.oneDay,
    TabsWipeTimeRange.twoDays,
    TabsWipeTimeRange.threeDays,
    TabsWipeTimeRange.fiveDays,
    TabsWipeTimeRange.sevenDays,
    TabsWipeTimeRange.fifteenDays,
    TabsWipeTimeRange.oneMonth,
  ];

  // SEARCH #######
  bool _isSearching = false;
  String _searchText = '';
  final FocusNode _searchFocusNode = FocusNode();
  final TextEditingController _searchController = TextEditingController();
  List<Widget> buildFilteredSections() {
    List<Widget> sections = [
      _general(),
      _userScripts(),
      _tabs(),
      _fab(),
      _downloads(),
      _fullScreen(),
      _deepLinks(),
      _textScale(),
      _chat(),
      _travel(),
      _shops(),
      _energyExpenditureWarning(),
      _travelExpenditureWarning(),
      _profile(),
      _factions(),
      if (Platform.isIOS) _linkPreview(),
      _gestures(),
      _memory(),
      _maintenance(),
    ];

    // Filter out empty sections
    sections = sections.where((widget) => widget is! SizedBox).toList();

    if (sections.isEmpty) return sections;

    // If only one section is visible, return it without any divider
    if (sections.length == 1) return sections;

    List<Widget> finalSections = [];
    for (int i = 0; i < sections.length; i++) {
      if (i > 0) {
        finalSections.add(const Column(children: [SizedBox(height: 20), Divider(), SizedBox(height: 10)]));
      }

      finalSections.add(sections[i]);
    }
    return finalSections;
  }
  // SEARCH END #######

  late StreamSubscription _willPopSubscription;
  late final Future<({bool active, bool launched, bool tripped})> _hcppState = _readHcppState();
  bool _hcppTouched = false;

  Future<({bool active, bool launched, bool tripped})> _readHcppState() async {
    const channel = MethodChannel('tornpda.channel');
    return (
      active: await HybridAndroidViewController.checkIfSupported(),
      launched: await channel.invokeMethod<bool>("hcppLaunched") ?? false,
      tripped: await channel.invokeMethod<bool>("hcppTripped") ?? false,
    );
  }

  @override
  void initState() {
    super.initState();
    _settingsProvider = Provider.of<SettingsProvider>(context, listen: false);
    _userScriptsProvider = Provider.of<UserScriptsProvider>(context, listen: false);

    _preferencesRestored = _restorePreferences().then((_) {
      if (widget.highlightItem != null) {
        // Wait for the widget tree to be laid out, then scroll to the target
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToHighlightedItem());
      }
    });

    routeWithDrawer = false;
    routeName = "settings_browser";
    _willPopSubscription = _settingsProvider.willPopShouldGoBackStream.stream.listen((event) {
      if (mounted && routeName == "settings_browser") _goBack();
    });
  }

  @override
  Widget build(BuildContext context) {
    _webViewProvider = Provider.of<WebViewProvider>(context, listen: true);
    _themeProvider = Provider.of<ThemeProvider>(context);
    return PdaScaffold(
      appBar: buildAppBar(),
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
                  controller: _scrollController,
                  child: Column(
                    children: [const SizedBox(height: 15), ...buildFilteredSections(), const SizedBox(height: 40)],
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

  Widget _general() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Browser style",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Browser style")),
                  _browserStyleDropdown(),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(
                  "There are three browser styles available, all sharing the same functionality. Please have a look at the Tips section for more information, or try them for yourself!",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
      ),
      if (_webViewProvider.bottomBarStyleEnabled)
        SearchableRow(
          label: "Tabs below navigation bar",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Tabs below navigation bar")),
                    Switch(
                      value: _webViewProvider.browserBottomBarStylePlaceTabsAtBottom,
                      onChanged: (value) {
                        setState(() {
                          _webViewProvider.browserBottomBarStylePlaceTabsAtBottom = value;
                        });
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    'If enabled, browser tabs will be placed at the very bottom of the browser window (below the "close" button and navigation controls)',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ),
              ],
            ),
          ),
        ),
      SearchableRow(
        label: "Show load bar",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(child: Text("Show load bar")),
              Switch(
                value: _settingsProvider.loadBarBrowser,
                onChanged: (value) {
                  setState(() {
                    _settingsProvider.changeLoadBarBrowser = value;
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
        label: "Restore scroll on reload",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Restore scroll on reload")),
                  Switch(
                    value: _settingsProvider.restoreScrollAfterReload,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.restoreScrollAfterReload = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(
                  'When reloading a page, the browser will return to the same scroll position it was at before the reload',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Refresh method",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Refresh method")),
                  _refreshMethodDropdown(),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(
                  'The browser has pull to refresh functionality. However, you can get an extra refresh icon if it\'s useful for certain situations (e.g. jail or hospital)',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
      ),
      if (_browserStyle == 0)
        SearchableRow(
          label: "Show navigation arrows",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Show navigation arrows")),
                    _navArrowsDropdown(),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    'When using the default browser style, forward and backward navigation arrows will be shown by default when using a wide enough screen. You can disable them or make them also visible on narrower screens (bear in mind that this might interfere with the space available for page title)',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ),
              ],
            ),
          ),
        ),
      SearchableRow(
        label: "Dismiss keyboard on close",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Dismiss keyboard on close")),
                  Switch(
                    value: _webViewProvider.dismissKeyboardOnBrowserClose,
                    onChanged: (value) {
                      setState(() {
                        _webViewProvider.dismissKeyboardOnBrowserClose = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(
                  "Automatically dismiss the keyboard when the browser is sent to the background",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
      ),
    ];

    return buildSectionWithRows(title: 'GENERAL', rows: rows, searchText: _searchText);
  }

  Widget _userScripts() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Enable custom user scripts",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Enable custom user scripts")),
                  Switch(
                    value: _userScriptsProvider.userScriptsEnabled,
                    onChanged: (value) {
                      setState(() {
                        _userScriptsProvider.setUserScriptsEnabled = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'You can load custom user scripts in the browser (this feature does not currently work when using the browser for chaining)',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      if (_userScriptsProvider.userScriptsEnabled)
        SearchableRow(
          label: "Notify for Script Updates",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Flexible(child: Text("Notify for Script Updates")),
                Switch(
                  value: _userScriptsProvider.userScriptsNotifyUpdates,
                  onChanged: (value) {
                    setState(() {
                      _userScriptsProvider.setUserScriptsNotifyUpdates = value;
                    });
                  },
                  activeTrackColor: Colors.lightGreenAccent,
                  activeThumbColor: Colors.green,
                ),
              ],
            ),
          ),
        ),
      if (_userScriptsProvider.userScriptsEnabled)
        SearchableRow(
          label: "Manage scripts",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Flexible(child: Text("Manage scripts")),
                IconButton(
                  icon: const Icon(MdiIcons.script),
                  onPressed: () {
                    if (_userScriptsProvider.isInSafeMode) {
                      _userScriptsProvider.showSafeModeWarning();
                      return;
                    }
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        settings: const RouteSettings(name: 'userscripts'),
                        builder: (BuildContext context) => const UserScriptsPage(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
    ];

    return buildSectionWithRows(title: 'USER SCRIPTS', rows: rows, searchText: _searchText);
  }

  Widget _tabs() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Tabs description",
        searchText: _searchText,
        filterable: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 5, 20, 5),
          child: Text(
            'Tabs might increase memory and processor usage; be sure that you get familiar with how tabs work (see the Tips section). It is highly recommended to use tabs to improve your Torn PDA experience.',
            style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
          ),
        ),
      ),
      SearchableRow(
        label: "Use tabs in browser",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(child: Text("Use tabs in browser")),
              Switch(
                value: _settingsProvider.useTabsFullBrowser,
                onChanged: (value) {
                  setState(() {
                    _settingsProvider.changeUseTabsFullBrowser = value;
                  });
                  if (!value) {
                    Prefs().setHideTabs(false);
                  }
                },
                activeTrackColor: Colors.lightGreenAccent,
                activeThumbColor: Colors.green,
              ),
            ],
          ),
        ),
      ),
      if (_settingsProvider.useTabsFullBrowser)
        SearchableRow(
          label: "Automatically change to new tab from link",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Automatically change to new tab from link")),
                    Switch(
                      value: _webViewProvider.automaticChangeToNewTabFromURL,
                      onChanged: (value) {
                        _webViewProvider.automaticChangeToNewTabFromURL = value;
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    "By default, when you open a new tab via the 'open in new tab' option, when long-pressing a link, the browser will change to the newly created tab. If you disable this, the new tab will be created but you will remain in the current page",
                    style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ),
              ],
            ),
          ),
        ),
      if (_settingsProvider.useTabsFullBrowser)
        SearchableRow(
          label: "Remove unused tabs",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Remove unused tabs")),
                    Switch(
                      value: _webViewProvider.removeUnusedTabs,
                      onChanged: (enabled) {
                        _webViewProvider.removeUnusedTabs = enabled;
                        _webViewProvider.togglePeriodicUnusedTabsRemovalRequest(enable: enabled);
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    'Removes unused tabs periodically (checks are performed when the app starts and then once every 24 hours)',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ),
                if (_webViewProvider.removeUnusedTabs)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 30, right: 20, top: 4.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Flexible(
                              child: Row(
                                children: [
                                  Icon(Icons.keyboard_arrow_right_outlined),
                                  Flexible(child: Text("Include locked tabs")),
                                ],
                              ),
                            ),
                            Switch(
                              value: _webViewProvider.removeUnusedTabsIncludesLocked,
                              onChanged: (value) {
                                _webViewProvider.removeUnusedTabsIncludesLocked = value;
                                _webViewProvider.togglePeriodicUnusedTabsRemovalRequest(enable: true);
                              },
                              activeTrackColor: Colors.lightGreenAccent,
                              activeThumbColor: Colors.green,
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 30, right: 20, top: 4.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Flexible(
                              child: Row(
                                children: [
                                  Icon(Icons.keyboard_arrow_right_outlined),
                                  Flexible(child: Text("Inactive for")),
                                ],
                              ),
                            ),
                            DropdownButton<TabsWipeTimeRange>(
                              value: _webViewProvider.removeUnusedTabsRangeDays,
                              items: tabsRemoveTimeRangesList.map((TabsWipeTimeRange range) {
                                return DropdownMenuItem<TabsWipeTimeRange>(
                                  value: range,
                                  child: Text(range.displayName),
                                );
                              }).toList(),
                              onChanged: (TabsWipeTimeRange? newValue) {
                                if (newValue != null) {
                                  setState(() {
                                    _webViewProvider.removeUnusedTabsRangeDays = newValue;
                                  });
                                  _webViewProvider.togglePeriodicUnusedTabsRemovalRequest(enable: true);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      if (_settingsProvider.useTabsFullBrowser)
        SearchableRow(
          label: "Show tab numbers",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Show tab numbers")),
                    DropdownButton<int>(
                      value: WebViewProvider.tabNumbersFromOptions.contains(_webViewProvider.tabNumbersFrom)
                          ? _webViewProvider.tabNumbersFrom
                          : 10,
                      items: [
                        for (final from in WebViewProvider.tabNumbersFromOptions)
                          DropdownMenuItem(
                            value: from,
                            child: SizedBox(
                              width: 130,
                              child: Text(
                                from == 0 ? "Off" : "From $from tabs",
                                textAlign: TextAlign.right,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() {
                          _webViewProvider.tabNumbersFrom = value;
                        });
                      },
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    "Once you have this many tabs open, each tab shows its position number in a corner",
                    style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ),
              ],
            ),
          ),
        ),
      if (_settingsProvider.useTabsFullBrowser)
        SearchableRow(
          label: "Allow hiding tabs",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Allow hiding tabs")),
                    Switch(
                      value: _settingsProvider.useTabsHideFeature,
                      onChanged: (value) {
                        setState(() {
                          _settingsProvider.changeUseTabsHideFeature = value;
                        });
                        if (!value) {
                          Prefs().setHideTabs(false);
                          _webViewProvider.hideTabs = false;
                        }
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  'Allow to temporarily hide tabs by swiping up/down in the title bar',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
        ),
      if (_settingsProvider.useTabsFullBrowser && _settingsProvider.useTabsHideFeature)
        SearchableRow(
          label: "Select hide bar color",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 35, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Padding(padding: EdgeInsets.all(8.0), child: Text("Select hide bar color")),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(_settingsProvider.tabsHideBarColor).withAlpha(255),
                    foregroundColor: Colors.white,
                  ),
                  child: const Icon(Icons.palette),
                  onPressed: () => _showColorPickerTabs(context),
                ),
              ],
            ),
          ),
        ),
      if (_settingsProvider.useTabsFullBrowser)
        SearchableRow(
          label: "Tab locks",
          searchText: _searchText,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 30),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [Text('TAB LOCKS', style: TextStyle(fontSize: 10))],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Show tab lock warnings")),
                    Switch(
                      value: _settingsProvider.showTabLockWarnings,
                      onChanged: (value) {
                        setState(() {
                          _settingsProvider.showTabLockWarnings = value;
                        });
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 5),
                child: Text(
                  'If enabled, a short message with a lock icon will appear whenever the lock status of a tab is changed or when the app is impeding navigation or tab movement due to its lock condition. NOTE: without warning, you will NOT be able to override navigation with full locks!',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Full lock navigation opens a new tab")),
                    Switch(
                      value: _settingsProvider.fullLockNavigationAttemptOpensNewTab,
                      onChanged: (value) {
                        setState(() {
                          _settingsProvider.fullLockNavigationAttemptOpensNewTab = value;
                        });
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 5),
                child: Text(
                  'If enabled, a navigation attempt from a tab with a full lock will open a new tab in the background (the tab will be added but the browser will not switch to it automatically)',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
      if (_settingsProvider.useTabsFullBrowser)
        SearchableRow(
          label: "Navigation exceptions for locked tabs",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 5),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Flexible(child: Text("Navigation exceptions for locked tabs")),
                ElevatedButton(
                  child: const Icon(MdiIcons.lockRemoveOutline),
                  onPressed: () async {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (BuildContext context) =>
                            LockedTabsNavigationExceptionsPage(settingsProvider: _settingsProvider),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
    ];

    return buildSectionWithRows(title: 'TABS', rows: rows, searchText: _searchText);
  }

  Widget _fab() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Enabled",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Enabled")),
                  Switch(
                    value: _webViewProvider.fabEnabled,
                    onChanged: (value) {
                      _webViewProvider.fabEnabled = value;
                      if (value) {
                        _webViewProvider.fabSavedPositionXY = [100, 100];
                      }
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Shows a Floating Action Button while using the browser, which adds several action buttons and gestures to enhance navigation. NOTE: it is highly recommended that you read about how to use this button in the Tips section!",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      if (_webViewProvider.fabEnabled)
        SearchableRow(
          label: "Expand direction",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Expand direction")),
                    _fabDirectionDropdown(),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 5),
                  child: Text(
                    "Dictates where to expand the option buttons when the FAB is tapped",
                    style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ),
              ],
            ),
          ),
        ),
      if (_webViewProvider.fabEnabled)
        SearchableRow(
          label: "Only in fullscreen",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Only in fullscreen")),
                    Switch(
                      value: _webViewProvider.fabOnlyFullScreen,
                      onChanged: (value) {
                        _webViewProvider.fabOnlyFullScreen = value;
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  "Only show the FAB when in full screen mode",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
        ),
      if (_webViewProvider.fabEnabled)
        SearchableRow(
          label: "Number of buttons",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Number of buttons")),
                    Row(
                      children: [
                        Text(_webViewProvider.fabButtonCount.toString()),
                        Slider(
                          value: _webViewProvider.fabButtonCount.toDouble(),
                          min: FabSettings.minButtons.toDouble(),
                          max: FabSettings.maxButtons.toDouble(),
                          divisions: FabSettings.maxButtons - FabSettings.minButtons,
                          label: _webViewProvider.fabButtonCount.toString(),
                          onChanged: (value) {
                            setState(() {
                              _webViewProvider.fabButtonCount = value.toInt();
                            });
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                Text(
                  "Adjust the number of action buttons displayed when the FAB is expanded.",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
        ),
      if (_webViewProvider.fabEnabled)
        ...List.generate(_webViewProvider.fabButtonCount, (index) {
          return SearchableRow(
            label: "FAB Button ${index + 1} action",
            searchText: _searchText,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: Text('FAB Button ${index + 1} action')),
                  DropdownButton<WebviewFabAction>(
                    value: _webViewProvider.fabButtonActions[index],
                    items: FabSettings.actions.map((action) {
                      return DropdownMenuItem(
                        value: action,
                        child: SizedBox(
                          width: 80,
                          child: Text(
                            action.fabActionName,
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (newAction) {
                      if (newAction != null) {
                        setState(() {
                          _webViewProvider.updateFabButtonAction(index, newAction);
                        });
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        }),
      if (_webViewProvider.fabEnabled)
        SearchableRow(
          label: "FAB Double tap action",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Flexible(child: Text("FAB Double tap action")),
                DropdownButton<WebviewFabAction>(
                  value: _webViewProvider.fabDoubleTapAction,
                  items: FabSettings.actions.map((action) {
                    return DropdownMenuItem(
                      value: action,
                      child: SizedBox(
                        width: 80,
                        child: Text(
                          action.fabActionName,
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: (action) {
                    if (action != null) {
                      _webViewProvider.updateFabDoubleTapAction(action);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      if (_webViewProvider.fabEnabled)
        SearchableRow(
          label: "FAB Triple tap action",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Flexible(child: Text("FAB Triple tap action")),
                DropdownButton<WebviewFabAction>(
                  value: _webViewProvider.fabTripleTapAction,
                  items: FabSettings.actions.map((action) {
                    return DropdownMenuItem(
                      value: action,
                      child: SizedBox(
                        width: 80,
                        child: Text(
                          action.fabActionName,
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: (action) {
                    if (action != null) {
                      _webViewProvider.updateFabTripleTapAction(action);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
    ];

    return buildSectionWithRows(title: 'FLOATING ACTION BUTON', rows: rows, searchText: _searchText);
  }

  Widget _downloads() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Download action",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Download action")),
                  _downloadsDropdown(),
                ],
              ),
              Text(
                "Due to the operating system restrictions, Torn PDA can only download files to your app data folder (this is to avoid requesting unnecesary permissions). As this folder can be difficult to access in certain devices, the app can instead initiate a share request so that you can select whether to save your file locally or share it somewhere else",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
    ];

    return buildSectionWithRows(title: 'DOWNLOADS', rows: rows, searchText: _searchText);
  }

  Widget _fullScreen() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Full screen note",
        searchText: _searchText,
        filterable: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 5, 20, 5),
          child: Text(
            'NOTE: full screen mode is only accessible if using tabs and through the quick menu tab!',
            style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
          ),
        ),
      ),
      SearchableRow(
        label: "Full screen removes widgets",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Full screen removes widgets")),
                  Switch(
                    value: _settingsProvider.fullScreenRemovesWidgets,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.fullScreenRemovesWidgets = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Dictates whether full screen mode should also remove all Torn PDA widgets',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Full screen removes chat",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Full screen removes chat")),
                  Switch(
                    value: _settingsProvider.fullScreenRemovesChat,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.fullScreenRemovesChat = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Dictates whether full screen mode should also remove all Torn chat bubbles',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Add reload button to tab bar",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Add reload button to tab bar")),
                  Switch(
                    value: _settingsProvider.fullScreenExtraReloadButton,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.fullScreenExtraReloadButton = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "When in full screen mode, adds an additional tab with a reload button for quicker access",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Add close button to tab bar",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Add close button to tab bar")),
                  Switch(
                    value: _settingsProvider.fullScreenExtraCloseButton,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.fullScreenExtraCloseButton = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "When in full screen mode, replaces the 'X' close button with an additional tab for quicker access",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Exit full screen by header double tap",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Exit via header double tap")),
                  Switch(
                    value: _settingsProvider.fullScreenHeaderDoubleTap,
                    onChanged: (value) async {
                      if (!value) {
                        // Show warning dialog before disabling
                        final confirmed = await showDialog<bool>(
                          context: context,
                          barrierDismissible: false,
                          builder: (BuildContext context) {
                            return const FullScreenHeaderDoubleTapWarningDialog();
                          },
                        );
                        if (confirmed == true) {
                          setState(() {
                            _settingsProvider.fullScreenHeaderDoubleTap = false;
                          });
                        }
                      } else {
                        setState(() {
                          _settingsProvider.fullScreenHeaderDoubleTap = true;
                        });
                      }
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Allows exiting full screen mode by double-tapping on Torn\'s top header bar (where the Torn logo is shown). '
                'Defaults to ON.',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "FULL SCREEN POSITIONING",
        searchText: _searchText,
        filterable: false,
        child: const Padding(
          padding: EdgeInsets.fromLTRB(20, 30, 20, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [Text("FULL SCREEN POSITIONING", style: TextStyle(fontSize: 10))],
          ),
        ),
      ),
      SearchableRow(
        label: "Full screen extends to top",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Full screen extends to top")),
                  Switch(
                    value: _settingsProvider.fullScreenOverNotch,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.fullScreenOverNotch = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Determines if full screen mode should extend to the top (including sensor area)',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Full screen extends to bottom",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Full screen extends to bottom")),
                  Switch(
                    value: _settingsProvider.fullScreenOverBottom,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.fullScreenOverBottom = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Determines if full screen mode should extend to the bottom (might affect accessibility of corner tabs)',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Full screen extends to sides",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Full screen extends to sides")),
                  Switch(
                    value: _settingsProvider.fullScreenOverSides,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.fullScreenOverSides = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Determines if full screen mode should extend to the sides, useful for landscape mode',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "FULL SCREEN INTERACTION",
        searchText: _searchText,
        filterable: false,
        child: const Padding(
          padding: EdgeInsets.fromLTRB(20, 30, 20, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [Text("FULL SCREEN INTERACTION", style: TextStyle(fontSize: 10))],
          ),
        ),
      ),
      SearchableRow(
        label: "Short tap opens full screen",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Short tap opens full screen")),
                  Switch(
                    value: _settingsProvider.fullScreenByShortTap,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.fullScreenByShortTap = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Opens full screen mode when an item is short-tapped. Defaults to OFF.",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Long tap opens full screen",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Long tap opens full screen")),
                  Switch(
                    value: _settingsProvider.fullScreenByLongTap,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.fullScreenByLongTap = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Opens full screen mode when an item is long-tapped. Defaults to ON.",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Short/long tap affect PDA icon",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Short/long tap affect PDA icon")),
                  Switch(
                    value: _settingsProvider.fullScreenIncludesPDAButtonTap,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.fullScreenIncludesPDAButtonTap = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "When activated, the PDA icon will toggle the browser mode instead of restoring its previous state. Defaults to OFF.",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Notifications open full screen",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Notifications open full screen")),
                  Switch(
                    value: _settingsProvider.fullScreenByNotificationTap,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.fullScreenByNotificationTap = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Opens full screen mode when a notification is tapped",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Quick items open full screen",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Quick items open full screen")),
                  Switch(
                    value: _settingsProvider.fullScreenByQuickItemTap,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.fullScreenByQuickItemTap = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Opens full screen mode when a quick item is tapped",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Short tap opens full screen (Chaining)",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("[CHAINING BROWSER]", style: TextStyle(fontSize: 11)),
                        Text("Short tap opens full screen"),
                      ],
                    ),
                  ),
                  Switch(
                    value: _settingsProvider.fullScreenByShortChainingTap,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.fullScreenByShortChainingTap = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Opens full screen mode when a target is short-tapped in the Chaining section. Defaults to OFF. You can still access the chaining controls by double tapping the main tab.",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Long tap opens full screen (Chaining)",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("[CHAINING BROWSER]", style: TextStyle(fontSize: 11)),
                        Text("Long tap opens full screen"),
                      ],
                    ),
                  ),
                  Switch(
                    value: _settingsProvider.fullScreenByLongChainingTap,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.fullScreenByLongChainingTap = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Opens full screen mode when a target is long-pressed in the Chaining section. Defaults to OFF. You can still access the chaining controls by double tapping the main tab.",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
    ];

    return buildSectionWithRows(title: 'FULL SCREEN BEHAVIOR', rows: rows, searchText: _searchText);
  }

  Widget _deepLinks() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Deep links open full screen",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Deep links open full screen")),
                  Switch(
                    value: _settingsProvider.fullScreenByDeepLinkTap,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.fullScreenByDeepLinkTap = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Opens full screen mode when triggered by a deep link.",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Deep links open in new tab",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Deep links open in new tab")),
                  Switch(
                    value: _settingsProvider.newTabByDeepLinkTap,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.newTabByDeepLinkTap = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Opens deep links in a new tab instead of the main tab",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
    ];

    return buildSectionWithRows(title: 'DEEP LINKS', rows: rows, searchText: _searchText);
  }

  OverlayEntry? _liveTextOverlay;

  void _openLiveTextPanel() {
    if (_liveTextOverlay != null) return;
    // Bring the browser to the front so the user sees the changes, then float the panel on top
    // We use the root overlay (Navigator) instead of BotToast so the Material Slider has an
    // Overlay ancestor and the panel survives leaving this settings page
    _webViewProvider.browserShowInForeground = true;
    _liveTextOverlay = OverlayEntry(
      builder: (_) =>
          Positioned(left: 0, right: 0, bottom: 0, child: BrowserTextLivePanel(onClose: _closeLiveTextPanel)),
    );
    Overlay.of(context, rootOverlay: true).insert(_liveTextOverlay!);
  }

  void _closeLiveTextPanel() {
    _liveTextOverlay?.remove();
    _liveTextOverlay = null;
  }

  Widget _textScale() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Adjust text size live",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Adjust text size live")),
                  ElevatedButton(onPressed: _openLiveTextPanel, child: const Text("Set")),
                ],
              ),
              Text(
                "Opens the browser with a panel to adjust the text zoom while you see the result. "
                "Tap the X in the panel when you are done.",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
    ];

    return buildSectionWithRows(title: 'TEXT SCALE', rows: rows, searchText: _searchText);
  }

  Widget _chat() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Show chat icon in the browser",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(child: Text("Show chat icon in the browser")),
              Switch(
                value: _settingsProvider.chatRemoveEnabled,
                onChanged: (value) {
                  setState(() {
                    _settingsProvider.changeChatRemoveEnabled = value;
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
        label: "Highlight messages in chat",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(child: Text("Highlight messages in chat")),
              Switch(
                value: _settingsProvider.highlightChat,
                onChanged: (value) {
                  setState(() {
                    _settingsProvider.changeHighlightChat = value;
                  });
                },
                activeTrackColor: Colors.lightGreenAccent,
                activeThumbColor: Colors.green,
              ),
            ],
          ),
        ),
      ),
      if (_highlightChat)
        SearchableRow(
          label: "Highlight words",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 5),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Highlight words"),
                      if (pdaChat().session.compiled)
                        const Text(
                          "(TORN CHAT AND PDA CHAT)",
                          style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic),
                        ),
                    ],
                  ),
                ),
                ElevatedButton(
                  child: const Icon(Icons.drive_file_rename_outline_sharp),
                  onPressed: () => _showHighlightSelectorChat(context),
                ),
              ],
            ),
          ),
        ),
      if (_highlightChat)
        SearchableRow(
          label: "Select highlight color",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 5),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Select highlight color"),
                      if (pdaChat().session.compiled)
                        const Text(
                          "(TORN CHAT AND PDA CHAT)",
                          style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic),
                        ),
                    ],
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _highlightColor.withAlpha(255),
                    foregroundColor: Colors.white,
                  ),
                  child: const Icon(Icons.palette),
                  onPressed: () => _showColorPickerChat(context),
                ),
              ],
            ),
          ),
        ),
    ];

    return buildSectionWithRows(title: 'CHAT', rows: rows, searchText: _searchText);
  }

  Widget _travel() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Remove airplane",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Remove airplane")),
                  Switch(
                    value: _settingsProvider.removeAirplane,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.changeRemoveAirplane = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Removes airplane and cloud animation when traveling',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Remove quick return button",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Remove quick return button")),
                  Switch(
                    value: _settingsProvider.removeTravelQuickReturnButton,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.removeTravelQuickReturnButton = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "By default, when abroad, you'll see a home icon button that you can double-tap to initiate your travel back to Torn. You can optionally disable it by using this option",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Hide foreign items details",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Hide foreign items details")),
                  Switch(
                    value: _settingsProvider.removeForeignItemsDetails,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.removeForeignItemsDetails = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "This will hide foreign items information (details such as description, value, "
                "circulation and its picture) when abroad, even if the item is inadvertently tapped, "
                "so that buying is quicker",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Prevent keyboard on basket click",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Prevent keyboard on basket click")),
                  Switch(
                    value: _settingsProvider.preventBasketKeyboard,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.preventBasketKeyboard = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "When enabled, clicking the basket icon in vertical mode will not automatically open the keyboard, "
                "preventing layout shifts.",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
    ];
    return buildSectionWithRows(title: 'TRAVEL', rows: rows, searchText: _searchText);
  }

  Widget _shops() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Enable BUY MAX in city shops",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Enable BUY MAX in city shops")),
                  Switch(
                    value: _settingsProvider.cityShopsBuyMaxEnabled,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.cityShopsBuyMaxEnabled = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "When enabled, a BUY MAX button injected next to each item in Torn city shops, "
                "to fill the quantity field with the max you can buy",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Enable BUY MAX in foreign stocks",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Enable BUY MAX in foreign stocks")),
                  Switch(
                    value: _settingsProvider.foreignStocksBuyMaxEnabled,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.foreignStocksBuyMaxEnabled = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "When enabled, a BUY MAX button is injected on foreign stock pages while abroad, filling the "
                "purchase quantity with the maximum affordable",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Highlight basket in foreign shops",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(child: Text("Highlight basket in foreign shops")),
              Switch(
                value: _settingsProvider.foreignStocksHighlightBasket,
                onChanged: (value) {
                  setState(() {
                    _settingsProvider.foreignStocksHighlightBasket = value;
                  });
                },
                activeTrackColor: Colors.lightGreenAccent,
                activeThumbColor: Colors.green,
              ),
            ],
          ),
        ),
      ),
    ];
    return buildSectionWithRows(title: 'SHOPS', rows: rows, searchText: _searchText);
  }

  Widget _energyExpenditureWarning() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Warn about chains",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Warn about chains")),
                  Switch(
                    value: _settingsProvider.warnAboutChains,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.changeWarnAboutChains = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "If active, you'll get a message and a chain icon beside the energy bar to warn you of chaining.",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Warn about stacking",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Warn about stacking")),
                  Switch(
                    value: _settingsProvider.warnAboutExcessEnergy,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.changeWarnAboutExcessEnergy = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "If active, you'll be alerted when energy reaches or exceeds your selected threshold.",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      if (_settingsProvider.warnAboutExcessEnergy)
        SearchableRow(
          label: "Threshold",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Threshold", style: TextStyle(fontSize: 12)),
                Row(
                  children: [
                    Text(
                      _settingsProvider.warnAboutExcessEnergyThreshold.toString(),
                      style: const TextStyle(fontSize: 12),
                    ),
                    Slider(
                      min: 200,
                      max: 1000,
                      divisions: 16,
                      value: _settingsProvider.warnAboutExcessEnergyThreshold.toDouble(),
                      onChanged: (double value) {
                        setState(() {
                          _settingsProvider.changeWarnAboutExcessEnergyThreshold = value.floor();
                        });
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
    ];
    return buildSectionWithRows(title: 'GYM ENERGY EXPENDITURE WARNING', rows: rows, searchText: _searchText);
  }

  Widget _travelExpenditureWarning() {
    final currentEnergyMax = UserHelper.basic?.energy?.maximum ?? -1;
    final currentNerveMax = UserHelper.basic?.nerve?.maximum ?? -1;
    final currentLifeMax = UserHelper.basic?.life?.maximum ?? -1;
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Energy excess warning",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Energy excess warning"),
                  Switch(
                    value: _settingsProvider.travelEnergyExcessWarning,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.travelEnergyExcessWarning = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Warns when your Energy Bar is between a set range to avoid waste before boarding.",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      if (_settingsProvider.travelEnergyExcessWarning)
        SearchableRow(
          label: "Range",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 25),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Range", style: TextStyle(fontSize: 12)),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        Text(
                          _settingsProvider.travelEnergyRangeWarningThreshold.end >= 110
                              ? "> ${_settingsProvider.travelEnergyRangeWarningThreshold.start.round()}%"
                              : "${_settingsProvider.travelEnergyRangeWarningThreshold.start.round()}% to ${_settingsProvider.travelEnergyRangeWarningThreshold.end.round()}%",
                          style: const TextStyle(fontSize: 12),
                        ),
                        RangeSlider(
                          min: 0,
                          max: 110,
                          divisions: 11,
                          values: _settingsProvider.travelEnergyRangeWarningThreshold,
                          labels: RangeLabels(
                            _buildRangeLabel(
                              _settingsProvider.travelEnergyRangeWarningThreshold.start,
                              currentEnergyMax,
                              "E",
                            ),
                            _buildRangeLabel(
                              _settingsProvider.travelEnergyRangeWarningThreshold.end,
                              currentEnergyMax,
                              "E",
                            ),
                          ),
                          onChanged: (RangeValues values) {
                            setState(() {
                              double startValue = values.start.roundToDouble();
                              double endValue = values.end.roundToDouble();
                              if (endValue - startValue >= 10) {
                                _settingsProvider.travelEnergyRangeWarningThreshold = RangeValues(startValue, endValue);
                              }
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      SearchableRow(
        label: "Nerve excess warning",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Nerve excess warning"),
                  Switch(
                    value: _settingsProvider.travelNerveExcessWarning,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.travelNerveExcessWarning = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Warns when your Nerve Bar exceeds a certain threshold to avoid waste.",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      if (_settingsProvider.travelNerveExcessWarning)
        SearchableRow(
          label: "Threshold",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 25),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Threshold", style: TextStyle(fontSize: 12)),
                Row(
                  children: [
                    Text(
                      _settingsProvider.travelNerveExcessWarningThreshold >= 110
                          ? "> max"
                          : "${(_settingsProvider.travelNerveExcessWarningThreshold ~/ 10 * 10)}%",
                      style: const TextStyle(fontSize: 12),
                    ),
                    Slider(
                      min: 0,
                      max: 110,
                      divisions: 11,
                      value: _settingsProvider.travelNerveExcessWarningThreshold.toDouble(),
                      label: _buildSingleLabel(
                        _settingsProvider.travelNerveExcessWarningThreshold.toDouble(),
                        currentNerveMax,
                        "N",
                      ),
                      onChanged: (double value) {
                        setState(() {
                          _settingsProvider.travelNerveExcessWarningThreshold = (value.round() ~/ 10 * 10);
                        });
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      SearchableRow(
        label: "Life excess warning",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Life excess warning"),
                  Switch(
                    value: _settingsProvider.travelLifeExcessWarning,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.travelLifeExcessWarning = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Warns when your Life Bar exceeds a certain threshold to avoid waste.",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      if (_settingsProvider.travelLifeExcessWarning)
        SearchableRow(
          label: "Threshold",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 25),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Threshold", style: TextStyle(fontSize: 12)),
                Row(
                  children: [
                    Text(
                      _settingsProvider.travelLifeExcessWarningThreshold >= 110
                          ? "> max"
                          : "${(_settingsProvider.travelLifeExcessWarningThreshold ~/ 10 * 10)}%",
                      style: const TextStyle(fontSize: 12),
                    ),
                    Slider(
                      min: 0,
                      max: 110,
                      divisions: 11,
                      value: _settingsProvider.travelLifeExcessWarningThreshold.toDouble(),
                      label: _buildSingleLabel(
                        _settingsProvider.travelLifeExcessWarningThreshold.toDouble(),
                        currentLifeMax,
                        "L",
                      ),
                      onChanged: (double value) {
                        setState(() {
                          _settingsProvider.travelLifeExcessWarningThreshold = (value.round() ~/ 10 * 10);
                        });
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      SearchableRow(
        label: "Low wallet money",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Low wallet money"),
              Switch(
                value: _settingsProvider.travelWalletMoneyWarning,
                onChanged: (value) {
                  setState(() {
                    _settingsProvider.travelWalletMoneyWarning = value;
                  });
                },
                activeTrackColor: Colors.lightGreenAccent,
                activeThumbColor: Colors.green,
              ),
            ],
          ),
        ),
      ),
      if (_settingsProvider.travelWalletMoneyWarning)
        SearchableRow(
          label: "Minimum cash",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 50, right: 10, bottom: 15),
            child: Form(
              key: _travelMoneyWarningFormKey,
              child: TextFormField(
                maxLength: 10,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: "Minimum cash", isDense: true, counterText: ''),
                initialValue: _settingsProvider.travelWalletMoneyWarningThreshold.toString(),
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return "This field cannot be empty";
                  }
                  final parsedValue = int.tryParse(value);
                  if (parsedValue == null || parsedValue < 0) {
                    return "Invalid number";
                  }
                  if (parsedValue > 1000000000) {
                    return "Max 1 billion!";
                  }
                  return null;
                },
                onChanged: (value) {
                  if (value.isNotEmpty) {
                    final parsedValue = int.tryParse(value);
                    if (parsedValue != null && parsedValue >= 0 && parsedValue <= 1000000000) {
                      _settingsProvider.travelWalletMoneyWarningThreshold = parsedValue;
                    }
                  }
                },
              ),
            ),
          ),
        ),
      SearchableRow(
        label: "Organized crime warning",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Organized crime warning"),
                  Switch(
                    value: _settingsProvider.travelOrganizedCrimeWarning,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.travelOrganizedCrimeWarning = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "If enabled, you'll get a warning when you access the Travel Agency if your OC will be ready "
                "before some round trips are back, with the destinations that make it in time",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Drug cooldown warning",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Drug cooldown warning"),
                  Switch(
                    value: _settingsProvider.travelDrugCooldownWarning,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.travelDrugCooldownWarning = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "If enabled, you'll get a warning when you access the Travel Agency with drug cooldown "
                "below the threshold. Set to 0h to only warn when there's no cooldown at all",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      if (_settingsProvider.travelDrugCooldownWarning)
        SearchableRow(
          label: "Threshold",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 25),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Threshold", style: TextStyle(fontSize: 12)),
                Row(
                  children: [
                    Text(
                      "${_settingsProvider.travelDrugCooldownWarningThreshold}h",
                      style: const TextStyle(fontSize: 12),
                    ),
                    Slider(
                      min: 0,
                      max: 48,
                      divisions: 48,
                      value: _settingsProvider.travelDrugCooldownWarningThreshold.toDouble(),
                      label: "${_settingsProvider.travelDrugCooldownWarningThreshold}h",
                      onChanged: (double value) {
                        setState(() {
                          _settingsProvider.travelDrugCooldownWarningThreshold = value.round();
                        });
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      SearchableRow(
        label: "Booster cooldown warning",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Booster cooldown warning"),
                  Switch(
                    value: _settingsProvider.travelBoosterCooldownWarning,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.travelBoosterCooldownWarning = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "If enabled, you'll get a warning when you access the Travel Agency with booster cooldown "
                "below the threshold. Set to 0h to only warn when there's no cooldown at all",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      if (_settingsProvider.travelBoosterCooldownWarning)
        SearchableRow(
          label: "Threshold",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.only(left: 25),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Threshold", style: TextStyle(fontSize: 12)),
                Row(
                  children: [
                    Text(
                      "${_settingsProvider.travelBoosterCooldownWarningThreshold}h",
                      style: const TextStyle(fontSize: 12),
                    ),
                    Slider(
                      min: 0,
                      max: 48,
                      divisions: 48,
                      value: _settingsProvider.travelBoosterCooldownWarningThreshold.toDouble(),
                      label: "${_settingsProvider.travelBoosterCooldownWarningThreshold}h",
                      onChanged: (double value) {
                        setState(() {
                          _settingsProvider.travelBoosterCooldownWarningThreshold = value.round();
                        });
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
    ];
    return buildSectionWithRows(title: 'TRAVEL EXPENDITURE WARNING', rows: rows, searchText: _searchText);
  }

  Widget _profile() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Extra player information",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Extra player information")),
                  Switch(
                    value: _settingsProvider.extraPlayerInformation,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.changeExtraPlayerInformation = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Add additional player information when visiting a profile or attacking someone (e.g. same faction, friendly faction, friends) and estimated stats',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Show also in attacks",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20, top: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Show also in attacks")),
                  Switch(
                    value: _settingsProvider.profileCheckAttackEnabled,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.profileCheckAttackEnabled = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Shows the extra profile information widget (stats, notes, etc.) in the attack screen '
                '(you might want to disable this if it\'s causing performance issues)',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Hospital timer in attacks",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20, top: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Hospital timer in attacks")),
                  Switch(
                    value: _settingsProvider.attackHospitalTimerEnabled,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.attackHospitalTimerEnabled = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Replaces the hospital time in the attack screen with a live countdown',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      if (_settingsProvider.extraPlayerInformation)
        SearchableRow(
          label: "Friendly factions",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Friendly factions")),
                    IconButton(
                      icon: const Icon(Icons.keyboard_arrow_right_outlined),
                      onPressed: () {
                        Navigator.of(
                          context,
                        ).push(MaterialPageRoute(builder: (BuildContext context) => FriendlyFactionsPage()));
                      },
                    ),
                  ],
                ),
                Text(
                  'You will see a note if you are visiting the profile of a friendly faction\'s player, or a warning if you are about to attack',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
        ),
      if (_settingsProvider.extraPlayerInformation)
        SearchableRow(
          label: "Show player notes",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Show player notes")),
                    Switch(
                      value: _settingsProvider.notesWidgetEnabledProfile,
                      onChanged: (value) {
                        setState(() {
                          _settingsProvider.changeNotesWidgetEnabledProfile = value;
                        });
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  "If enabled, this will show a notes widget in the profile page for those players that you have added notes to (as friends, stakeouts or targets). The notes icon is actionable (tap to change notes)",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
        ),
      if (_settingsProvider.extraPlayerInformation && _settingsProvider.notesWidgetEnabledProfile)
        SearchableRow(
          label: "Show player notes",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const Icon(Icons.keyboard_arrow_right_outlined),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Flexible(child: Text("Also if notes are empty")),
                          Switch(
                            value: _settingsProvider.notesWidgetEnabledProfileWhenEmpty,
                            onChanged: (value) {
                              setState(() {
                                _settingsProvider.changeNotesWidgetEnabledProfileWhenEmpty = value;
                              });
                            },
                            activeTrackColor: Colors.lightGreenAccent,
                            activeThumbColor: Colors.green,
                          ),
                        ],
                      ),
                      Text(
                        "If enabled, this will show the notebook icon even if there are no notes present, so that you quickly add new ones.",
                        style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      if (_settingsProvider.extraPlayerInformation)
        SearchableRow(
          label: "Show networth",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Show networth")),
                    Switch(
                      value: _settingsProvider.extraPlayerNetworth,
                      onChanged: (value) {
                        setState(() {
                          _settingsProvider.changeExtraPlayerNetworth = value;
                        });
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  'If enabled, this will show an additional line with the networth of the player you are visiting',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
        ),
      if (_settingsProvider.extraPlayerInformation)
        SearchableRow(
          label: "Show bounty alert",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Show bounty alert")),
                    Switch(
                      value: _settingsProvider.bountyAlertEnabled,
                      onChanged: (value) {
                        setState(() {
                          _settingsProvider.changeBountyAlertEnabled = value;
                        });
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  'If enabled, a bounty indicator will be shown when visiting the profile of a player who has an active bounty',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
        ),
      SearchableRow(
        label: "Mini-profile name tap opens new tab",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Mini-profile name tap opens new tab")),
                  Switch(
                    value: _settingsProvider.hitInMiniProfileOpensNewTab,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.hitInMiniProfileOpensNewTab = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'If enabled, tapping a player name in a mini-profile window will open a new tab, instead of loading the profile in the same window',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      if (_settingsProvider.hitInMiniProfileOpensNewTab)
        SearchableRow(
          label: "Automatically change to new tab",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(30, 0, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(
                      child: Row(
                        children: [
                          Icon(Icons.arrow_forward_ios_outlined, size: 16),
                          SizedBox(width: 5),
                          Flexible(child: Text("Automatically change to new tab")),
                        ],
                      ),
                    ),
                    Switch(
                      value: _settingsProvider.hitInMiniProfileOpensNewTabAndChangeTab,
                      onChanged: (value) {
                        setState(() {
                          _settingsProvider.hitInMiniProfileOpensNewTabAndChangeTab = value;
                        });
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  'By using this switch you can select if the browser should automatically change to the newly generated tab after tapping a player\'s name in a mini-profile. By setting it to off, you can open several tabs in a row from different mini-profiles.',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
        ),
    ];
    return buildSectionWithRows(title: 'PLAYER PROFILES', rows: rows, searchText: _searchText);
  }

  Widget _factions() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Collapse faction descriptions",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Collapse faction descriptions")),
                  _factionFoldDropdown(),
                ],
              ),
              Text(
                "Fold the description until its header is tapped: large or animated images only, always, or off",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
    ];
    return buildSectionWithRows(title: 'FACTIONS', rows: rows, searchText: _searchText);
  }

  Widget _linkPreview() {
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Allow links preview",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Allow links preview"),
                  Switch(
                    value: _settingsProvider.iosAllowLinkPreview,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.changeIosAllowLinkPreview = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Allow browser to open an iOS native preview window when long-pressing a link (only iOS 9+)',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
    ];
    return buildSectionWithRows(title: 'LINKS PREVIEW', rows: rows, searchText: _searchText);
  }

  Widget _maintenance() {
    final hcppForced = _settingsProvider.hcppForcedRemoteConfig;
    List<SearchableRow> rows = [
      SearchableRow(
        label: "Cache enabled",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Cache enabled")),
                  Switch(
                    value: Platform.isWindows
                        ? true
                        : _settingsProvider.webviewCacheEnabledRemoteConfig == "user"
                        ? _settingsProvider.webviewCacheEnabled
                        : _settingsProvider.webviewCacheEnabledRemoteConfig == "on"
                        ? true
                        : false,
                    onChanged: Platform.isWindows
                        ? null
                        : _settingsProvider.webviewCacheEnabledRemoteConfig != "user"
                        ? null
                        : (value) {
                            setState(() {
                              _settingsProvider.webviewCacheEnabled = value;
                            });
                          },
                    activeTrackColor: Platform.isWindows
                        ? Colors.grey[700]
                        : _settingsProvider.webviewCacheEnabledRemoteConfig == "user"
                        ? Colors.lightGreenAccent
                        : Colors.grey[700],
                    activeThumbColor: Platform.isWindows
                        ? Colors.grey[700]
                        : _settingsProvider.webviewCacheEnabledRemoteConfig == "user"
                        ? Colors.green
                        : Colors.grey[700],
                    inactiveThumbColor: Platform.isWindows
                        ? Colors.grey[800]
                        : _settingsProvider.webviewCacheEnabledRemoteConfig == "user"
                        ? null
                        : Colors.grey[800],
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Platform.isWindows
                    ? Text(
                        "Cache is enabled from PDA and can't be changed right now",
                        style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                      )
                    : _settingsProvider.webviewCacheEnabledRemoteConfig == "user"
                    ? Text(
                        "Enable webview cache to improve performance (recommended). Disabling this might be useful if you experience issues with Torn's website cache, such as images loading incorrectly, increased app cached data, chat issues, etc. NOTE: this will only take effect after you restart the app.",
                        style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                      )
                    : _settingsProvider.webviewCacheEnabledRemoteConfig == "on"
                    ? Text(
                        "Cache is enabled from PDA and can't be changed right now",
                        style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                      )
                    : Text(
                        "Cache is disabled from PDA and can't be changed right now",
                        style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                      ),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Browser cache",
        searchText: _searchText,
        child: AnimatedContainer(
          key: widget.highlightItem == 'clear-cache' ? _highlightTargetKey : null,
          duration: const Duration(milliseconds: 800),
          decoration: BoxDecoration(
            color: _showHighlight && widget.highlightItem == 'clear-cache'
                ? Colors.orange.withValues(alpha: 0.25)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Browser cache"),
                    ElevatedButton(
                      child: const Text("Clear"),
                      onPressed: () async {
                        _webViewProvider.clearCacheAndTabs();
                        BotToast.showText(
                          text: "Browser cache and tabs have been reset!",
                          textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                          contentColor: Colors.grey[600]!,
                          duration: const Duration(seconds: 3),
                          contentPadding: const EdgeInsets.all(10),
                        );
                      },
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    "Note: this will clear your browser's cache and current tabs. It can be useful in case of errors (sections not loading correctly, etc.). You'll be logged out from Torn and all other sites",
                    style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      SearchableRow(
        label: "Close all tabs",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Close all tabs"),
                  ElevatedButton(
                    child: const Text("Close"),
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: const Text("Close all tabs?"),
                          content: const Text(
                            "Every tab except the main one will be closed, locked tabs included. "
                            "The browser cache and your Torn session are kept.",
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text("Cancel")),
                            TextButton(onPressed: () => Navigator.of(c).pop(true), child: const Text("Close")),
                          ],
                        ),
                      );
                      if (confirm != true) return;
                      _webViewProvider.closeAllTabsButMain();
                      BotToast.showText(
                        text: "All tabs closed except the main one",
                        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                        contentColor: Colors.grey[600]!,
                        duration: const Duration(seconds: 3),
                        contentPadding: const EdgeInsets.all(10),
                      );
                    },
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(
                  "Closes every tab except the main one, without clearing the browser cache or logging you out",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Userscript storage",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Userscript storage"),
                  ElevatedButton(
                    child: const Text("Clear"),
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: const Text("Clear userscript storage?"),
                          content: const Text(
                            "This deletes all data your userscripts saved through Torn PDA's native storage. "
                            "Scripts will rebuild it as needed. It does not touch the scripts themselves.",
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text("Cancel")),
                            TextButton(onPressed: () => Navigator.of(c).pop(true), child: const Text("Clear")),
                          ],
                        ),
                      );
                      if (confirm != true) return;
                      await ScriptStorage.deleteAll();
                      BotToast.showText(
                        text: "Userscript storage cleared",
                        textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                        contentColor: Colors.grey[600]!,
                        duration: const Duration(seconds: 3),
                        contentPadding: const EdgeInsets.all(10),
                      );
                    },
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(
                  "Deletes data that userscripts saved with Torn PDA's native storage. This is kept separate from the "
                  "browser cache on purpose, so clearing the cache does not remove it. Scripts rebuild it automatically.",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Restore session cookie",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Restore session cookie"),
                  Switch(
                    value: _settingsProvider.restoreSessionCookie,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.restoreSessionCookie = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(
                  "Enable this option if you are getting logged out from Torn consistently; Torn PDA will try to reestablish your session ID when the browser opens",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Do not pause webviews",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Do not pause webviews")),
                  Switch(
                    value: _webViewProvider.browserDoNotPauseWebview,
                    onChanged: (value) {
                      setState(() {
                        _webViewProvider.browserDoNotPauseWebview = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(
                  "This will prevent the browser from pausing when the app or browser are in the background. NOTE: it is NOT recommended to activate this setting, as it will consume more battery and resources",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Fast keyboard",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Fast keyboard")),
                  Switch(
                    value: _settingsProvider.androidFastKeyboard,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.androidFastKeyboard = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(
                  "Prevents the browser from resizing when the keyboard appears, which can improve keyboard speed on some devices. The keyboard will overlay the bottom of the page instead",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
      ),
      if (Platform.isAndroid && kSdkAndroid >= 34 && _settingsProvider.hcppEnabledRemoteConfig)
        SearchableRow(
          label: "Modern webview rendering",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Modern webview rendering")),
                    Switch(
                      value: _settingsProvider.modernWebviewRendering,
                      onChanged: hcppForced
                          ? null
                          : (value) {
                              setState(() {
                                _settingsProvider.modernWebviewRendering = value;
                                _hcppTouched = true;
                              });
                            },
                      activeTrackColor: hcppForced ? Colors.grey[700] : Colors.lightGreenAccent,
                      activeThumbColor: hcppForced ? Colors.grey[700] : Colors.green,
                      inactiveThumbColor: hcppForced ? Colors.grey[800] : null,
                    ),
                  ],
                ),
                if (hcppForced)
                  Text("Set by Torn PDA for now", style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    "Uses Android's newer rendering path for web pages. Smoother on supported devices (Android 14+). "
                    "Turn off if pages look wrong. Restart the app to apply",
                    style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ),
                FutureBuilder(
                  future: _hcppState,
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 4.0),
                      child: Text(
                        hcppStatusText(
                          requested: _settingsProvider.modernWebviewRendering,
                          launched: snapshot.data!.launched,
                          active: snapshot.data!.active,
                          tripped: snapshot.data!.tripped && !_hcppTouched,
                        ),
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      SearchableRow(
        label: "Allow remote debugging",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Allow remote debugging")),
                  Switch(
                    value: _settingsProvider.browserRemoteDebugging,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.setBrowserRemoteDebugging = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                "Lets you inspect the browser from a computer (chrome://inspect on Android, Safari Web Inspector "
                "on iOS). While enabled, Google sign-in inside the browser may not work. Restart the app to apply.",
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
    ];
    return buildSectionWithRows(title: 'MAINTENANCE', rows: rows, searchText: _searchText);
  }

  Widget _memory() {
    final bool parkingAllowed = _webViewProvider.parkBackgroundTabsRemoteConfigAllowed;
    final bool recoveryNoticeAllowed = _settingsProvider.browserRecoveryOverlayRemoteConfigAllowed;

    List<SearchableRow> rows = [
      if (_settingsProvider.useTabsFullBrowser)
        SearchableRow(
          label: "Only load tabs when used",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Only load tabs when used")),
                    Switch(
                      value: _webViewProvider.onlyLoadTabsWhenUsed,
                      onChanged: (value) {
                        _webViewProvider.onlyLoadTabsWhenUsed = value;
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                if (!_webViewProvider.onlyLoadTabsWhenUsed)
                  const Text(
                    "Every tab stays loaded in memory. With many tabs open, pages can turn blank or reload on "
                    "their own; turning this on is recommended",
                    style: TextStyle(color: Colors.orange, fontSize: 12, fontStyle: FontStyle.italic),
                  )
                else
                  Text(
                    'If active (recommended) not all tabs will load in memory upon browser initialization. Instead, they will retrieve the web content when first used (tapped). This could add a small delay when the tab is pressed the first time, but should improve overall browser performance. Also, tabs that have not been used for a while will be deactivated to reduce memory consumption, and will be reactivated when you switch back to them (you can change how long below).',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                  ),
              ],
            ),
          ),
        ),
      if (_settingsProvider.useTabsFullBrowser && _webViewProvider.onlyLoadTabsWhenUsed)
        SearchableRow(
          label: "Keep locked tabs loaded",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(
                      child: Row(
                        children: [
                          Icon(Icons.keyboard_arrow_right_outlined),
                          Flexible(child: Text("Keep locked tabs loaded")),
                        ],
                      ),
                    ),
                    Switch(
                      value: _webViewProvider.keepLockedTabsActive,
                      onChanged: (value) {
                        _webViewProvider.keepLockedTabsActive = value;
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  'Locked tabs are loaded as soon as the browser starts and are never put to sleep or rested '
                  'while you are away, so they are always ready when you switch to them. Only the tabs you lock '
                  'are exempt; the rest keep behaving as above. Under memory pressure they can still be '
                  'deactivated to keep the app alive.',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
        ),
      if (Platform.isAndroid)
        SearchableRow(
          label: "Rest tabs while you are away",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Rest tabs while you are away")),
                    _parkBackgroundTabsDropdown(enabled: parkingAllowed),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: parkingAllowed
                      ? Text(
                          "When you leave Torn PDA, the tabs you are not using let go of their content "
                          "(chat included) so that the browser stays light while you are away. Tap one and "
                          "it comes straight back to the same page. This helps to avoid finding every tab "
                          "reloading itself when you return",
                          style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                        )
                      : Text(
                          "This option is temporarily disabled from Torn PDA and can't be changed right now",
                          style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                        ),
                ),
              ],
            ),
          ),
        ),
      if (_settingsProvider.useTabsFullBrowser)
        SearchableRow(
          label: "Sleep unused tabs after",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Sleep unused tabs after")),
                    _tabSleepMinutesDropdown(),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    "Tabs you have not opened for this long are put to sleep in the background, and load "
                    "again next time you tap them. Needs \"Only load tabs when used\" to be enabled",
                    style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ),
              ],
            ),
          ),
        ),
      if (_settingsProvider.useTabsFullBrowser)
        SearchableRow(
          label: "Maximum loaded tabs",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Maximum loaded tabs")),
                    _maxLiveTabsDropdown(),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: _webViewProvider.maxLiveTabsActive <= 0
                      ? const Text(
                          "Every open tab can stay loaded. With many tabs open, pages can turn blank or reload on "
                          "their own",
                          style: TextStyle(color: Colors.orange, fontSize: 12, fontStyle: FontStyle.italic),
                        )
                      : Text(
                          "Tabs above this number are put to sleep, starting with the one you have not used for "
                          "the longest, and load again when you tap them. This helps if pages turn blank when many "
                          "tabs are open",
                          style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                        ),
                ),
              ],
            ),
          ),
        ),
      if (Platform.isAndroid)
        SearchableRow(
          label: "Recover blank pages automatically",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Recover blank pages automatically")),
                    Switch(
                      value: _webViewProvider.blankRecoveryEnabled,
                      onChanged: (value) {
                        setState(() {
                          _webViewProvider.blankRecoveryEnabled = value;
                        });
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: _webViewProvider.blankRecoveryEnabled
                      ? Text(
                          "If the page you are looking at stops drawing (blank areas) because too many tabs are "
                          "using the browser memory, Torn PDA puts the other tabs to sleep and redraws it",
                          style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                        )
                      : const Text(
                          "With many tabs open, pages that stop drawing will stay blank until you reload them or "
                          "close some tabs",
                          style: TextStyle(color: Colors.orange, fontSize: 12, fontStyle: FontStyle.italic),
                        ),
                ),
              ],
            ),
          ),
        ),
      if (Platform.isAndroid)
        SearchableRow(
          label: "Show a notice when a tab recovers",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Show a notice when a tab recovers")),
                    Switch(
                      value: recoveryNoticeAllowed && _settingsProvider.browserRecoveryOverlayEnabled,
                      onChanged: recoveryNoticeAllowed
                          ? (value) {
                              setState(() {
                                _settingsProvider.browserRecoveryOverlayEnabled = value;
                              });
                            }
                          : null,
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: recoveryNoticeAllowed
                      ? Text(
                          "When Android drops a page to free memory, Torn PDA builds the tab again. "
                          "This keeps the last view on screen with a \"Reloading tab\" notice, and tries "
                          "a few more times if the page does not come back. Turn it off and the tab "
                          "reloads with nothing on top",
                          style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                        )
                      : Text(
                          "This option is temporarily disabled from Torn PDA and can't be changed right now",
                          style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                        ),
                ),
              ],
            ),
          ),
        ),
      if (Platform.isAndroid)
        SearchableRow(
          label: "Page graphics layer",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Page graphics layer")),
                    _defaultOnOffDropdown(
                      value: _webViewProvider.webViewHardwareLayerForced
                          ? (_webViewProvider.webViewHardwareLayerDefaultRC ? "on" : "off")
                          : _webViewProvider.webViewHardwareLayerOverride,
                      defaultOn: _webViewProvider.webViewHardwareLayerDefaultRC,
                      onChanged: _webViewProvider.webViewHardwareLayerForced
                          ? null
                          : (value) => _webViewProvider.webViewHardwareLayerOverride = value,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    _webViewProvider.webViewHardwareLayerForced
                        ? "Set to ${_webViewProvider.webViewHardwareLayerDefaultRC ? "on" : "off"} by Torn PDA for now"
                        : "Draws each page into an extra graphics layer before showing it. Turning it off uses "
                              "less graphics memory. Restart the app completely to apply.",
                    style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ),
              ],
            ),
          ),
        ),
      SearchableRow(
        label: "Torn chat cache limit",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Torn chat cache limit")),
                  _tornChatCacheLimitDropdown(),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(
                  _webViewProvider.tornChatCacheLimitRC < 0
                      ? "This option is temporarily disabled from Torn PDA and can't be changed right now"
                      : _webViewProvider.tornChatCacheLimitRC > 0
                      ? "Set to ${_webViewProvider.tornChatCacheLimitActiveMb} MB by Torn PDA for now"
                      : "EXPERIMENTAL: all Torn pages share a small storage space (about 5 MB) with Torn's chat "
                            "and your userscripts. When it fills up, pages can load blank. If Torn's storage goes "
                            "over this size, Torn PDA clears the chat's cached messages when a page loads (the "
                            "chat loads them again, your chat settings are kept). Restart the app completely to apply.",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ),
              if (_webViewProvider.tornChatCacheLastTrimMs > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    _tornChatCacheLastTrimText(),
                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return buildSectionWithRows(title: 'MEMORY', rows: rows, searchText: _searchText);
  }

  Widget _parkBackgroundTabsDropdown({required bool enabled}) {
    return _defaultOnOffDropdown(
      value: _webViewProvider.parkBackgroundTabsOverride,
      defaultOn: _webViewProvider.parkBackgroundTabsDefaultRC,
      onChanged: enabled ? (value) => _webViewProvider.parkBackgroundTabsOverride = value : null,
    );
  }

  String _tornChatCacheLastTrimText() {
    final DateTime when = DateTime.fromMillisecondsSinceEpoch(_webViewProvider.tornChatCacheLastTrimMs);
    final Duration ago = DateTime.now().difference(when);
    final String whenText = ago.inMinutes < 1
        ? "just now"
        : ago.inHours < 1
        ? "${ago.inMinutes} min ago"
        : ago.inDays < 1
        ? "${ago.inHours} h ago"
        : ago.inDays == 1
        ? "yesterday"
        : "${ago.inDays} days ago";
    final int freed = _webViewProvider.tornChatCacheLastTrimFreed;
    final String freedText = freed >= 1024 * 1024
        ? "${(freed / (1024 * 1024)).toStringAsFixed(2)} MB"
        : "${(freed / 1024).round()} KB";
    return "Last cleanup: $whenText, $freedText freed";
  }

  Widget _tornChatCacheLimitDropdown() {
    final bool userCanChoose = _webViewProvider.tornChatCacheLimitRC == 0;
    const List<int> options = WebViewProvider.tornChatCacheLimitOptions;
    final int active = _webViewProvider.tornChatCacheLimitActiveMb;
    final int current = options.contains(active) ? active : 0;

    return DropdownButton<int>(
      value: current,
      items: [
        for (final mb in options)
          DropdownMenuItem(
            value: mb,
            child: SizedBox(
              width: 90,
              child: Text(mb == 0 ? "Off" : "$mb MB", textAlign: TextAlign.right, style: const TextStyle(fontSize: 12)),
            ),
          ),
      ],
      onChanged: !userCanChoose
          ? null
          : (value) {
              if (value == null) return;
              setState(() => _webViewProvider.tornChatCacheLimitUser = value);
            },
    );
  }

  /// "Default" follows whatever Torn PDA recommends at any given moment
  Widget _defaultOnOffDropdown({
    required String value,
    required bool defaultOn,
    required void Function(String)? onChanged,
  }) {
    const List<String> options = WebViewProvider.parkOverrideOptions;
    final String current = options.contains(value) ? value : "default";
    final String defaultLabel = defaultOn ? "Default (on)" : "Default (off)";

    return DropdownButton<String>(
      value: current,
      items: [
        DropdownMenuItem(
          value: "default",
          child: SizedBox(
            width: 90,
            child: Text(defaultLabel, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12)),
          ),
        ),
        const DropdownMenuItem(
          value: "on",
          child: SizedBox(
            width: 90,
            child: Text("On", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
        const DropdownMenuItem(
          value: "off",
          child: SizedBox(
            width: 90,
            child: Text("Off", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
      ],
      onChanged: onChanged == null
          ? null
          : (newValue) {
              if (newValue == null) return;
              setState(() => onChanged(newValue));
            },
    );
  }

  /// 0 follows whatever Torn PDA recommends at any given moment
  Widget _tabSleepMinutesDropdown() {
    const List<int> options = WebViewProvider.tabSleepMinutesOptions;
    final int current = options.contains(_webViewProvider.tabSleepMinutesOverride)
        ? _webViewProvider.tabSleepMinutesOverride
        : 0;

    // The default can be any value coming from Remote Config
    String label(int minutes) {
      if (minutes < 60) return minutes == 1 ? "1 minute" : "$minutes minutes";
      final int hours = minutes ~/ 60;
      final int rest = minutes % 60;
      final String hoursLabel = hours == 1 ? "1 hour" : "$hours hours";
      return rest == 0 ? hoursLabel : "$hoursLabel $rest min";
    }

    return DropdownButton<int>(
      value: current,
      items: [
        DropdownMenuItem(
          value: 0,
          child: SizedBox(
            width: 130,
            child: Text(
              "Default (${label(_webViewProvider.tabSleepMinutesDefaultRC)})",
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
        for (final minutes in options.skip(1))
          DropdownMenuItem(
            value: minutes,
            child: SizedBox(
              width: 130,
              child: Text(
                label(minutes),
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
      ],
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          _webViewProvider.tabSleepMinutesOverride = value;
        });
      },
    );
  }

  Widget _maxLiveTabsDropdown() {
    const List<int> options = WebViewProvider.maxLiveTabsOptions;
    final int current = options.contains(_webViewProvider.maxLiveTabsOverride)
        ? _webViewProvider.maxLiveTabsOverride
        : 0;

    String label(int tabs) => tabs <= 0 ? "No limit" : "$tabs";

    return DropdownButton<int>(
      value: current,
      items: [
        DropdownMenuItem(
          value: 0,
          child: SizedBox(
            width: 130,
            child: Text(
              "Default (${label(_webViewProvider.maxLiveTabsDefaultRC)})",
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
        for (final tabs in options.skip(1))
          DropdownMenuItem(
            value: tabs,
            child: SizedBox(
              width: 130,
              child: Text(
                label(tabs),
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
      ],
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          _webViewProvider.maxLiveTabsOverride = value;
        });
      },
    );
  }

  Widget _gestures() {
    List<SearchableRow> rows = [
      if (Platform.isIOS)
        SearchableRow(
          label: "Zoom in/out pinch gestures",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Flexible(child: Text("Zoom in/out pinch gestures")),
                Switch(
                  value: _settingsProvider.iosBrowserPinch,
                  onChanged: (value) {
                    setState(() {
                      _settingsProvider.setIosBrowserPinch = value;
                    });
                  },
                  activeTrackColor: Colors.lightGreenAccent,
                  activeThumbColor: Colors.green,
                ),
              ],
            ),
          ),
        ),
      if (Platform.isIOS)
        SearchableRow(
          label: "Disallow overscroll",
          searchText: _searchText,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: Text("Disallow overscroll")),
                    Switch(
                      value: _settingsProvider.iosDisallowOverscroll,
                      onChanged: (value) {
                        setState(() {
                          _settingsProvider.setIosDisallowOverscroll = value;
                        });
                      },
                      activeTrackColor: Colors.lightGreenAccent,
                      activeThumbColor: Colors.green,
                    ),
                  ],
                ),
                Text(
                  'Certain iOS versions (e.g.: iOS 16) may experience overscroll issues; enabling this may prevent that behavior.',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
        ),
      SearchableRow(
        label: "Reverse navigation swipe",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Reverse navigation swipe")),
                  Switch(
                    value: _settingsProvider.browserReverseNavitagtionSwipe,
                    onChanged: (value) {
                      setState(() {
                        _settingsProvider.browserReverseNavigationSwipe = value;
                      });
                    },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                  ),
                ],
              ),
              Text(
                'Swiping left-to-right navigates backwards and right-to-left forwards; enable to reverse these actions.',
                style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Center text field when editing",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Center text field when editing")),
                  Switch(
                    value:
                        _settingsProvider.browserCenterEditingTextField &&
                        _settingsProvider.browserCenterEditingTextFieldRemoteConfigAllowed,
                    onChanged: !_settingsProvider.browserCenterEditingTextFieldRemoteConfigAllowed
                        ? null
                        : (value) {
                            setState(() {
                              _settingsProvider.browserCenterEditingTextField = value;
                            });
                          },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                    inactiveThumbColor: !_settingsProvider.browserCenterEditingTextFieldRemoteConfigAllowed
                        ? Colors.grey[800]
                        : null,
                  ),
                ],
              ),
              if (_settingsProvider.browserCenterEditingTextFieldRemoteConfigAllowed)
                Text(
                  "Automatically scrolls to keep the text field visible when editing.",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                )
              else
                Text(
                  "This option is temporarily disabled from Torn PDA and can't be changed right now",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
            ],
          ),
        ),
      ),
      SearchableRow(
        label: "Extend page height for keyboard",
        searchText: _searchText,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(child: Text("Extend page height for keyboard")),
                  Switch(
                    value:
                        _settingsProvider.browserExtendHeightForKeyboard &&
                        _settingsProvider.browserExtendHeightForKeyboardRemoteConfigAllowed,
                    onChanged: !_settingsProvider.browserExtendHeightForKeyboardRemoteConfigAllowed
                        ? null
                        : (value) {
                            setState(() {
                              _settingsProvider.browserExtendHeightForKeyboard = value;
                            });
                          },
                    activeTrackColor: Colors.lightGreenAccent,
                    activeThumbColor: Colors.green,
                    inactiveThumbColor: !_settingsProvider.browserExtendHeightForKeyboardRemoteConfigAllowed
                        ? Colors.grey[800]
                        : null,
                  ),
                ],
              ),
              if (_settingsProvider.browserExtendHeightForKeyboardRemoteConfigAllowed)
                Text(
                  'Adds extra scroll room when pages are shorter than the screen to avoid the keyboard covering inputs.',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                )
              else
                Text(
                  "This option is temporarily disabled from Torn PDA and can't be changed right now",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontStyle: FontStyle.italic),
                ),
            ],
          ),
        ),
      ),
    ];
    return buildSectionWithRows(title: "GESTURES & SCROLL", rows: rows, searchText: _searchText);
  }

  String _buildSingleLabel(double percentage, int currentMax, String type) {
    if (percentage >= 110) {
      return "> max\n> $currentMax $type";
    } else if (currentMax == -1) {
      return "${percentage.round()}%";
    } else {
      final realValue = (percentage / 100 * currentMax).round();
      return "${percentage.round()}%\n$realValue $type";
    }
  }

  String _buildRangeLabel(double percentage, int currentMax, String type) {
    if (percentage >= 110) {
      return "> max\n> $currentMax $type";
    } else if (currentMax == -1) {
      return "${percentage.round()}%";
    } else {
      final realValue = (percentage / 100 * currentMax).round();
      return "${percentage.round()}%\n$realValue $type";
    }
  }

  void _showColorPickerTabs(BuildContext context) async {
    showDialog(
      useRootNavigator: false,
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Pick a color!'),
          content: SingleChildScrollView(
            child: ColorPicker(
              color: Color(_settingsProvider.tabsHideBarColor),
              onColorChanged: (color) {
                setState(() {
                  _settingsProvider.changeTabsHideBarColor = color.toARGB32();
                });
              },
              width: 40,
              height: 40,
              borderRadius: 4,
              spacing: 5,
              runSpacing: 5,
              wheelDiameter: 155,
              heading: Text('Select color', style: Theme.of(context).textTheme.titleSmall),
              subheading: Text('Select color shade', style: Theme.of(context).textTheme.titleSmall),
              wheelSubheading: Text('Selected color and its shades', style: Theme.of(context).textTheme.titleSmall),
              showMaterialName: true,
              showColorName: true,
              showColorCode: true,
              copyPasteBehavior: const ColorPickerCopyPasteBehavior(longPressMenu: true),
              materialNameTextStyle: Theme.of(context).textTheme.bodySmall,
              colorNameTextStyle: Theme.of(context).textTheme.bodySmall,
              colorCodeTextStyle: Theme.of(context).textTheme.bodySmall,
              pickersEnabled: const <ColorPickerType, bool>{
                ColorPickerType.both: false,
                ColorPickerType.primary: true,
                ColorPickerType.accent: true,
                ColorPickerType.bw: false,
                ColorPickerType.custom: true,
                ColorPickerType.wheel: true,
              },
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Got it'),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  void _showHighlightSelectorChat(BuildContext context) {
    showDialog(useRootNavigator: false, context: context, builder: (c) => ChatHighlightAddWordsDialog());
  }

  void _showColorPickerChat(BuildContext context) {
    var pickerColor = _highlightColor;
    showDialog(
      useRootNavigator: false,
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Pick a color!'),
          content: SingleChildScrollView(
            child: ColorPicker(
              color: _highlightColor,
              onColorChanged: (color) {
                _settingsProvider.changeHighlightColor = color.toARGB32();
                setState(() {
                  pickerColor = color;
                });
              },
              width: 40,
              height: 40,
              borderRadius: 4,
              spacing: 5,
              runSpacing: 5,
              wheelDiameter: 155,
              heading: Text('Select color', style: Theme.of(context).textTheme.titleSmall),
              subheading: Text('Select color shade', style: Theme.of(context).textTheme.titleSmall),
              wheelSubheading: Text('Selected color and its shades', style: Theme.of(context).textTheme.titleSmall),
              showMaterialName: true,
              showColorName: true,
              showColorCode: true,
              copyPasteBehavior: const ColorPickerCopyPasteBehavior(longPressMenu: true),
              materialNameTextStyle: Theme.of(context).textTheme.bodySmall,
              colorNameTextStyle: Theme.of(context).textTheme.bodySmall,
              colorCodeTextStyle: Theme.of(context).textTheme.bodySmall,
              pickersEnabled: const <ColorPickerType, bool>{
                ColorPickerType.both: false,
                ColorPickerType.primary: true,
                ColorPickerType.accent: true,
                ColorPickerType.bw: false,
                ColorPickerType.custom: true,
                ColorPickerType.wheel: true,
              },
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Got it'),
              onPressed: () {
                setState(() => _highlightColor = pickerColor);
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  AppBar buildAppBar() {
    return AppBar(
      iconTheme: const IconThemeData(color: Colors.white),
      elevation: _settingsProvider.appBarTop ? 2 : 0,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      toolbarHeight: 50,
      leadingWidth: _isSearching ? 56 : (_webViewProvider.appCanOpenBrowser ? 88 : 50),
      leading: !_isSearching
          ? Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () {
                    _goBack();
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
                  hintText: 'Search browser settings...',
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
          : const Text('Browser Settings', style: TextStyle(color: Colors.white)),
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
    _willPopSubscription.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  /// Scrolls to the highlighted item and triggers an animated highlight effect.
  void _scrollToHighlightedItem() {
    final keyContext = _highlightTargetKey.currentContext;
    if (keyContext == null) return;

    // Ensure the item is visible
    Scrollable.ensureVisible(
      keyContext,
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeInOut,
      alignment: 0.3, // Position ~30% from top
    ).then((_) {
      if (mounted) {
        setState(() => _showHighlight = true);
        // Remove highlight after animation
        Future.delayed(const Duration(milliseconds: 2000), () {
          if (mounted) setState(() => _showHighlight = false);
        });
      }
    });
  }

  Widget _browserStyleDropdown() {
    return DropdownButton<int>(
      value: _browserStyle,
      items: const [
        DropdownMenuItem(
          value: 0,
          child: SizedBox(
            width: 80,
            child: Text("Default", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
        DropdownMenuItem(
          value: 1,
          child: SizedBox(
            width: 80,
            child: Text("Bottom bar", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
        DropdownMenuItem(
          value: 2,
          child: SizedBox(
            width: 80,
            child: Text("Dialog", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
      ],
      onChanged: (value) {
        _browserStyle = value;

        switch (value) {
          case 0:
            analytics?.setUserProperty(name: "browser_style", value: "default");
            _webViewProvider.bottomBarStyleEnabled = false;
          case 1:
            analytics?.setUserProperty(name: "browser_style", value: "bottom_bar");
            _webViewProvider.bottomBarStyleEnabled = true;
            _webViewProvider.bottomBarStyleType = 1;
          case 2:
            analytics?.setUserProperty(name: "browser_style", value: "dialog");
            _webViewProvider.bottomBarStyleEnabled = true;
            _webViewProvider.bottomBarStyleType = 2;
        }
      },
    );
  }

  Widget _fabDirectionDropdown() {
    return DropdownButton<String>(
      value: _webViewProvider.fabDirection,
      items: const [
        DropdownMenuItem(
          value: "center",
          child: SizedBox(
            width: 70,
            child: Text("Top", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
        DropdownMenuItem(
          value: "left",
          child: SizedBox(
            width: 70,
            child: Text("Left", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
        DropdownMenuItem(
          value: "right",
          child: SizedBox(
            width: 70,
            child: Text("Right", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
      ],
      onChanged: (value) {
        setState(() {
          _webViewProvider.fabDirection = value!;
        });
      },
    );
  }

  Widget _downloadsDropdown() {
    return DropdownButton<bool>(
      value: _settingsProvider.downloadActionShare,
      items: const [
        DropdownMenuItem(
          value: true,
          child: SizedBox(
            width: 70,
            child: Text("Share", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
        DropdownMenuItem(
          value: false,
          child: SizedBox(
            width: 70,
            child: Text("Save", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
      ],
      onChanged: (value) {
        setState(() {
          _settingsProvider.downloadActionShare = value!;
        });
      },
    );
  }

  Widget _refreshMethodDropdown() {
    return DropdownButton<BrowserRefreshSetting>(
      value: _settingsProvider.browserRefreshMethod,
      items: const [
        DropdownMenuItem(
          value: BrowserRefreshSetting.icon,
          child: SizedBox(
            width: 100,
            child: Text("Icon", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
        DropdownMenuItem(
          value: BrowserRefreshSetting.pull,
          child: SizedBox(
            width: 100,
            child: Text("Pull to refresh", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
        DropdownMenuItem(
          value: BrowserRefreshSetting.both,
          child: SizedBox(
            width: 100,
            child: Text("Both", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
      ],
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          _settingsProvider.changeBrowserRefreshMethod = value;
          _webViewProvider.updatePullToRefresh(value);
        });
      },
    );
  }

  Widget _factionFoldDropdown() {
    return DropdownButton<String>(
      value: _settingsProvider.factionDescriptionFold,
      items: const [
        DropdownMenuItem(
          value: "off",
          child: SizedBox(
            width: 120,
            child: Text("Off", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
        DropdownMenuItem(
          value: "auto",
          child: SizedBox(
            width: 120,
            child: Text("Large or animated", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
        DropdownMenuItem(
          value: "always",
          child: SizedBox(
            width: 120,
            child: Text("Always", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
      ],
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          _settingsProvider.factionDescriptionFold = value;
        });
      },
    );
  }

  Widget _navArrowsDropdown() {
    return DropdownButton<String>(
      value: _settingsProvider.browserShowNavArrowsAppbar,
      items: const [
        DropdownMenuItem(
          value: "off",
          child: SizedBox(
            width: 100,
            child: Text("Off", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
        DropdownMenuItem(
          value: "narrow",
          child: SizedBox(
            width: 100,
            child: Text("Always", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
        DropdownMenuItem(
          value: "wide",
          child: SizedBox(
            width: 100,
            child: Text("Wide screen", textAlign: TextAlign.right, style: TextStyle(fontSize: 12)),
          ),
        ),
      ],
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          _settingsProvider.browserShowNavArrowsAppbar = value;
        });

        if (_settingsProvider.browserShowNavArrowsAppbar == "narrow") {
          double width = MediaQuery.of(context).size.width;
          if (width < 500) {
            BotToast.showText(
              clickClose: true,
              text:
                  "Please note that your current screen configuration (${width.round()} DPI) might "
                  "not be wide enough to display the navigation arrows in all circumstances (e.g. when other "
                  "icons are present, such as when chaining)."
                  "\n\nRemember you can always swipe left or right in the page title to navigate.",
              textStyle: const TextStyle(fontSize: 14, color: Colors.white),
              contentColor: Colors.blue[600]!,
              duration: const Duration(seconds: 15),
              contentPadding: const EdgeInsets.all(10),
            );
          }
        }
      },
    );
  }

  Future _restorePreferences() async {
    final alternativeBrowser = await Prefs().getBrowserBottomBarStyleEnabled();
    final alternativeType = await Prefs().getBrowserBottomBarStyleType();
    var style = 0;
    if (alternativeBrowser) {
      style = alternativeType == 2 ? 2 : 1;
    }

    setState(() {
      _highlightChat = _settingsProvider.highlightChat;
      _highlightColor = Color(_settingsProvider.highlightColor);
      _browserStyle = style;
    });
  }

  void _goBack() {
    routeWithDrawer = true;
    routeName = "settings";
    Navigator.of(context).pop();
  }
}
