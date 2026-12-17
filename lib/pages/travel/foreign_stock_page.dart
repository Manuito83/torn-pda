// Dart imports:
import 'dart:async';
import 'dart:convert';
import 'dart:developer';

// Package imports:
import 'package:bot_toast/bot_toast.dart';
// Flutter imports:
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/drawer.dart';
import 'package:torn_pda/main.dart';
// Project imports:
import 'package:torn_pda/models/items/museum_sets.dart';
import 'package:torn_pda/models/items_model.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart';
import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/foreign_stock_sort.dart';
import 'package:torn_pda/models/travel/shop_capacity.dart';
import 'package:torn_pda/models/travel/stock_sources.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/models/travel/trip_profit.dart';
import 'package:torn_pda/pages/travel/world_flights_page.dart';
import 'package:torn_pda/providers/api/api_utils.dart';
import 'package:torn_pda/providers/api/api_v1_calls.dart';
import 'package:torn_pda/providers/foreign_stock_basket_controller.dart';
import 'package:torn_pda/providers/foreign_stock_forecast_controller.dart';
import 'package:torn_pda/providers/inventory_provider.dart';
import 'package:torn_pda/providers/restock_widget_topics_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/travel_clocks_controller.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/torn-pda-native/stats/usage_counters.dart';
import 'package:torn_pda/utils/country_check.dart';
import 'package:torn_pda/utils/firebase_firestore.dart';
import 'package:torn_pda/utils/firebase_rtdb.dart';
import 'package:torn_pda/utils/inventory_feedback.dart';
import 'package:torn_pda/utils/remote_files.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/time_formatter.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';
import 'package:torn_pda/widgets/pda_browser_icon.dart';
import 'package:torn_pda/widgets/pda_scaffold.dart';
import 'package:torn_pda/widgets/travel/basket_content.dart';
import 'package:torn_pda/widgets/travel/basket_panel.dart';
import 'package:torn_pda/widgets/travel/foreign_stock_card.dart';
import 'package:torn_pda/widgets/travel/stock_more_options.dart';
import 'package:torn_pda/widgets/travel/stock_options_sheet.dart';
import 'package:torn_pda/widgets/travel/stock_window_header.dart';
import 'package:torn_pda/widgets/travel/visit_country_icon.dart';

// Debug: these sources fail, to test fallback
const Set<StockSource> kForceStockSourceFailures = {};

// Debug flag to force Tourism Day for testing
const bool kForceTourismDay = kDebugMode && false;

class ReturnFlagPressed {
  bool flagPressed = false;
  bool shortTap = true;

  ReturnFlagPressed({required this.flagPressed, required this.shortTap});
}

class ForeignStockCountryController extends ChangeNotifier {
  String? _country;

  String? get country => _country;

  void show(String country) {
    _country = country;
    notifyListeners();
  }
}

class ForeignStockPage extends StatefulWidget {
  final String? apiKey;
  final String? temporaryDestinationCountry;

  const ForeignStockPage({required this.apiKey, this.temporaryDestinationCountry});

  @override
  ForeignStockPageState createState() => ForeignStockPageState();
}

class ForeignStockPageState extends State<ForeignStockPage> {
  ThemeProvider? _themeProvider;
  SettingsProvider? _settingsProvider;
  late final InventoryProvider _inventoryProvider;
  late final _stockForecast = ForeignStockForecastController(
    useFile: () => _settingsProvider!.foreignStocksHistoryFromFile,
  );
  late final _basket = ForeignStockBasketController(forecasts: _stockForecast, tourismDay: _tourismDay)
    ..addListener(_onControllerChanged);
  Timer? _inventoryTimer;
  bool _inventoryWanted = false;
  late bool _previousRouteWithDrawer;
  late String _previousRouteName;

  final _sheetController = DraggableScrollableController();
  bool _sheetOpen = false;
  bool _basketOpen = false;
  bool _flightTicketDismissed = false;

  bool _autoFilterOnTravel = true;

  /// Session-only dismissal: cancels the destination filter for this visit
  /// without changing the auto-filter pref. Reset every time the page opens.
  bool _destinationFilterDismissedForSession = false;

  String? get _autoDerivedDestinationCountry {
    if (!_autoFilterOnTravel) return null;
    if (_profile?.status == null) return null;

    final resolved = countryCheck(state: _profile!.status!.state, description: _profile!.status!.description);

    if (resolved.isEmpty || resolved == "Torn" || resolved == "error") return null;
    return resolved;
  }

  late String? _tapDestination = widget.temporaryDestinationCountry;

  String? get _effectiveDestinationCountry {
    final tapDestination = _tapDestination;
    if (tapDestination != null && tapDestination.isNotEmpty) return tapDestination;
    return _autoDerivedDestinationCountry;
  }

  bool get _temporaryDestinationFilterActive {
    if (_destinationFilterDismissedForSession) return false;

    final destination = _effectiveDestinationCountry;
    if (destination == null || destination.isEmpty) return false;

    return CountryHelper.fromName(destination) != CountryName.TORN;
  }

  CountryName? get _temporaryDestinationCountryName {
    if (!_temporaryDestinationFilterActive) return null;
    return CountryHelper.fromName(_effectiveDestinationCountry);
  }

  bool get _temporaryDestinationFromTap {
    final tap = _tapDestination;
    return tap != null && tap.isNotEmpty && CountryHelper.fromName(tap) != CountryName.TORN;
  }

  bool get _hasItemFiltersApplied => _filteredTypes.any((enabled) => !enabled);

  Future? _apiCalled;
  late final Future _prefsRestored;
  bool _apiSuccess = false;
  int _loadId = 0;
  int _finishedLoad = 0;
  StockSource? _source;
  final _client = stockHttpClient();
  late final _files = RemoteFiles(client: _client);
  late final _stockFiles = StockFileCache(_files);
  bool _isDataFromCache = false;

  Map<String, dynamic>? _activeRestocks = <String, dynamic>{};

  /// MODELS
  // CAUTION: model in 'foreign_stock_in.dart' has been altered with easier names for classes
  // and contains also the enum for countries. Both models below are based on that file.

  // This is the model used for the cards. Simplified just with the fields
  // needed and adapted from the model that comes from YATA. It's a list of StockElement (which
  // is defined in YATA), so that it can be filtered and sorted easily
  final _filteredStocksCards = <ForeignStock>[];
  // This is the model as it comes from YATA. There is some complexity as it consist on several
  // arrays and some details need to be filled in for the stocks as we fetch from the API
  var _stocksModel = ForeignStockInModel();
  // This is the official items model from Torn
  ItemsModel? _allTornItems;

  bool _inventoryEnabled = true;
  bool _showArrivalTime = true;
  bool _showBarsCooldownAnalysis = true;
  OwnProfileExtended? _profile;

  // Filter types indices:
  // 0: Flowers
  // 1: Plushies
  // 2: Drugs
  // 3: Others
  // 4: OC Items (Added Dec 2025, v3.10.0)
  final _filteredTypes = List<bool>.filled(5, true);
  final _filteredFlags = List<bool>.filled(12, true);

  bool _alphabeticalFilter = false;

  bool _onlyTripsThatFit = false;
  late final _clocks = TravelClocksController()..addListener(_onControllerChanged);

  bool _tourismDay() => kForceTourismDay || isTourismDay(DateTime.now());

  String _countriesFilteredText = '';
  final List<CountryName> _countriesAlphabetical = [
    CountryName.ARGENTINA,
    CountryName.CANADA,
    CountryName.CAYMAN_ISLANDS,
    CountryName.CHINA,
    CountryName.HAWAII,
    CountryName.JAPAN,
    CountryName.MEXICO,
    CountryName.SOUTH_AFRICA,
    CountryName.SWITZERLAND,
    CountryName.UAE,
    CountryName.UNITED_KINGDOM,
  ];
  final List<CountryName> _countriesByTime = [
    CountryName.MEXICO,
    CountryName.CAYMAN_ISLANDS,
    CountryName.CANADA,
    CountryName.HAWAII,
    CountryName.UNITED_KINGDOM,
    CountryName.ARGENTINA,
    CountryName.SWITZERLAND,
    CountryName.JAPAN,
    CountryName.CHINA,
    CountryName.UAE,
    CountryName.SOUTH_AFRICA,
  ];

  String _typesFilteredText = '';
  final List<String> _typeCodes = ['Flowers', 'Plushies', 'Drugs', 'Others', 'OC Items'];

  StockSort? _currentSort;
  final _popupChoices = <StockSort>[
    StockSort(type: StockSortType.country),
    StockSort(type: StockSortType.name),
    StockSort(type: StockSortType.type),
    StockSort(type: StockSortType.quantity),
    StockSort(type: StockSortType.inventoryQuantity),
    StockSort(type: StockSortType.inventoryFewest),
    StockSort(type: StockSortType.price),
    StockSort(type: StockSortType.value),
    StockSort(type: StockSortType.profit),
    StockSort(type: StockSortType.arrivalTime),
    StockSort(type: StockSortType.rarity),
  ];

  bool _isSortAvailable(StockSort choice) => _inventoryEnabled || !_sortsByInventory(choice.type);

  bool _sortsByInventory(StockSortType? type) =>
      type == StockSortType.inventoryQuantity || type == StockSortType.inventoryFewest;

  final List<ForeignStock> _hiddenStocks = <ForeignStock>[];
  final Set<int> _blacklistedItemIds = <int>{};

  late StreamSubscription _willPopSubscription;
  late final ForeignStockCountryController _countryController;

  void _onCountryRequested() {
    final country = _countryController.country;
    if (!mounted || country == null) return;
    setState(() {
      _tapDestination = country;
      _destinationFilterDismissedForSession = false;
    });
  }

  @override
  void initState() {
    super.initState();
    _countryController = Provider.of<ForeignStockCountryController>(context, listen: false)
      ..addListener(_onCountryRequested);
    _settingsProvider = Provider.of<SettingsProvider>(context, listen: false);
    _inventoryProvider = Provider.of<InventoryProvider>(context, listen: false);
    _inventoryProvider.addListener(_onInventoryChanged);
    _apiCalled = _fetchApiInformation(++_loadId);
    _prefsRestored = _restoreSharedPreferences();
    _prefsRestored.then((_) => _loadOcClock());
    _basket.load();

    _previousRouteWithDrawer = routeWithDrawer;
    _previousRouteName = routeName;

    routeWithDrawer = false;
    routeName = "foreign_stock";
    _willPopSubscription = _settingsProvider!.willPopShouldGoBackStream.stream.listen((event) {
      if (mounted && routeName == "foreign_stock") _goBack(false, false);
    });
  }

  @override
  void dispose() {
    _willPopSubscription.cancel();
    _countryController.removeListener(_onCountryRequested);
    _inventoryProvider.removeListener(_onInventoryChanged);
    _inventoryTimer?.cancel();
    _basket.dispose();
    _stockForecast.dispose();
    _clocks.dispose();
    _sheetController.dispose();
    _loadId++;
    _client.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _themeProvider = Provider.of<ThemeProvider>(context);
    return PdaScaffold(
      appBar: buildAppBar(),
      body: Container(
        color: _themeProvider!.currentTheme == AppTheme.extraDark ? Colors.black : Colors.transparent,
        child: FutureBuilder(
          future: _apiCalled,
          builder: (BuildContext context, AsyncSnapshot<dynamic> snapshot) {
            final done = snapshot.connectionState == ConnectionState.done;
            final hasData = done && _apiSuccess;
            return Stack(
              children: [
                if (hasData)
                  Positioned.fill(
                    child: RefreshIndicator(
                      onRefresh: _onRefresh,
                      child: Builder(
                        builder: (context) {
                          final visibleStocks = _visibleStocks;
                          final itemCount = visibleStocks.length + 2;

                          return ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: itemCount,
                            itemBuilder: (context, index) => _buildStockListItem(index, visibleStocks),
                          );
                        },
                      ),
                    ),
                  )
                else if (done && _finishedLoad == _loadId)
                  Positioned.fill(child: _buildFailedBody())
                else
                  const Positioned.fill(
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[Text('Fetching data...'), SizedBox(height: 30), CircularProgressIndicator()],
                      ),
                    ),
                  ),
                if (_sheetOpen)
                  Positioned.fill(child: _buildOptionsSheet())
                else
                  Positioned(
                    right: 35,
                    bottom: 25,
                    child: FloatingActionButton(
                      tooltip: "Options",
                      elevation: 4,
                      backgroundColor: Colors.orange,
                      onPressed: () => setState(() => _sheetOpen = true),
                      child: const Icon(Icons.tune),
                    ),
                  ),
                if (hasData)
                  Positioned.fill(
                    child: BasketPanel(
                      open: _basketOpen,
                      onClose: () => setState(() => _basketOpen = false),
                      color: _themeProvider!.secondBackground,
                      child: BasketContent(
                        basket: _basket,
                        forecasts: _stockForecast,
                        clocks: _clocks,
                        stocksModel: _stocksModel,
                        items: _allTornItems,
                        profile: _profile,
                        onClose: () => setState(() => _basketOpen = false),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildFailedBody() {
    return RefreshIndicator(
      onRefresh: _onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.sizeOf(context).height / 2,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset('images/icons/airplane.png', height: 100),
                const SizedBox(height: 15),
                const Text(
                  'OOPS!',
                  style: TextStyle(color: Colors.red, fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 30, vertical: 20),
                  child: Text('There was an error getting the information, please try again later or pull to refresh!'),
                ),
                ElevatedButton(onPressed: _reload, child: const Text('Retry')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _reload() {
    final load = _fetchApiInformation(++_loadId);
    setState(() {
      _basketOpen = false;
      _stocksModel = ForeignStockInModel();
      _filteredStocksCards.clear();
      _stockCategories = null;
      _apiCalled = load;
    });
  }

  void _onSourceChanged(StockSource source) {
    final changed = source != _sources.first;
    _settingsProvider!.foreignStocksSource = source;
    final loading = _finishedLoad != _loadId;
    if (changed || loading || !_apiSuccess || _isDataFromCache) {
      _reload();
    } else {
      setState(() {});
    }
  }

  void _onMixChanged(bool mix) {
    _settingsProvider!.foreignStocksMix = mix;
    _reload();
  }

  void _goBack(bool flag, bool shortTap) {
    routeWithDrawer = _previousRouteWithDrawer;
    routeName = _previousRouteName;
    // Returning 'false' to indicate we did not press a flag
    Navigator.pop(context, ReturnFlagPressed(flagPressed: flag, shortTap: shortTap));
  }

  AppBar buildAppBar() {
    final bool appCanOpenBrowser = context.select<WebViewProvider, bool>((w) => w.appCanOpenBrowser);

    return AppBar(
      iconTheme: const IconThemeData(color: Colors.white),
      elevation: _settingsProvider!.appBarTop ? 2 : 0,
      leadingWidth: appCanOpenBrowser ? 88 : 56,
      title: const Text("Foreign Stock", style: TextStyle(color: Colors.white)),
      leading: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              _goBack(false, false);
            },
          ),
          if (appCanOpenBrowser) const PdaBrowserIcon(),
        ],
      ),
      actions: <Widget>[
        if (_clocks.abroad)
          Tooltip(
            message: "Visit country",
            triggerMode: TooltipTriggerMode.manual,
            child: InkResponse(
              radius: 24,
              onTap: () => _goBack(true, true),
              onLongPress: () => _goBack(true, false),
              child: const SizedBox.square(dimension: 48, child: Center(child: VisitCountryIcon())),
            ),
          ),
        if (_settingsProvider!.worldFlightsEnabledRemoteConfig && !_files.sample)
          IconButton(
            icon: const Icon(MdiIcons.earth),
            tooltip: "World flights",
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WorldFlightsPage())),
          ),
        if (_inventoryEnabled)
          IconButton(
            icon: Icon(MdiIcons.packageVariantClosed, color: _inventoryComplete ? Colors.green : Colors.white),
            tooltip: "Load inventory",
            onPressed: _requestInventory,
          ),
        BasketIconButton(
          basket: _basket,
          open: _basketOpen,
          onPressed: _apiSuccess ? () => setState(() => _basketOpen = !_basketOpen) : null,
        ),
      ],
    );
  }

  Widget _buildOptionsSheet() {
    return StockOptionsSheet(
      controller: _sheetController,
      onClose: () {
        if (_sheetOpen) setState(() => _sheetOpen = false);
      },
      countries: _alphabeticalFilter ? _countriesAlphabetical : _countriesByTime,
      flags: _filteredFlags,
      alphabetical: _alphabeticalFilter,
      onFlagTapped: (index) {
        final all = index == _filteredFlags.length - 1;
        setState(() {
          if (all) {
            _filteredFlags.fillRange(0, _filteredFlags.length, !_filteredFlags[index]);
          } else {
            _filteredFlags[index] = !_filteredFlags[index];
            _filteredFlags[_filteredFlags.length - 1] = !_filteredFlags.take(_filteredFlags.length - 1).contains(false);
          }
        });
        _saveFilteredFlags();
        _filterAndSortTopLists();
      },
      onCountryOrderTapped: _transformAlphabeticalTime,
      typeNames: _typeCodes,
      types: _filteredTypes,
      onTypeTapped: (index) {
        _filteredTypes[index] = !_filteredTypes[index];
        Prefs().setStockTypeFilter([for (final enabled in _filteredTypes) enabled ? '1' : '0']);
        _filterAndSortTopLists();
      },
      onShowAllTypes: _showAllItemFilters,
      museumSets: _museumSets(),
      more: _buildMoreOptions(),
    );
  }

  Widget _buildMoreOptions() {
    final now = DateTime.now();
    final limit = _travelLimit;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StockTripOptions(
          flightTicket: _askedFlightTicket,
          onFlightTicketAnswer: _answerFlightTicket,
          ticket: _settingsProvider!.travelTicket ?? TravelTicket.private,
          onTicketChanged: (ticket) {
            _settingsProvider!.changeTravelTicket = ticket;
            _recalculateProfit();
            setState(() {});
          },
          capacity: _basket.baseCapacity,
          onCapacityChanged: _basket.setCapacity,
          fee: _settingsProvider!.foreignStockSellingFee,
          onFeeChanged: (fee) {
            _settingsProvider!.changeForeignStockSellingFee = fee;
            _recalculateProfit();
            setState(() {});
          },
        ),
        StockClockOptions(
          onlyFits: _onlyTripsThatFit,
          onOnlyFitsChanged: (value) {
            setState(() => _onlyTripsThatFit = value);
            Prefs().setStockOnlyTripsThatFit(value);
            _loadOcClock();
          },
          clocks: _clocks.active,
          clockTimes: {
            for (final MapEntry(key: clock, value: at) in _clocks.readyAt(now).entries)
              if (at != null && at.isAfter(now)) clock: _formatHour(at),
          },
          onClockTapped: (clock) {
            _clocks.toggle(clock);
            _loadOcClock();
          },
          limit: limit,
          limitTime: limit == null ? null : _formatHour(limit.at),
          ocLoading: _clocks.ocLoading,
          ocFailed: _clocks.ocFailed && _onlyTripsThatFit && _clocks.active.contains(TravelClock.oc),
        ),
        _viewOptions(),
      ],
    );
  }

  Widget _viewOptions() {
    return StockViewOptions(
      sorts: _popupChoices.where(_isSortAvailable).toList(),
      sort: _currentSort?.type,
      onSortSelected: (choice) {
        if (_sortsByInventory(choice.type)) _requestInventory();
        _sortStocks(choice);
      },
      lastUpdate: _finishedLoad != _loadId ? null : _shownUpdate,
      provider: _providerName,
      displaySwitches: [
        (
          label: "Show inventory quantities",
          value: _inventoryEnabled,
          onChanged: (value) {
            setState(() => _inventoryEnabled = value);
            Prefs().setShowForeignInventory(value);
            if (value) _requestInventory();
            if (!value && _sortsByInventory(_currentSort?.type)) {
              _sortStocks(StockSort(type: StockSortType.country));
            }
          },
        ),
        (
          label: "Show arrival time",
          value: _showArrivalTime,
          onChanged: (value) {
            setState(() => _showArrivalTime = value);
            Prefs().setShowArrivalTime(value);
          },
        ),
        (
          label: "Bars/cooldown analysis",
          value: _showBarsCooldownAnalysis,
          onChanged: (value) {
            setState(() => _showBarsCooldownAnalysis = value);
            Prefs().setShowBarsCooldownAnalysis(value);
          },
        ),
        (
          label: "Auto-filter by destination",
          value: _autoFilterOnTravel,
          onChanged: (value) {
            setState(() => _autoFilterOnTravel = value);
            Prefs().setStockAutoFilterOnTravel(value);
          },
        ),
      ],
      sources: _sources,
      onSourceChanged: _onSourceChanged,
      mix: _settingsProvider!.foreignStocksPlayerDataRemoteConfig ? _settingsProvider!.foreignStocksMix : null,
      excluded: _settingsProvider!.foreignStocksExcluded,
      onMixChanged: _onMixChanged,
      hiddenStocks: _hiddenStocks,
      blacklistedItems: {
        for (final id in _blacklistedItemIds) id: _allTornItems?.items?[id.toString()]?.name ?? 'Item #$id',
      },
      onUnhide: _unhideMember,
      onUnblacklist: _unblacklistItem,
    );
  }

  void _transformAlphabeticalTime() {
    final newFilter = List<bool>.filled(12, true);

    // We are changing to alphabetical
    if (!_alphabeticalFilter) {
      newFilter[0] = _filteredFlags[5];
      newFilter[1] = _filteredFlags[2];
      newFilter[2] = _filteredFlags[1];
      newFilter[3] = _filteredFlags[8];
      newFilter[4] = _filteredFlags[3];
      newFilter[5] = _filteredFlags[7];
      newFilter[6] = _filteredFlags[0];
      newFilter[7] = _filteredFlags[10];
      newFilter[8] = _filteredFlags[6];
      newFilter[9] = _filteredFlags[9];
      newFilter[10] = _filteredFlags[4];
      newFilter[11] = _filteredFlags[11];
    }
    // We are changing to time
    else {
      newFilter[5] = _filteredFlags[0];
      newFilter[2] = _filteredFlags[1];
      newFilter[1] = _filteredFlags[2];
      newFilter[8] = _filteredFlags[3];
      newFilter[3] = _filteredFlags[4];
      newFilter[7] = _filteredFlags[5];
      newFilter[0] = _filteredFlags[6];
      newFilter[10] = _filteredFlags[7];
      newFilter[6] = _filteredFlags[8];
      newFilter[9] = _filteredFlags[9];
      newFilter[4] = _filteredFlags[10];
      newFilter[11] = _filteredFlags[11];
    }

    setState(() {
      for (var i = 0; i < _filteredFlags.length; i++) {
        _filteredFlags[i] = newFilter[i];
      }
      _alphabeticalFilter = !_alphabeticalFilter;
      _filterAndSortTopLists();
    });

    Prefs().setCountriesAlphabeticalFilter(_alphabeticalFilter);
    _saveFilteredFlags();
  }

  void _saveFilteredFlags() {
    final saveList = <String>[];
    for (final b in _filteredFlags) {
      b ? saveList.add('1') : saveList.add('0');
    }
    Prefs().setStockCountryFilter(saveList);
  }

  bool _countryFlagEnabled(ForeignStock stock) {
    if (stock.country == null) return false;

    int? flagIndex;
    switch (stock.country!) {
      case CountryName.ARGENTINA:
        flagIndex = _alphabeticalFilter ? 0 : 5;
      case CountryName.CANADA:
        flagIndex = _alphabeticalFilter ? 1 : 2;
      case CountryName.CAYMAN_ISLANDS:
        flagIndex = _alphabeticalFilter ? 2 : 1;
      case CountryName.CHINA:
        flagIndex = _alphabeticalFilter ? 3 : 8;
      case CountryName.HAWAII:
        flagIndex = _alphabeticalFilter ? 4 : 3;
      case CountryName.JAPAN:
        flagIndex = _alphabeticalFilter ? 5 : 7;
      case CountryName.MEXICO:
        flagIndex = _alphabeticalFilter ? 6 : 0;
      case CountryName.SOUTH_AFRICA:
        flagIndex = _alphabeticalFilter ? 7 : 10;
      case CountryName.SWITZERLAND:
        flagIndex = _alphabeticalFilter ? 8 : 6;
      case CountryName.UAE:
        flagIndex = 9;
      case CountryName.UNITED_KINGDOM:
        flagIndex = _alphabeticalFilter ? 10 : 4;
      case CountryName.TORN:
        break;
    }

    if (flagIndex == null) return false;
    return _filteredFlags[flagIndex];
  }

  List<ForeignStock> get _visibleStocks =>
      _inShownCountries(_filteredStocksCards).where((stock) => !_isHidden(stock)).toList();

  Iterable<ForeignStock> _inShownCountries(Iterable<ForeignStock> stocks) {
    Iterable<ForeignStock> visibleStocks = stocks;

    // The destination filter replaces the saved country filter, it does not add to it,
    // otherwise a narrow country selection would hide the place we are traveling to
    final temporaryCountry = _temporaryDestinationCountryName;
    if (temporaryCountry != null) {
      visibleStocks = visibleStocks.where((stock) => stock.country == temporaryCountry);
    } else {
      visibleStocks = visibleStocks.where(_countryFlagEnabled);
    }

    final limit = _travelLimit;
    if (_onlyTripsThatFit && limit != null && temporaryCountry == null) {
      final fits = tripsThatFit(
        now: DateTime.now(),
        limit: limit.at,
        ticket: _settingsProvider!.travelTicket ?? TravelTicket.private,
        reductionPercent: _settingsProvider!.travelTimeReduction,
      ).toSet();
      visibleStocks = visibleStocks.where((stock) => fits.contains(stock.country));
    }

    return visibleStocks;
  }

  List<CountryOrigin> get _shownOrigins => _source != StockSource.tornPda
      ? const []
      : countryOrigins(
          _inShownCountries([
            for (final details in _stocksModel.countries?.values ?? <CountryDetails>[]) ...?details.stocks,
          ]),
        );

  // Newest record in view
  int? get _shownTimestamp {
    final updated = [for (final origin in _shownOrigins) origin.updated];
    return updated.isEmpty ? _stocksModel.timestamp : updated.reduce((a, b) => a > b ? a : b);
  }

  String get _shownUpdate => _shownTimestamp == null ? 'unknown' : _timeStampToString(_shownTimestamp!);

  TravelLimit? get _travelLimit => _clocks.limit(DateTime.now());

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  String _formatHour(DateTime time) => TimeFormatter(
    inputTime: time,
    timeFormatSetting: _settingsProvider!.currentTimeFormat,
    timeZoneSetting: _settingsProvider!.currentTimeZone,
  ).formatHour!;

  String? get _providerName => _isDataFromCache ? 'Torn PDA backup' : _source?.label;

  TravelTicket? get _askedFlightTicket => flightTicketToAsk(
    state: _profile?.status?.state,
    method: _profile?.travel?.method,
    usual: _settingsProvider!.travelTicket,
    dismissed: _flightTicketDismissed,
  );

  void _answerFlightTicket(bool keep) {
    final flight = _askedFlightTicket;
    if (keep && flight != null) {
      _settingsProvider!.changeTravelTicket = flight;
      _recalculateProfit();
    }
    setState(() => _flightTicketDismissed = !keep);
  }

  ({String name, MuseumSetCount count})? _museumSets() {
    final bool flowers = _filteredTypes[0];
    if (flowers == _filteredTypes[1] || _filteredTypes.skip(2).any((enabled) => enabled)) return null;

    final catalog = _allTornItems?.items;
    final amounts = _inventoryEnabled ? _inventoryProvider.amountsById(flowers ? 'Flower' : 'Plushie') : null;
    if (catalog == null || amounts == null) return null;

    String? nameOf(int id) => catalog[id.toString()]?.name;
    return (
      name: flowers ? 'Flower' : 'Plushie',
      count: countMuseumSets(
        flowers ? flowerSetItems : plushieSetItems,
        inventory: amountsByName(amounts.inventory, nameOf),
        display: amountsByName(amounts.display, nameOf),
      ),
    );
  }

  void _loadOcClock() {
    _clocks.loadOc(wanted: (_onlyTripsThatFit || _clocks.abroad) && _settingsProvider!.travelOrganizedCrimeWarning);
  }

  Widget _buildHeader() {
    final limit = _onlyTripsThatFit ? _travelLimit : null;
    return StockWindowHeader(
      countries: _temporaryDestinationFilterActive
          ? 'Travel destination: $_effectiveDestinationCountry only'
          : 'Countries: $_countriesFilteredText',
      types: _typesFilteredText,
      museumSets: _museumSets(),
      onShowAllTypes: _hasItemFiltersApplied ? _showAllItemFilters : null,
      limit: limit,
      limitTime: limit == null ? null : _formatHour(limit.at),
      leaveBefore: _clocks.lastDeparture(_settingsProvider!, DateTime.now()) == null ? null : _clocks,
      hiddenStocks: _hiddenStocks.length,
      blacklistedItems: _blacklistedItemIds.length,
      flightTicket: _askedFlightTicket,
      onFlightTicketAnswer: _answerFlightTicket,
      source: _source,
      origins: [
        for (final origin in _shownOrigins)
          (
            source: origin.source,
            country: CountryHelper.getFullName(origin.country),
            sourceName: origin.source?.label ?? 'Unknown',
            age: stockAgeText(
              DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(origin.updated * 1000)),
            ),
          ),
      ],
      lastUpdate: _shownUpdate,
      background: _themeProvider!.canvas,
      cardColor: _themeProvider!.cardColor,
      textColor: _themeProvider!.mainText,
    );
  }

  // Each record names its writer
  String? _providerNameOf(ForeignStock stock) =>
      _source == StockSource.tornPda ? stockSourceOf(stock.source)?.label ?? _providerName : _providerName;

  bool _isHidden(ForeignStock stock) =>
      _blacklistedItemIds.contains(stock.id) ||
      _hiddenStocks.any((hidden) => hidden.id == stock.id && hidden.countryCode == stock.countryCode);

  Widget _buildStockListItem(int index, List<ForeignStock> visibleStocks) {
    if (index == 0) {
      return Column(
        children: [
          if (_tourismDay()) _tourismBanner(),
          if (_temporaryDestinationFilterActive) _temporaryDestinationBanner(),
          _buildHeader(),
          if (_source == StockSource.tornPda &&
              stockPlayersOnly(_settingsProvider!.foreignStocksExcluded) &&
              _stocksModel.countries!.isEmpty)
            const Padding(padding: EdgeInsets.all(30), child: Text('No data from Torn PDA players yet')),
        ],
      );
    }

    if (index == visibleStocks.length + 1) {
      return const SizedBox(height: 100);
    }

    final stock = visibleStocks[index - 1];
    final displayShowcase = index == 1; // showcase only on first card
    return _buildStockCard(stock, displayShowcase: displayShowcase);
  }

  Widget _buildStockCard(ForeignStock stock, {required bool displayShowcase}) {
    return ForeignStockCard(
      foreignStock: stock,
      capacity: _basket.capacity,
      inventoryEnabled: _inventoryEnabled,
      showArrivalTime: _showArrivalTime,
      showBarsCooldownAnalysis: _showBarsCooldownAnalysis,
      profile: _profile,
      flagPressedCallback: _onFlagPressed,
      inBasket: _inBasket(stock),
      basketCallback: _toggleBasket,
      requestMoneyRefresh: _refreshMoney,
      memberHiddenCallback: _hideMember,
      memberBlacklistCallback: _blacklistItem,
      ticket: _settingsProvider!.travelTicket,
      activeRestocks: _activeRestocks,
      travelingTimeStamp: _profile!.travel!.timestamp,
      travelingCountry: CountryHelper.fromName(_profile!.travel!.destination),
      travelingCountryFullName: _profile!.travel!.destination,
      displayShowcase: displayShowcase,
      isDataFromCache: _isDataFromCache,
      providerName: _providerNameOf(stock),
      stockForecast: _stockForecast,
      countryStocks: [...?_stocksModel.countries?[stock.countryCode]?.stocks?.where((other) => !_isHidden(other))],
      key: ValueKey('${stock.id}-${stock.countryCode}'),
    );
  }

  Widget _tourismBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.orange, width: 2),
        borderRadius: BorderRadius.circular(8),
        color: Colors.transparent,
      ),
      child: Row(
        children: [
          const Icon(Icons.card_travel, color: Colors.orange, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'Tourism Day: capacity doubled (${_basket.baseCapacity} → ${_basket.capacity})\n',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                ),
                const Text(
                  '(affects total cost and profit calculations)',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _temporaryDestinationBanner() {
    final country = _effectiveDestinationCountry;
    final state = _profile?.status?.state;
    final String autoContext;
    if (state == "Traveling") {
      autoContext = 'you are traveling there';
    } else if (state == "Abroad") {
      autoContext = 'you are currently there';
    } else if (state == "Hospital") {
      autoContext = 'you are hospitalised there';
    } else {
      autoContext = 'you are traveling or abroad';
    }

    final bannerText = _temporaryDestinationFromTap
        ? 'Showing only $country stocks from your travel tap'
        : 'Showing only $country stocks ($autoContext)';

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.orange, width: 1),
        borderRadius: BorderRadius.circular(8),
        color: Colors.transparent,
      ),
      child: Row(
        children: [
          const Icon(Icons.flight_land, color: Colors.orange, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(bannerText, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
          ),
          const SizedBox(width: 4),
          Tooltip(
            message: 'Remove this filter for the current session',
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                setState(() {
                  _destinationFilterDismissedForSession = true;
                });
              },
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(Icons.filter_alt_off, color: Colors.orange, size: 20),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAllItemFilters() {
    for (var i = 0; i < _filteredTypes.length; i++) {
      _filteredTypes[i] = true;
    }

    final saveList = <String>[];
    for (final enabled in _filteredTypes) {
      saveList.add(enabled ? '1' : '0');
    }

    Prefs().setStockTypeFilter(saveList);
    _filterAndSortTopLists();
  }

  Future<void> _fetchApiInformation(int load) async {
    try {
      // Get all APIs with fallback system
      var apiReturn = await fetchApiProviders(load);
      if (load != _loadId || !apiReturn.providersSuccess) {
        return;
      } else {
        // Show success message for debugging if needed
        logToUser(
          apiReturn.providersMessage,
          duration: 3,
          backgroundcolor: Colors.green.shade600,
          borderColor: Colors.green.shade800,
        );
      }

      await Future.wait<void>([tornItems(load), profileMisc(load)]);
      if (load != _loadId) return;

      if (_isDataFromCache && !_apiSuccess) {
        // Allow rendering with cached data
        _apiSuccess = true;
        log("Using cached data");
      } else if (!_apiSuccess) {
        // Both external APIs and Torn APIs failed
        log("Unsuccessful Torn API replies");
        return;
      }

      await _inventoryProvider.restored;
      if (load != _loadId) return;

      _stocksModel.countries!.forEach((countryKey, countryDetails) {
        for (final stock in countryDetails.stocks!) {
          // Match with Torn by ID
          final itemMatch = _allTornItems?.items?[stock.id!.toString()];

          if (itemMatch != null) {
            // Assign item type based on Torn API data
            stock.itemType = itemMatch.type ?? ItemType.OTHER;
          } else {
            stock.itemType = ItemType.OTHER;
          }

          // Assign country from 3-letter code using centralized helper
          stock.countryCode = countryKey;
          stock.country = CountryHelper.fromCode(countryKey);
          stock.countryFullName = CountryHelper.getFullName(stock.country);

          // Other fields contained in Yata and in Torn
          _assignProfit(stock, itemMatch);

          stock.arrivalTime = DateTime.now().add(
            Duration(
              minutes: TravelTimes.travelTimeMinutesOneWay(
                countryCode: stock.country,
                ticket: _settingsProvider!.travelTicket,
                reductionPercent: _settingsProvider!.travelTimeReduction,
              ),
            ),
          );

          stock.inventoryQuantity = _inventoryQuantity(stock);
        }
      });

      // This will trigger a filter by flags, types and also sorting
      _filterAndSortTopLists();

      unawaited(_loadInventory());
    } catch (e, t) {
      if (load == _loadId) _apiSuccess = false;

      logToUser("YATA debug catch: $e, $t", duration: 4);
    } finally {
      if (load == _loadId) _finishedLoad = load;
    }
  }

  /// Get data from external API providers (YATA/Prometheus)
  Future<({ForeignStockInModel? model, String message, bool unreachable})> _getFromSource(
    StockSource source, {
    required bool quick,
    required int load,
  }) async {
    if (kDebugMode && kForceStockSourceFailures.contains(source)) {
      log("🚨 DEBUG MODE: Forcing timeout for ${source.label} to test fallback");
      return (model: null, message: "DEBUG: Forced timeout for testing fallback", unreachable: true);
    }

    final provider = source.name;
    final excluded = _settingsProvider!.foreignStocksExcluded;
    String lastError = "";
    Object? failure;
    int? status;
    for (int attempt = 0; attempt < 2; attempt++) {
      try {
        Uint8List? body;
        Uint8List? workerFile;
        if (source == StockSource.tornPda) {
          final files = await _stockFiles.read(
            viaWorker: _settingsProvider!.foreignStocksPdaServerRemoteConfig,
            workerFile: _settingsProvider!.foreignStocksPlayerDataRemoteConfig,
            timeout: stockResponseTimeout,
            r2WhenUnreachable: false,
          );
          // Player data only comes from the worker
          final playersOnly = stockPlayersOnly(excluded);
          if (files.error case final error? when files.worker == null && (playersOnly || files.firebase == null)) {
            throw error;
          }
          body = files.firebase;
          workerFile = files.worker;
        } else {
          final response = await _client.get(Uri.parse(source.url!)).timeout(stockResponseTimeout);
          if (response.statusCode != 200) throw HttpStatusException(response.statusCode);
          body = response.bodyBytes;
        }
        final model = stockSourceModel(source, body, workerFile: workerFile, now: DateTime.now(), excluded: excluded);
        if (model == null) return (model: null, message: "Outdated or empty", unreachable: false);
        return (model: model, message: "", unreachable: false);
      } on HttpStatusException catch (e) {
        lastError = "Status code ${e.status}";
        status = e.status;
        failure = null;
        if (source == StockSource.tornPda && status == 404) break;
      } on TimeoutException catch (e) {
        // Already waited long enough: move on to the next provider
        lastError = "Timed out";
        failure = e;
        break;
      } catch (e) {
        lastError = e.toString();
        failure = e;
        if (quick && stockSourceUnreachable(e)) break;
      }
      if (load != _loadId) break;
      if (attempt == 0) await Future.delayed(const Duration(seconds: 2));
    }

    if (load != _loadId) return (model: null, message: "Superseded by a newer load", unreachable: false);
    unawaited(UsageCounters.apiError(provider, failure, status: failure == null ? status : null));
    logToUser("Provider: $provider, Error: $lastError");
    return (model: null, message: lastError, unreachable: stockSourceUnreachable(failure));
  }

  /// Get data from Torn PDA backup (Firebase fallback)
  Future<({ForeignStockInModel? model, String message})> _getFromTornPDADatabase(Set<StockSource> excluded) async {
    try {
      final tornPDAData = await FirebaseRtdbHelper().getTornPDAStocksData();
      if (tornPDAData == null || tornPDAData.isEmpty) {
        return (model: null, message: "No data available in Torn PDA backup");
      }

      final model = stockDatabaseModel(tornPDAData, excluded: excluded);
      if (model.countries!.isEmpty) return (model: null, message: "Torn PDA backup contains no valid stock data");
      return (model: model, message: "");
    } catch (e) {
      return (model: null, message: "Torn PDA backup error: $e");
    }
  }

  /// Show backup provider notification
  void _showBackupProviderNotification(String primary, String backup) {
    BotToast.showText(
      text: "$primary API temporarily unavailable, using $backup API",
      textStyle: const TextStyle(fontSize: 14),
      contentColor: Colors.amber[700]!,
      duration: const Duration(seconds: 3),
      contentPadding: const EdgeInsets.all(10),
    );
  }

  void _showBackupNotification(int updated) {
    final difference = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(updated * 1000));
    final age = stockAgeText(difference);
    final color = switch (stockFreshness(difference)) {
      StockFreshness.fresh => Colors.blue.shade800,
      StockFreshness.aging => Colors.orange.shade800,
      StockFreshness.old => Colors.red.shade800,
    };
    BotToast.showText(
      text: "Torn PDA backup, updated ${age == 'now' ? 'seconds' : age} ago",
      textStyle: const TextStyle(fontSize: 14, color: Colors.white),
      contentColor: color,
      duration: const Duration(seconds: 4),
      contentPadding: const EdgeInsets.all(10),
    );
  }

  /// Try providers with fallback system
  Future<({bool providersSuccess, String providersMessage})> _tryProvidersWithFallback(
    List<StockSource> sources,
    int load,
  ) async {
    const superseded = (providersSuccess: false, providersMessage: "Superseded by a newer load");
    // None when the mix is players only
    final primary = sources.where((source) => source.url != null).firstOrNull;
    // Hand picks keep the whole backup
    final backupExcluded = sources.first == StockSource.tornPda
        ? _settingsProvider!.foreignStocksExcluded
        : const <StockSource>{};
    ({ForeignStockInModel? model, String message})? database;
    final errors = <String>[];
    for (final source in sources) {
      final first = source == sources.first;
      final result = await _getFromSource(source, quick: first || database != null, load: load);
      if (load != _loadId) return superseded;
      // An empty reserve does not count
      if (result.model case final model? when first || (model.countries?.isNotEmpty ?? false)) {
        _stocksModel = model;
        _stockCategories = null;
        _source = source;
        _apiSuccess = true;
        final label = source.label.toUpperCase();
        if (source.url != null && source != primary) {
          _showBackupProviderNotification(primary!.label.toUpperCase(), label);
        }
        final backup = first ? "" : " (${sources.first.label} backup)";
        return (providersSuccess: true, providersMessage: "Live data from $label API$backup");
      }
      errors.add("${source.label.toUpperCase()}: ${result.model == null ? result.message : 'Empty'}");
      // Quick backup before the other sources
      if (first && result.unreachable) {
        database = await _getFromTornPDADatabase(backupExcluded);
        if (load != _loadId) return superseded;
        if (database.model != null) break;
      }
    }

    // Try Torn PDA backup as final fallback
    database ??= await _getFromTornPDADatabase(backupExcluded);
    if (load != _loadId) return superseded;
    if (database.model case final model?) {
      _stocksModel = model;
      _stockCategories = null;
      _apiSuccess = true;
      _isDataFromCache = true;
      _showBackupNotification(model.timestamp!);
      return (providersSuccess: true, providersMessage: "Cached data from Torn PDA backup");
    }

    return (providersSuccess: false, providersMessage: [...errors, "Torn PDA DB: ${database.message}"].join("\n"));
  }

  Future<({bool providersSuccess, String providersMessage})> fetchApiProviders(int load) async {
    _apiSuccess = false;
    _source = null;
    _isDataFromCache = false;

    return await _tryProvidersWithFallback(stockFetchSources(_sources, _settingsProvider!.foreignStocksExcluded), load);
  }

  List<StockSource> get _sources => stockSources(
    fileOption: _settingsProvider!.foreignStocksShowPdaRemoteConfig && !_files.sample,
    filePicked: _settingsProvider!.foreignStocksFilePicked,
    preferred: _settingsProvider!.foreignStocksDataProvider,
  );

  Future tornItems(int load) async {
    dynamic itemsResponse = await ApiCallsV1.getItems();

    String error = "";
    if (itemsResponse is ApiError) {
      // Torn API generates lots of errors with this query (JAN 2023)
      final ApiError e = itemsResponse;
      error = e.errorReason;
      log("Recalling API due to items error: ${e.errorReason}");
      BotToast.showText(
        text: "Torn API replied with error, retrying after a few seconds, please wait...",
        textStyle: const TextStyle(fontSize: 13, color: Colors.white),
        contentColor: Colors.orange[800]!,
        duration: const Duration(seconds: 5),
        contentPadding: const EdgeInsets.all(10),
      );
      await Future.delayed(const Duration(seconds: 8));
      itemsResponse = await (ApiCallsV1.getItems());
    }

    if (itemsResponse is ApiError) {
      if (load == _loadId) _apiSuccess = false;
      if (itemsResponse.errorReason.isNotEmpty) {
        BotToast.showText(
          text: "Torn API response with error: $error",
          textStyle: const TextStyle(fontSize: 13, color: Colors.white),
          contentColor: Colors.red[800]!,
          duration: const Duration(seconds: 4),
          contentPadding: const EdgeInsets.all(10),
        );
      }
      return;
    }

    _allTornItems = itemsResponse;
    _stockCategories = null;
  }

  Iterable<ForeignStock> get _allStocks =>
      (_stocksModel.countries?.values ?? <CountryDetails>[]).expand((c) => c.stocks ?? <ForeignStock>[]);

  String? _inventoryCategory(ForeignStock stock) {
    if (_allTornItems?.items?[stock.id!.toString()] == null) return null;
    return _inventoryProvider.categoryOf(stock.itemType?.name ?? '');
  }

  int? _inventoryQuantity(ForeignStock stock) {
    final String? category = _inventoryCategory(stock);
    return category == null ? null : _inventoryProvider.quantity(stock.id!, category);
  }

  Set<String>? _stockCategories;

  Set<String> _stockInventoryCategories() =>
      _stockCategories ??= _allStocks.map(_inventoryCategory).whereType<String>().toSet();

  // Only after the user has asked for it: one API call per category sold abroad
  Future<void> _loadInventory() async {
    await _prefsRestored;
    if (!mounted || !_inventoryEnabled || !_inventoryWanted) return;
    await _inventoryProvider.ensureFresh(_stockInventoryCategories());
  }

  // Green only when there is nothing left to ask for
  bool get _inventoryComplete {
    final Set<String> categories = _stockInventoryCategories();
    return categories.isNotEmpty && categories.every(_inventoryProvider.isFresh);
  }

  void _requestInventory() {
    final Set<String> categories = _stockInventoryCategories();
    final Set<String> pending = categories.where((c) => !_inventoryProvider.isFresh(c)).toSet();
    if (!_inventoryWanted) setState(() => _inventoryWanted = true);
    inventoryToast(
      pending.isEmpty ? inventoryUpToDateMessage(_inventoryProvider, categories) : inventoryLoadingMessage(pending),
    );
    unawaited(_loadInventory());
  }

  void _onInventoryChanged() {
    // One rebuild per burst of categories
    _inventoryTimer ??= Timer(const Duration(milliseconds: 300), () {
      _inventoryTimer = null;
      if (!mounted) return;
      setState(() {
        for (final stock in _allStocks) {
          stock.inventoryQuantity = _inventoryQuantity(stock);
        }
        if (_sortsByInventory(_currentSort?.type)) _sortStocks(_currentSort);
      });
    });
  }

  Future profileMisc(int load) async {
    dynamic profileResponse = await ApiCallsV1.getOwnProfileExtended(limit: 3);

    String error = "";
    if (profileResponse is ApiError) {
      // Torn API generates lots of errors with this query (JAN 2023)
      final ApiError e = profileResponse;
      error = e.errorReason;
      log("Recalling API due to profile error: ${e.errorReason}");
      BotToast.showText(
        text: "Torn API replied with error, retrying after a few seconds, please wait...",
        textStyle: const TextStyle(fontSize: 13, color: Colors.white),
        contentColor: Colors.orange[800]!,
        duration: const Duration(seconds: 5),
        contentPadding: const EdgeInsets.all(10),
      );
      await Future.delayed(const Duration(seconds: 8));
      profileResponse = await (ApiCallsV1.getOwnProfileExtended(limit: 3));
    }

    if (profileResponse is ApiError) {
      if (load == _loadId) _apiSuccess = false;
      if (profileResponse.errorReason.isNotEmpty) {
        BotToast.showText(
          text: "Torn API response with error: $error",
          textStyle: const TextStyle(fontSize: 13, color: Colors.white),
          contentColor: Colors.red[800]!,
          duration: const Duration(seconds: 4),
          contentPadding: const EdgeInsets.all(10),
        );
      }
      return;
    }

    _profile = profileResponse;
    _clocks.useProfile(_profile);
    _loadOcClock();
  }

  void _filterAndSortTopLists() {
    // Edit countries string
    _countriesFilteredText = '';
    bool firstCountry = true;
    int totalCountriesShown = 0;
    for (var i = 0; i < _filteredFlags.length - 1; i++) {
      if (_filteredFlags[i]) {
        final code = (_alphabeticalFilter ? _countriesAlphabetical : _countriesByTime)[i].code;
        _countriesFilteredText += firstCountry ? code : ', $code';
        firstCountry = false;
        totalCountriesShown++;
      }
    }
    if (totalCountriesShown == 0) {
      _countriesFilteredText = 'NONE';
    } else if (totalCountriesShown == 11) {
      _countriesFilteredText = 'ALL';
    }

    // Filter countries
    bool filterDrug(ForeignStock stock) {
      switch (stock.itemType) {
        case ItemType.FLOWER:
          if (_filteredTypes[0]) {
            return true;
          }
        case ItemType.PLUSHIE:
          if (_filteredTypes[1]) {
            return true;
          }
        case ItemType.DRUG:
          if (_filteredTypes[2]) {
            return true;
          }
        case ItemType.MATERIAL:
        case ItemType.TOOL:
          if (_filteredTypes[4]) {
            return true;
          }
        default:
          if (_filteredTypes[3]) {
            return true;
          }
          break;
      }
      return false;
    }

    final countryMap = <String, CountryDetails>{};
    _stocksModel.countries?.forEach((countryKey, countryDetails) {
      final stockList = CountryDetails()..stocks = <ForeignStock>[];
      stockList.update = countryDetails.update;

      // Countries are filtered later on (see _visibleStocks), as the travel destination
      // filter takes precedence over the saved country selection
      for (final stock in countryDetails.stocks!) {
        if (stock.country == null || stock.country == CountryName.TORN) continue;

        if (filterDrug(stock)) {
          stockList.stocks!.add(stock);
        }
      }

      countryMap.addAll({countryKey: stockList});
    });

    // Edit drug string
    _typesFilteredText = '';
    bool firstType = true;
    int totalTypesShown = 0;
    // Visual order: Flowers(0), Plushies(1), Drugs(2), OC Items(4), Others(3)
    final visualOrder = [0, 1, 2, 4, 3];
    for (var i in visualOrder) {
      if (_filteredTypes[i]) {
        _typesFilteredText += firstType ? _typeCodes[i] : ', ${_typeCodes[i]}';
        firstType = false;
        totalTypesShown++;
      }
    }
    if (totalTypesShown == 0) {
      _typesFilteredText = 'NONE';
    } else if (totalTypesShown == 5) {
      _typesFilteredText = 'ALL';
    }

    if (!mounted) return;
    setState(() {
      _filteredStocksCards.clear();
      countryMap.forEach((countryKey, countryDetails) {
        for (final stock in countryDetails.stocks!) {
          _filteredStocksCards.add(stock);
        }
      });

      if (_currentSort != null) _sortStocks(_currentSort);
    });
  }

  void _sortStocks(StockSort? choice) {
    // This gets assigned here from the popUpMenu
    _currentSort = choice;
    setState(() {
      switch (choice!.type) {
        case StockSortType.country:
          _filteredStocksCards.sort((a, b) => a.country!.index.compareTo(b.country!.index));
          Prefs().setStockSort('country');
        case StockSortType.name:
          _filteredStocksCards.sort((a, b) => a.name!.compareTo(b.name!));
          Prefs().setStockSort('name');
        case StockSortType.type:
          _filteredStocksCards.sort((a, b) => a.itemType.toString().compareTo(b.itemType.toString()));
          Prefs().setStockSort('type');
        case StockSortType.quantity:
          _filteredStocksCards.sort((a, b) => b.quantity!.compareTo(a.quantity!));
          Prefs().setStockSort('quantity');
        case StockSortType.price:
          _filteredStocksCards.sort((a, b) => b.cost!.compareTo(a.cost!));
          Prefs().setStockSort('price');
        case StockSortType.value:
          _filteredStocksCards.sort((a, b) => b.value.compareTo(a.value));
          Prefs().setStockSort('value');
        case StockSortType.profit:
          _filteredStocksCards.sort((a, b) => b.profit.compareTo(a.profit));
          Prefs().setStockSort('profit');
        case StockSortType.arrivalTime:
          _filteredStocksCards.sort((a, b) => a.arrivalTime.compareTo(b.arrivalTime));
          Prefs().setStockSort('arrivalTime');
        case StockSortType.rarity:
          _filteredStocksCards.sort((a, b) {
            final aCirculation = _allTornItems?.items?[a.id!.toString()]?.circulation ?? 999999;
            final bCirculation = _allTornItems?.items?[b.id!.toString()]?.circulation ?? 999999;
            return aCirculation.compareTo(bCirculation);
          });
          Prefs().setStockSort('rarity');
        case StockSortType.inventoryQuantity:
          _filteredStocksCards.sort((a, b) => compareByInventory(a, b, fewestFirst: false));
          Prefs().setStockSort('inventoryQuantity');
        case StockSortType.inventoryFewest:
          _filteredStocksCards.sort((a, b) => compareByInventory(a, b, fewestFirst: true));
          Prefs().setStockSort('inventoryFewest');
        default:
          _filteredStocksCards.sort((a, b) => a.name!.compareTo(b.name!));
          Prefs().setStockSort('name');
          break;
      }
    });
  }

  Future _restoreSharedPreferences() async {
    final flagStrings = await Prefs().getStockCountryFilter();
    for (var i = 0; i < flagStrings.length; i++) {
      flagStrings[i] == '0' ? _filteredFlags[i] = false : _filteredFlags[i] = true;
    }
    _alphabeticalFilter = await Prefs().getCountriesAlphabeticalFilter();

    var typesStrings = await Prefs().getStockTypeFilter();

    for (var i = 0; i < typesStrings.length; i++) {
      if (i < _filteredTypes.length) {
        typesStrings[i] == '0' ? _filteredTypes[i] = false : _filteredTypes[i] = true;
      }
    }

    // TODO: Remove in future versions
    // Valid in v3.10.0 so that existing users get the new OC filter enabled by default
    // and don't miss items because they don't realize a new filter was added
    //
    // Ensure the new OC filter is enabled by default for existing users
    if (typesStrings.length < 5) {
      _filteredTypes[4] = true;
    }

    final sortString = await Prefs().getStockSort();
    StockSortType? sortType;
    if (sortString == 'country') {
      sortType = StockSortType.country;
    } else if (sortString == 'name') {
      sortType = StockSortType.name;
    } else if (sortString == 'type') {
      sortType = StockSortType.type;
    } else if (sortString == 'quantity') {
      sortType = StockSortType.quantity;
    } else if (sortString == 'price') {
      sortType = StockSortType.price;
    } else if (sortString == 'value') {
      sortType = StockSortType.value;
    } else if (sortString == 'profit') {
      sortType = StockSortType.profit;
    } else if (sortString == 'arrivalTime') {
      sortType = StockSortType.arrivalTime;
    } else if (sortString == 'rarity') {
      sortType = StockSortType.rarity;
    } else if (sortString == 'inventoryQuantity') {
      sortType = StockSortType.inventoryQuantity;
    } else if (sortString == 'inventoryFewest') {
      sortType = StockSortType.inventoryFewest;
    }
    _currentSort = StockSort(type: sortType);

    _inventoryEnabled = await Prefs().getShowForeignInventory();
    if (!_inventoryEnabled && _sortsByInventory(sortType)) {
      _currentSort = StockSort(type: StockSortType.country);
    }
    _showArrivalTime = await Prefs().getShowArrivalTime();
    _showBarsCooldownAnalysis = await Prefs().getShowBarsCooldownAnalysis();
    _autoFilterOnTravel = await Prefs().getStockAutoFilterOnTravel();
    _onlyTripsThatFit = await Prefs().getStockOnlyTripsThatFit();
    await _clocks.reloadActive();
    _inventoryWanted = _inventoryWanted || await Prefs().getInventoryAutoLoad();

    _activeRestocks = await json.decode(await Prefs().getActiveRestocks());
    _syncActiveRestocks();

    List<String> savedHiddenRaw = await Prefs().getHiddenForeignStocks();
    for (final s in savedHiddenRaw) {
      _hiddenStocks.add(foreignStockFromJson(s));
    }

    List<String> savedBlacklist = await Prefs().getBlacklistedForeignStockItems();
    for (final s in savedBlacklist) {
      final id = int.tryParse(s);
      if (id != null) _blacklistedItemIds.add(id);
    }
  }

  // Prefs only if Firestore fails
  Future<void> _syncActiveRestocks() async {
    Map<String, dynamic>? remote;
    try {
      remote = await FirestoreHelper().getRestockActiveAlerts().timeout(const Duration(seconds: 8));
    } catch (e) {
      log("Restock alerts sync failed: $e");
      return;
    }
    if (remote == null) return;
    await Prefs().setActiveRestocks(json.encode(remote));
    if (!mounted) return;
    context.read<RestockWidgetTopicsController>().reconcile();
    setState(() => _activeRestocks = remote);
  }

  void _recalculateProfit() {
    if (_stocksModel.countries == null) return;

    _stocksModel.countries!.forEach((countryKey, countryDetails) {
      if (countryDetails.stocks == null) return;
      for (final stock in countryDetails.stocks!) {
        final itemMatch = _allTornItems?.items?[stock.id!.toString()];
        if (itemMatch != null) _assignProfit(stock, itemMatch);
      }
    });

    if (_currentSort?.type == StockSortType.profit) {
      _filteredStocksCards.sort((a, b) => b.profit.compareTo(a.profit));
    }
  }

  void _assignProfit(ForeignStock stock, Item? itemMatch) {
    stock.value = itemMatch == null
        ? 0
        : unitProfit(
            marketValue: itemMatch.marketValue,
            cost: stock.cost,
            feePercent: _settingsProvider!.foreignStockSellingFee,
          );
    stock.profit = hourlyProfit(
      stock.value,
      country: stock.country,
      ticket: _settingsProvider!.travelTicket,
      reductionPercent: _settingsProvider!.travelTimeReduction,
    );
  }

  String _timeStampToString(int timeStamp) {
    final inputTime = DateTime.fromMillisecondsSinceEpoch(timeStamp * 1000);
    final timeDifference = DateTime.now().difference(inputTime);
    if (timeDifference.inMinutes < 1) {
      return 'seconds ago';
    } else if (timeDifference.inMinutes == 1 && timeDifference.inHours < 1) {
      return '1 minute ago';
    } else if (timeDifference.inMinutes > 1 && timeDifference.inHours < 1) {
      return '${timeDifference.inMinutes} minutes ago';
    } else if (timeDifference.inHours == 1 && timeDifference.inDays < 1) {
      return '1 hour ago';
    } else if (timeDifference.inHours > 1 && timeDifference.inDays < 1) {
      return '${timeDifference.inHours} hours ago';
    } else if (timeDifference.inDays == 1) {
      return '1 day ago';
    } else {
      return '${timeDifference.inDays} days ago';
    }
  }

  void _onFlagPressed(bool shortTap, ForeignStock stock, int? alternativeId) {
    if (_inBasket(stock)) {
      _basket.repeat(stock.countryCode!);
    } else {
      _toggleBasket(stock, alternativeId);
    }
    if (stock.countryCode case final code?) {
      final view = _basket.view(
        code,
        basketStocks(_stocksModel, _allTornItems, code),
        flight: null,
        feePercent: _settingsProvider!.foreignStockSellingFee,
      );
      _basket.countTrip(code, profit: view?.trip.profit);
    }
    _goBack(true, shortTap);
  }

  bool _inBasket(ForeignStock stock) => _basket.basket(stock.countryCode ?? '')?.items.containsKey(stock.id) ?? false;

  void _toggleBasket(ForeignStock stock, int? alternativeId) {
    final code = stock.countryCode;
    if (stock.id == null || code == null) return;
    if (_inBasket(stock)) {
      _basket.setQuantity(code, stock.id!, 0);
    } else {
      _basket.add(code, stock.id!, alternativeId: alternativeId, type: stock.itemType);
    }
  }

  Future<void> _onRefresh() async {
    setState(() => _basketOpen = false);
    await _fetchApiInformation(++_loadId);
    if (mounted) setState(() {});
  }

  Future<void> _refreshMoney() async {
    final profileModel = await ApiCallsV1.getOwnProfileExtended(limit: 3);
    if (profileModel is OwnProfileExtended && mounted) {
      setState(() {
        _profile = profileModel;
      });
      _clocks.useProfile(profileModel);
      _loadOcClock();
    }
  }

  Future<void> _hideMember(ForeignStock stock) async {
    for (final s in _hiddenStocks) {
      // Repeated hiding attempt!
      if (s.id == stock.id && s.countryCode == stock.countryCode) return;
    }

    setState(() {
      _hiddenStocks.add(stock);
    });

    _saveHiddenStocks();
  }

  void _unhideMember(int? id, String? countryCode) {
    setState(() {
      _hiddenStocks.removeWhere((element) => element.id == id && element.countryCode == countryCode);
    });

    _saveHiddenStocks();
  }

  void _saveHiddenStocks() {
    final hiddenSaveList = <String>[];
    for (final h in _hiddenStocks) {
      hiddenSaveList.add(foreignStockToJson(h));
    }
    Prefs().setHiddenForeignStocks(hiddenSaveList);
  }

  void _blacklistItem(ForeignStock stock) {
    if (stock.id == null || _blacklistedItemIds.contains(stock.id)) return;
    setState(() {
      _blacklistedItemIds.add(stock.id!);
    });
    _saveBlacklistedItems();
  }

  void _unblacklistItem(int id) {
    setState(() {
      _blacklistedItemIds.remove(id);
    });
    _saveBlacklistedItems();
  }

  void _saveBlacklistedItems() {
    Prefs().setBlacklistedForeignStockItems(_blacklistedItemIds.map((id) => id.toString()).toList());
  }
}
