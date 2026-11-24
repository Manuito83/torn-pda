import 'dart:async';
import "dart:collection";
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

// Package imports:
import 'package:bot_toast/bot_toast.dart';
import 'package:expandable/expandable.dart';
import 'package:fl_chart/fl_chart.dart';
// Flutter imports:
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:provider/provider.dart';
import 'package:showcaseview/showcaseview.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart';
// Project imports:
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/models/travel/trip_profit.dart';
import 'package:torn_pda/providers/foreign_stock_forecast_controller.dart';
import 'package:torn_pda/providers/restock_widget_topics_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/models/chat/chat_share_out.dart';
import 'package:torn_pda/utils/firebase_firestore.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/time_formatter.dart';
import 'package:torn_pda/utils/travel/profit_formatter.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';
import 'package:torn_pda/widgets/chat/chat_share_widgets.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';
import 'package:torn_pda/widgets/travel/basket_panel.dart';
import 'package:torn_pda/widgets/travel/country_code_and_flag.dart';
import 'package:torn_pda/widgets/travel/delayed_travel_dialog.dart';
import 'package:torn_pda/widgets/travel/foreign_stock_forecast_lines.dart';
import 'package:torn_pda/widgets/webviews/webview_stackview.dart';

class ForeignStockCard extends StatefulWidget {
  final ForeignStock foreignStock;
  final bool inventoryEnabled;
  final bool showArrivalTime;
  final bool showBarsCooldownAnalysis;
  final int? capacity;
  final OwnProfileExtended? profile;
  final void Function(bool shortTap, ForeignStock stock, int? alternativeId) flagPressedCallback;
  final bool inBasket;
  final void Function(ForeignStock stock, int? alternativeId) basketCallback;
  final Function requestMoneyRefresh;
  final Function(ForeignStock) memberHiddenCallback;
  final Function(ForeignStock) memberBlacklistCallback;
  final TravelTicket? ticket;
  final Map<String, dynamic>? activeRestocks;
  final String? providerName;
  final ForeignStockForecastController stockForecast;
  final List<ForeignStock> countryStocks;

  final int? travelingTimeStamp;
  final CountryName travelingCountry;
  final String? travelingCountryFullName;

  final bool displayShowcase;
  final bool isDataFromCache;

  const ForeignStockCard({
    required this.foreignStock,
    required this.inventoryEnabled,
    required this.showArrivalTime,
    required this.showBarsCooldownAnalysis,
    required this.capacity,
    required this.profile,
    required this.flagPressedCallback,
    required this.inBasket,
    required this.basketCallback,
    required this.requestMoneyRefresh,
    required this.memberHiddenCallback,
    required this.memberBlacklistCallback,
    required this.ticket,
    required this.activeRestocks,
    required this.travelingTimeStamp,
    required this.travelingCountry,
    required this.travelingCountryFullName,
    required this.displayShowcase,
    required this.isDataFromCache,
    required this.providerName,
    required this.stockForecast,
    required this.countryStocks,
    required Key key,
  }) : super(key: key);

  @override
  ForeignStockCardState createState() => ForeignStockCardState();
}

class ForeignStockCardState extends State<ForeignStockCard> {
  final _expandableController = ExpandableController();

  StockHistory? _chartHistory;
  SplayTreeMap<dynamic, dynamic> _periodicMap = SplayTreeMap();

  var _delayedDepartureTime = DateTime.now();
  String _codeName = "";

  DateTime _earliestArrival = DateTime.now();

  DateTime _earliestBackToTorn = DateTime.now();
  DateTime _leavesTorn = DateTime.now();

  late Stream _browserHasClosed;
  late StreamSubscription _browserHasClosedSubscription;

  // Used for mid-trip calculations
  bool _flyingToThisCountry = false;
  bool _flyingElsewhere = false;
  bool _landedInWidgetCountry = false;
  String _tripExplanatory = "";

  late SettingsProvider _settingsProvider;
  late ThemeProvider _themeProvider;

  List<Color> gradientColors = [
    const Color(0xff23b6e6),
    const Color(0xff02d39a),
  ];

  Timer? _ticker;
  bool _showCasesPending = false;

  // Showcases
  final GlobalKey _showcaseMoneyIcon = GlobalKey();
  final GlobalKey _showcaseFlagIcon = GlobalKey();
  final GlobalKey _showcaseExpandIcon = GlobalKey();
  final GlobalKey _showcaseHideStock = GlobalKey();

  bool _cashCheckPressed = false;

  @override
  void initState() {
    super.initState();
    _settingsProvider = Provider.of<SettingsProvider>(context, listen: false);
    _calculateDetails();
    _themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    _expandableController.addListener(() {
      if (_expandableController.expanded) _loadForecast();
    });

    _ticker = Timer.periodic(const Duration(minutes: 1), (Timer t) => _timerUpdate());

    // Build code name
    _codeName = stockCodeName(widget.foreignStock);

    // Join a stream that will notify when the browser closes (a browser initiated in Profile or elsewhere)
    // So that we can 1) refresh the API, 2) start the API timer again
    final WebViewProvider webViewProvider = context.read<WebViewProvider>();
    _browserHasClosed = webViewProvider.browserHasClosedStream.stream;
    _browserHasClosedSubscription = _browserHasClosed.listen((event) {
      if (_cashCheckPressed) {
        log("Browser has closed in Foreign Stocks, refreshing money!");
        _refreshMoney();
        _cashCheckPressed = false;
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _expandableController.dispose();
    _browserHasClosedSubscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ShowCaseWidget(
      builder: (ctx) {
        _launchShowCases(ctx);
        return Slidable(
          startActionPane: ActionPane(
            motion: const DrawerMotion(),
            children: [
              SlidableAction(
                label: 'Hide',
                backgroundColor: Colors.blue,
                icon: MdiIcons.eyeRemoveOutline,
                onPressed: (context) {
                  widget.memberHiddenCallback(widget.foreignStock);
                },
              ),
              SlidableAction(
                label: 'Blacklist',
                backgroundColor: Colors.red[700]!,
                icon: MdiIcons.closeOctagonOutline,
                onPressed: (context) {
                  widget.memberBlacklistCallback(widget.foreignStock);
                },
              ),
            ],
          ),
          child: Card(
            shape: RoundedRectangleBorder(
              side: BorderSide(
                color: widget.activeRestocks!.keys.contains(_codeName) ? Colors.blue : Colors.transparent,
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(4.0),
            ),
            child: Row(
              children: [
                Showcase(
                  key: _showcaseHideStock,
                  title: 'Swipe to hide',
                  description: "\nSwipe right to hide stocks you don't want to see.\n\nYou can restore them "
                      "later at any time by using the 'eye' icon in the app bar.",
                  targetPadding: const EdgeInsets.all(10),
                  disableMovingAnimation: true,
                  textColor: _themeProvider.mainText,
                  tooltipBackgroundColor: _themeProvider.secondBackground,
                  descTextStyle: const TextStyle(fontSize: 13),
                  tooltipPadding: const EdgeInsets.all(20),
                  child: const SizedBox(height: 80),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: ExpandablePanel(
                      collapsed: Container(),
                      controller: _expandableController,
                      theme: const ExpandableThemeData(
                        hasIcon: false,
                      ),
                      header: _header(),
                      expanded: Column(
                        children: [
                          _footer(),
                          if (NativeChat.canShare)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                icon: const Icon(Icons.forum_outlined, size: 18),
                                label: const Text('Share to chat'),
                                onPressed: () => ChatShareIn.shareText(
                                  ChatShareOut.foreignStock(
                                    item: widget.foreignStock.name ?? '',
                                    country: widget.foreignStock.countryFullName ?? '',
                                    quantity: widget.foreignStock.quantity ?? 0,
                                    cost: widget.foreignStock.cost ?? 0,
                                    age: DateTime.now().difference(
                                      DateTime.fromMillisecondsSinceEpoch((widget.foreignStock.timestamp ?? 0) * 1000),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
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

  Future<void> _launchShowCases(BuildContext ctx) async {
    if (!widget.displayShowcase || _showCasesPending) return;
    _showCasesPending = true;
    await Future.delayed(const Duration(seconds: 1), () async {
      if (!mounted) return;

      // Wait until this page is on top
      while (mounted && ModalRoute.of(context)?.isCurrent == false) {
        await Future.delayed(const Duration(seconds: 1));
      }
      _showCasesPending = false;
      if (!mounted) return;

      final List showCases = <GlobalKey<State<StatefulWidget>>>[];

      if (!_settingsProvider.showCases.contains("foreign_flagIcon")) {
        _settingsProvider.addShowCase = "foreign_flagIcon";
        showCases.add(_showcaseFlagIcon);
      }

      if (!_settingsProvider.showCases.contains("foreign_moneyIcon")) {
        _settingsProvider.addShowCase = "foreign_moneyIcon";
        showCases.add(_showcaseMoneyIcon);
      }

      if (!_settingsProvider.showCases.contains("foreign_expandIcon")) {
        _settingsProvider.addShowCase = "foreign_expandIcon";
        showCases.add(_showcaseExpandIcon);
      }

      if (!_settingsProvider.showCases.contains("foreign_swipeToHide")) {
        _settingsProvider.addShowCase = "foreign_swipeToHide";
        showCases.add(_showcaseHideStock);
      }

      if (showCases.isNotEmpty) {
        ShowCaseWidget.of(ctx).startShowCase(showCases as List<GlobalKey<State<StatefulWidget>>>);
      }
    });
  }

  Widget _header() {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _firstRow(widget.foreignStock),
                  const SizedBox(height: 10),
                  _secondRow(widget.foreignStock),
                ],
              ),
            ),
            SizedBox(
              width: 50,
              child: _countryFlagAndArrow(
                widget.foreignStock,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _footer() {
    return ListenableBuilder(
      listenable: widget.stockForecast,
      builder: (context, _) {
        final status = widget.stockForecast.status(_codeName);
        final quantity = widget.foreignStock.quantity!;
        final quantityAt = widget.foreignStock.timestamp ?? 0;
        if (status == StockHistoryStatus.ready) {
          final forecast = widget.stockForecast.forecast(
            _codeName,
            quantity: quantity,
            quantityAt: quantityAt,
            arrival: _earliestArrival,
          )!;
          return _footerDetails(
            forecast,
            ForeignStockForecastLines(
              stockForecast: widget.stockForecast,
              forecast: forecast,
              codeName: _codeName,
              quantity: quantity,
              quantityAt: quantityAt,
              arrivalTime: _earliestArrival,
              alternatives: _alternatives(),
            ),
          );
        }
        if (status == StockHistoryStatus.failed || status == StockHistoryStatus.missing) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              status == StockHistoryStatus.missing
                  ? "There's no further information for this item yet!\n\nIt could be an issue with the "
                        "server or either a very rare item that hasn't been reported a minimum number of times."
                  : "There is an issue contacting the server, please try again later",
              style: TextStyle(
                color: _themeProvider.getTextColor(status == StockHistoryStatus.missing ? Colors.orange : Colors.red),
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
            ),
          );
        }
        return const Padding(
          padding: EdgeInsets.fromLTRB(8, 20, 8, 8),
          child: Center(child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))),
        );
      },
    );
  }

  List<StockAlternative> _alternatives() {
    return [
      for (final other in widget.countryStocks)
        (
          codeName: stockCodeName(other),
          name: other.name ?? "",
          quantity: other.quantity ?? 0,
          quantityAt: other.timestamp ?? 0,
          profit: other.value,
        ),
    ];
  }

  void _flagPressed(ForeignStock stock, {required bool shortTap}) {
    _launchMoneyWarning(stock);
    widget.flagPressedCallback(shortTap, stock, _alternativeId());
  }

  int? _alternativeId() {
    final search = widget.stockForecast.alternative(
      _codeName,
      quantity: widget.foreignStock.quantity ?? 0,
      quantityAt: widget.foreignStock.timestamp ?? 0,
      arrival: _earliestArrival,
      options: _alternatives(),
    );
    final best = search == null || search.loading ? null : search.best;
    if (best == null) return null;
    return widget.countryStocks.where((other) => stockCodeName(other) == best.codeName).firstOrNull?.id;
  }

  void _loadForecast({bool retry = true}) {
    widget.stockForecast.loadWithAlternatives(
      _codeName,
      quantity: widget.foreignStock.quantity ?? 0,
      quantityAt: widget.foreignStock.timestamp ?? 0,
      arrival: _earliestArrival,
      options: _alternatives(),
      retry: retry,
    );
  }

  Widget _footerDetails(ItemForecast forecast, Widget forecastLines) {
    if (!identical(forecast.history, _chartHistory)) {
      _chartHistory = forecast.history;
      _periodicMap = SplayTreeMap.fromIterable(
        forecast.history.points,
        key: (point) => point.at,
        value: (point) => point.quantity,
      );
    }
    final now = DateTime.now();
    final (:leaveAt, :emptyAt) = whenToLeave(forecast, now: now, arrival: _earliestArrival);

    // WHEN TO TRAVEL
    var whenToTravel = "";
    var arrivalTime = "";
    var depletesTime = "";
    Color? whenToTravelColor = _themeProvider.mainText;
    final delayDeparture = leaveAt != null && leaveAt.isAfter(now);

    if (delayDeparture) {
      final delay = leaveAt.difference(now);
      _delayedDepartureTime = _leavesTorn.add(delay);
      whenToTravel = "Travel at ${_timeFormatter(_delayedDepartureTime)}";
      if (_delayedDepartureTime.difference(now).inHours > 24) {
        whenToTravel += " on ${_dateFormatter(_delayedDepartureTime)}";
      }
      final delayedArrival = _earliestArrival.add(delay);
      arrivalTime = "You will be there at ${_timeFormatter(delayedArrival)}";
      if (delayedArrival.difference(now).inHours > 24) {
        arrivalTime += " on ${_dateFormatter(delayedArrival)}";
      }
    } else {
      if (emptyAt == null) {
        if (leaveAt != null) whenToTravel = "Travel NOW";
      } else if (emptyAt.difference(now) > const Duration(days: 1)) {
        whenToTravel = "Travel NOW";
        depletesTime = "Depletes in more than a day";
      } else if (_earliestArrival.isAfter(emptyAt)) {
        whenToTravel = "Caution, depletes at ${_timeFormatter(emptyAt)}";
        whenToTravelColor = Colors.orangeAccent;
      } else {
        whenToTravel = "Travel NOW";
        depletesTime = "Depletes at ${_timeFormatter(emptyAt)}";
      }
      arrivalTime = "You will be there at ${_timeFormatter(_earliestArrival)}";
    }

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          if (_flyingElsewhere || _flyingToThisCountry)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        _tripExplanatory,
                        style: const TextStyle(
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                if (depletesTime.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      depletesTime,
                      style: const TextStyle(
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            )
          else
            Row(
              children: [
                if (delayDeparture)
                  IconButton(
                    iconSize: 22,
                    icon: const Icon(Icons.notifications_none),
                    onPressed: () {
                      _showDelayedTravelDialog();
                    },
                  ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (whenToTravel.isNotEmpty)
                      Text(
                        whenToTravel,
                        style: TextStyle(fontSize: 12, color: whenToTravelColor),
                      ),
                    if (depletesTime.isNotEmpty)
                      Text(
                        depletesTime,
                        style: const TextStyle(
                          fontSize: 12,
                        ),
                      ),
                    Text(
                      arrivalTime,
                      style: const TextStyle(
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          const SizedBox(height: 15),
          Align(alignment: Alignment.centerLeft, child: forecastLines),
          if (widget.showBarsCooldownAnalysis) _affectedBars(),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _chartRangeDescription(),
              style: TextStyle(
                color: _themeProvider.mainText.withAlpha(180),
                fontSize: 11,
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 200,
            width: 600,
            child: LineChart(_mainChartData()),
          ),
          SizedBox(
              height: _settingsProvider.currentTimeFormat == TimeFormatSetting.h12 ||
                      _settingsProvider.currentTimeZone == TimeZoneSetting.tornTime
                  ? 60
                  : 40),
          if (!Platform.isWindows)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
              child: CheckboxListTile(
                checkColor: Colors.white,
                activeColor: Colors.blue,
                value: widget.activeRestocks!.keys.contains(_codeName) ? true : false,
                title: const Text(
                  "Restock alert (auto)",
                  style: TextStyle(
                    fontSize: 12,
                  ),
                ),
                subtitle: Text(
                  "Get notified whenever ${widget.foreignStock.name} is restocked in "
                  "${widget.foreignStock.countryFullName}",
                  style: const TextStyle(
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                onChanged: (ticked) async {
                  if (ticked!) {
                    await _addToActiveRestockAlerts();
                  } else {
                    await _removeToActiveRestockAlerts();
                  }
                },
              ),
            ),
        ],
      ),
    );
  }

  Future _addToActiveRestockAlerts() async {
    final time = DateTime.now().millisecondsSinceEpoch;
    if (widget.activeRestocks!.keys.contains(_codeName)) return;
    final widgetTopics = context.read<RestockWidgetTopicsController>();
    final success = await FirestoreHelper().setRestockActiveAlert(_codeName, time);
    if (!success) return;
    widget.activeRestocks![_codeName] = time;
    await Prefs().setActiveRestocks(json.encode(widget.activeRestocks));
    widgetTopics.reconcile();
    if (mounted) setState(() {});

    final alertsEnabled = await Prefs().getRestocksNotificationEnabled();
    if (!alertsEnabled) {
      BotToast.showText(
        text: "Restock notifications are OFF, activate them in Alerts",
        textStyle: const TextStyle(
          fontSize: 14,
          color: Colors.white,
        ),
        contentColor: _themeProvider.getTextColor(Colors.orange[700]),
        duration: const Duration(seconds: 4),
        contentPadding: const EdgeInsets.all(10),
      );
    }
  }

  // Deletes in Firestore even if missing locally
  Future _removeToActiveRestockAlerts() async {
    final widgetTopics = context.read<RestockWidgetTopicsController>();
    final success = await FirestoreHelper().setRestockActiveAlert(_codeName, null);
    if (!success) return;
    widget.activeRestocks!.remove(_codeName);
    await Prefs().setActiveRestocks(json.encode(widget.activeRestocks));
    widgetTopics.reconcile();
    if (mounted) setState(() {});
  }

  Row _firstRow(ForeignStock stock) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Image.asset(
          'images/torn_items/small/${stock.id}_small.png',
          width: 24,
          height: 24,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: _themeProvider.getTextColor(Colors.grey.shade200),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Icon(
                Icons.image_not_supported,
                size: 16,
                color: _themeProvider.getTextColor(Colors.grey.shade600),
              ),
            );
          },
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 100,
              child: Text.rich(
                TextSpan(
                  text: stock.name!.contains(' ') ? stock.name!.substring(0, stock.name!.lastIndexOf(' ') + 1) : null,
                  children: [
                    // Last word and button wrap together
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: Text(stock.name!.split(' ').last)),
                          BasketButton(
                            inBasket: widget.inBasket,
                            onPressed: () => widget.basketCallback(stock, _alternativeId()),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.inventoryEnabled && stock.inventoryQuantity != null)
              SizedBox(
                width: 100,
                child: Text(
                  "Inv: x${stock.inventoryQuantity}",
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            if (widget.showArrivalTime) _arrivalTime(),
          ],
        ),
        SizedBox(
          width: 55,
          child: Text(
            'x${stock.quantity}',
            style: TextStyle(
              color: stock.quantity! > 0
                  ? _themeProvider.getTextColor(Colors.green)
                  : _themeProvider.getTextColor(Colors.red),
              fontWeight: stock.quantity! > 0 ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: FittedBox(fit: BoxFit.scaleDown, child: _returnLastUpdated()),
        ),
        const SizedBox(width: 10),
      ],
    );
  }

  Widget _secondRow(ForeignStock stock) {
    // Travel time per hour, round trip

    // We recalculate profit here so that it changes with capacity or ticket type
    // in realtime. The profit that came from the parent was only for sorting just
    // after retrieving data
    stock.profit = hourlyProfit(
      stock.value,
      country: widget.foreignStock.country,
      ticket: widget.ticket,
      reductionPercent: _settingsProvider.travelTimeReduction,
    );

    // Currency configuration
    final costCurrency = NumberFormat("#,##0", "en_US");

    // Item cost
    Widget costWidget;
    String moneyToBuy = '';
    String moneyToBuyExtra = '';
    Color? moneyToBuyColor = Colors.grey;
    if (widget.profile!.moneyOnHand! >= stock.cost! * widget.capacity!) {
      moneyToBuy = 'You have the \$${costCurrency.format(stock.cost! * widget.capacity!)} necessary to '
          'buy ${widget.capacity} ${stock.name}';
      moneyToBuyColor = Colors.green[800];
      costWidget = Row(
        children: [
          GestureDetector(
            child: Showcase(
              key: _showcaseMoneyIcon,
              title: 'Quick money check',
              description: '\nTap to see if you need to carry some more money before your departure.'
                  ' If you do, tap the safe to vault icon to access it in game.',
              targetPadding: const EdgeInsets.all(10),
              disableMovingAnimation: true,
              textColor: _themeProvider.mainText,
              tooltipBackgroundColor: _themeProvider.secondBackground,
              descTextStyle: const TextStyle(fontSize: 13),
              tooltipPadding: const EdgeInsets.all(20),
              child: Icon(
                MdiIcons.cash,
                color: moneyToBuyColor,
              ),
            ),
            onTap: () {
              BotToast.showText(
                text: moneyToBuy,
                textStyle: const TextStyle(
                  fontSize: 14,
                  color: Colors.white,
                ),
                contentColor: _themeProvider.getTextColor(moneyToBuyColor),
                duration: const Duration(seconds: 4),
                contentPadding: const EdgeInsets.all(10),
              );
            },
          ),
          const SizedBox(width: 5),
          _stockCostColumn(costCurrency, stock),
        ],
      );
    } else {
      final requiredTotal = stock.cost! * widget.capacity!;
      final missingAmount = requiredTotal - widget.profile!.moneyOnHand!;
      final howMany = (widget.profile!.moneyOnHand! / stock.cost!).floor();
      final String howManyString = howMany == 0 ? "cannot buy a single" : "can only buy $howMany";
      moneyToBuy = 'You $howManyString ${stock.name} with the money you have.';
      moneyToBuyExtra = 'You need '
          '\$${costCurrency.format(missingAmount)} more '
          '(a total of \$${costCurrency.format(requiredTotal)}) to buy ${widget.capacity}.';
      moneyToBuyColor = Colors.orange[800];
      costWidget = Row(
        children: [
          GestureDetector(
            child: Icon(
              MdiIcons.cash,
              color: moneyToBuyColor,
            ),
            onTap: () {
              BotToast.showCustomText(
                duration: const Duration(seconds: 6),
                onlyOne: true,
                clickClose: true,
                crossPage: false,
                animationDuration: const Duration(milliseconds: 200),
                animationReverseDuration: const Duration(milliseconds: 200),
                toastBuilder: (_) => Padding(
                  padding: const EdgeInsets.all(30),
                  child: Card(
                    color: moneyToBuyColor,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              moneyToBuy,
                              style: const TextStyle(
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Flexible(
                            child: Text(
                              moneyToBuyExtra,
                              style: const TextStyle(
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          GestureDetector(
                            child: const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 40,
                                  height: 40,
                                  child: Image(
                                    image: AssetImage('images/icons/home/vault.png'),
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'Open Vault',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            onTap: () {
                              _openWalletDialog(requiredTotal: requiredTotal, missingAmount: missingAmount);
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
          const SizedBox(width: 5),
          _stockCostColumn(costCurrency, stock),
        ],
      );
    }

    // Profit and profit per hour
    Widget profitWidget;
    Widget profitPerMinuteWidget;
    final profitColor =
        stock.value <= 0 ? _themeProvider.getTextColor(Colors.red) : _themeProvider.getTextColor(Colors.green);

    String profitFormatted = formatProfit(inputInt: stock.value.abs());
    if (stock.value <= 0) {
      profitFormatted = '-\$$profitFormatted';
    } else {
      profitFormatted = '+\$$profitFormatted';
    }

    profitWidget = Text(
      profitFormatted,
      style: TextStyle(color: profitColor),
    );

    // Profit per hour
    String profitPerHourFormatted = formatProfit(inputInt: (stock.profit * widget.capacity!).abs());
    if (stock.profit <= 0) {
      profitPerHourFormatted = '-\$$profitPerHourFormatted';
    } else {
      profitPerHourFormatted = '+\$$profitPerHourFormatted';
    }

    profitPerMinuteWidget = Text(
      '($profitPerHourFormatted/hour)',
      style: TextStyle(color: profitColor, fontSize: 11),
    );

    return Row(
      children: <Widget>[
        Flexible(flex: 2, child: costWidget),
        const SizedBox(width: 8),
        Flexible(child: profitWidget),
        const SizedBox(width: 8),
        Flexible(flex: 2, child: profitPerMinuteWidget),
      ],
    );
  }

  Flexible _stockCostColumn(NumberFormat costCurrency, ForeignStock stock) {
    return Flexible(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '\$${costCurrency.format(stock.cost)}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(
            '(\$${costCurrency.format(stock.cost! * widget.capacity!)})',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 9),
          ),
        ],
      ),
    );
  }

  Widget _countryFlagAndArrow(ForeignStock stock) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        GestureDetector(
          child: Showcase(
            key: _showcaseFlagIcon,
            title: 'Travel Agency',
            description: '\nTap any flag to access the Travel Agency directly from this section!',
            targetPadding: const EdgeInsets.all(10),
            disableMovingAnimation: true,
            textColor: _themeProvider.mainText,
            tooltipBackgroundColor: _themeProvider.secondBackground,
            descTextStyle: const TextStyle(fontSize: 13),
            tooltipPadding: const EdgeInsets.all(20),
            child: CountryCodeAndFlag(stock: stock),
          ),
          onLongPress: () => _flagPressed(stock, shortTap: false),
          onTap: () => _flagPressed(stock, shortTap: true),
        ),
        Showcase(
          key: _showcaseExpandIcon,
          title: 'Detailed view',
          description: '\nClick to expand the item card and learn more details about your travel and stock!',
          targetPadding: const EdgeInsets.all(10),
          disableMovingAnimation: true,
          textColor: _themeProvider.mainText,
          tooltipBackgroundColor: _themeProvider.secondBackground,
          descTextStyle: const TextStyle(fontSize: 13),
          tooltipPadding: const EdgeInsets.all(20),
          child: const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Icon(Icons.keyboard_arrow_down_outlined),
          ),
        ),
      ],
    );
  }

  void _launchMoneyWarning(ForeignStock stock) {
    // Currency configuration
    final costCurrency = NumberFormat("#,##0", "en_US");

    final moneyOnHand = widget.profile!.moneyOnHand!;
    String moneyToBuy = '';
    Color moneyToBuyColor = Colors.grey;
    if (moneyOnHand >= stock.cost! * widget.capacity!) {
      moneyToBuy = 'You HAVE the \$${costCurrency.format(stock.cost! * widget.capacity!)} necessary to '
          'buy ${widget.capacity} ${stock.name}';
      moneyToBuyColor = _themeProvider.getTextColor(Colors.green);
    } else {
      moneyToBuy = 'You DO NOT HAVE the \$${costCurrency.format(stock.cost! * widget.capacity!)} '
          'necessary to buy ${widget.capacity} ${stock.name}. Add another '
          '\$${costCurrency.format((stock.cost! * widget.capacity!) - moneyOnHand)}';
      moneyToBuyColor = _themeProvider.getTextColor(Colors.red);
    }

    BotToast.showText(
      clickClose: true,
      text: moneyToBuy,
      textStyle: const TextStyle(
        fontSize: 14,
        color: Colors.white,
      ),
      contentColor: moneyToBuyColor,
      duration: const Duration(seconds: 4),
      contentPadding: const EdgeInsets.all(10),
    );
  }

  Widget _returnLastUpdated() {
    final inputTime = DateTime.fromMillisecondsSinceEpoch(widget.foreignStock.timestamp! * 1000);
    final timeDifference = DateTime.now().difference(inputTime);

    // Format time string using helper method
    final timeString = _formatTimeDifference(timeDifference);

    Color color;
    IconData icon = Icons.satellite_alt_outlined;
    bool isCached = false;

    // Check if data is from cache (Torn PDA Database)
    if (widget.isDataFromCache) {
      color = _themeProvider.getTextColor(Colors.red);
      icon = MdiIcons.database;
      isCached = true;
    } else if (timeDifference.inMinutes < 1) {
      color = _themeProvider.getTextColor(Colors.green);
    } else if (timeDifference.inMinutes >= 1 && timeDifference.inMinutes < 30) {
      color = _themeProvider.getTextColor(Colors.green);
    } else if (timeDifference.inMinutes >= 30 && timeDifference.inHours < 1) {
      color = _themeProvider.getTextColor(Colors.orange);
    } else if (timeDifference.inHours >= 1 && timeDifference.inDays < 1) {
      color = _themeProvider.getTextColor(timeDifference.inHours == 1 ? Colors.orange : Colors.red);
    } else {
      color = _themeProvider.getTextColor(Colors.red);
    }

    return GestureDetector(
      onTap: () {
        if (isCached) {
          // Simple info for cached data
          BotToast.showText(
            text: "Main providers cannot be reached!"
                "\n\nThis is cached data ${timeString == 'now' ? 'updated seconds now' : 'last updated $timeString ago'}\n\n"
                "IMPORTANT: quantity and restock information might have changed since then!",
            textStyle: const TextStyle(
              fontSize: 14,
            ),
            contentColor: Colors.orange.shade600,
            duration: const Duration(seconds: 5),
            contentPadding: const EdgeInsets.all(12),
          );
        } else {
          // Show normal update info
          BotToast.showText(
            text:
                "${widget.providerName ?? 'Live'} data recorded ${timeString == 'now' ? 'seconds ago' : '$timeString ago'}",
            textStyle: const TextStyle(
              fontSize: 14,
              color: Colors.white,
            ),
            contentColor: Colors.blue.shade800,
            duration: const Duration(seconds: 3),
            contentPadding: const EdgeInsets.all(12),
          );
        }
      },
      child: Container(
        decoration: isCached
            ? BoxDecoration(
                border: Border.all(color: Colors.red, width: 1.5),
                borderRadius: BorderRadius.circular(4),
              )
            : null,
        padding: isCached ? const EdgeInsets.symmetric(horizontal: 4, vertical: 2) : null,
        child: Row(
          children: <Widget>[
            Icon(
              icon,
              size: 14,
              color: color,
            ),
            Padding(
              padding: const EdgeInsets.only(left: 5),
              child: Text(
                timeString,
                style: TextStyle(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Helper to build a single bar/cooldown check widget
  /// Returns a tuple of (widget, wasAffected) where wasAffected is true if the bar/cooldown
  /// will be ready before the return time
  ({Widget widget, bool affected}) _buildBarCheck({
    required int fulltime,
    required DateTime returnTime,
    required String labelFull,
    required String labelOk,
    required String labelWillBeFull,
  }) {
    final DateTime readyTime = DateTime.now().add(Duration(seconds: fulltime));
    
    if (readyTime.isBefore(returnTime)) {
      final Duration gap = returnTime.difference(readyTime);
      String message;
      if (fulltime == 0 || readyTime.isBefore(DateTime.now())) {
        message = labelFull;
      } else if (gap.inHours > 24) {
        message = "$labelWillBeFull more than a day before your return";
      } else {
        message = "$labelWillBeFull ${durationText(gap)} before your return";
      }
      
      return (
        widget: Padding(
          padding: const EdgeInsets.only(left: 5),
          child: Text(
            message,
            style: TextStyle(
              color: _themeProvider.getTextColor(Colors.orange),
              fontSize: 12,
            ),
          ),
        ),
        affected: true,
      );
    } else {
      return (
        widget: Padding(
          padding: const EdgeInsets.only(left: 5),
          child: Text(
            labelOk,
            style: TextStyle(
              color: _themeProvider.getTextColor(Colors.green),
              fontSize: 12,
            ),
          ),
        ),
        affected: false,
      );
    }
  }

  /// Builds all bar/cooldown check widgets for a given return time
  /// Returns list of widgets and whether any affectation was found
  ({List<Widget> widgets, bool anyAffected}) _buildAllBarChecks({
    required DateTime returnTime,
    required bool showOkStatus,
  }) {
    final List<Widget> widgets = [];
    bool anyAffected = false;

    // Energy
    final energy = _buildBarCheck(
      fulltime: widget.profile!.energy!.fulltime!,
      returnTime: returnTime,
      labelFull: "- Energy is full",
      labelOk: "- Energy OK",
      labelWillBeFull: "- Energy will be full",
    );
    if (energy.affected || showOkStatus) widgets.add(energy.widget);
    anyAffected = anyAffected || energy.affected;

    // Nerve
    final nerve = _buildBarCheck(
      fulltime: widget.profile!.nerve!.fulltime!,
      returnTime: returnTime,
      labelFull: "- Nerve is full",
      labelOk: "- Nerve OK",
      labelWillBeFull: "- Nerve will be full",
    );
    if (nerve.affected || showOkStatus) widgets.add(nerve.widget);
    anyAffected = anyAffected || nerve.affected;

    // Drug cooldown
    final drug = _buildBarCheck(
      fulltime: widget.profile!.cooldowns!.drug!,
      returnTime: returnTime,
      labelFull: "- No drug cooldown",
      labelOk: "- Drug cooldown OK",
      labelWillBeFull: "- Drug cooldown will be over",
    );
    if (drug.affected || showOkStatus) widgets.add(drug.widget);
    anyAffected = anyAffected || drug.affected;

    // Medical cooldown
    final medical = _buildBarCheck(
      fulltime: widget.profile!.cooldowns!.medical!,
      returnTime: returnTime,
      labelFull: "- No medical cooldown",
      labelOk: "- Medical cooldown OK",
      labelWillBeFull: "- Medical cooldown will be over",
    );
    if (medical.affected || showOkStatus) widgets.add(medical.widget);
    anyAffected = anyAffected || medical.affected;

    // Booster cooldown
    final booster = _buildBarCheck(
      fulltime: widget.profile!.cooldowns!.booster!,
      returnTime: returnTime,
      labelFull: "- No booster cooldown",
      labelOk: "- Booster cooldown OK",
      labelWillBeFull: "- Booster cooldown will be over",
    );
    if (booster.affected || showOkStatus) widgets.add(booster.widget);
    anyAffected = anyAffected || booster.affected;

    return (widgets: widgets, anyAffected: anyAffected);
  }

  Widget _affectedBars() {
    List<Widget> affected = <Widget>[];

    // Immediate departure section
    affected.add(
      const Text(
        "Bars/cooldowns (immediate departure):",
        style: TextStyle(
          fontSize: 12,
        ),
      ),
    );

    final immediateChecks = _buildAllBarChecks(
      returnTime: _earliestBackToTorn,
      showOkStatus: true,
    );
    affected.addAll(immediateChecks.widgets);

    if (!immediateChecks.anyAffected) {
      affected.add(
        Padding(
          padding: const EdgeInsets.only(left: 5),
          child: Text(
            "No affectation",
            style: TextStyle(
              color: _themeProvider.getTextColor(Colors.green),
              fontSize: 12,
            ),
          ),
        ),
      );
    }

    // Delayed departure section
    if (_delayedDepartureTime.isAfter(DateTime.now())) {
      String whenToTravel = "delayed departure: ${_timeFormatter(_delayedDepartureTime)}";
      if (_delayedDepartureTime.difference(DateTime.now()).inHours > 24) {
        whenToTravel += " on ${_dateFormatter(_delayedDepartureTime)}";
      }

      affected.add(
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            "Bars/cooldowns ($whenToTravel):",
            style: const TextStyle(
              fontSize: 12,
            ),
          ),
        ),
      );

      // Same trip, shifted by the delay
      final DateTime earliestBackToTornDelayed = _earliestBackToTorn.add(_delayedDepartureTime.difference(_leavesTorn));

      final delayedChecks = _buildAllBarChecks(
        returnTime: earliestBackToTornDelayed,
        showOkStatus: false,
      );
      affected.addAll(delayedChecks.widgets);

      if (!delayedChecks.anyAffected) {
        affected.add(
          Padding(
            padding: const EdgeInsets.only(left: 5),
            child: Text(
              "No affectation",
              style: TextStyle(
                color: _themeProvider.getTextColor(Colors.green),
                fontSize: 12,
              ),
            ),
          ),
        );
      }
    }

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: affected,
            ),
          ),
        ],
      ),
    );
  }

  int _restockCount() {
    int restockCount = 0;
    int lastValue = 0;
    _periodicMap.forEach((timestamp, value) {
      if (value > 0 && lastValue == 0) {
        restockCount++;
      }
      lastValue = value;
    });
    return restockCount;
  }

  SplayTreeMap<dynamic, dynamic> _filteredChartMap() {
    SplayTreeMap<dynamic, dynamic> filteredMap = _periodicMap;
    if (_restockCount() > 5) {
      final int latestTimestamp = (_periodicMap.keys.last as int) * 1000;
      final cutoff = DateTime.fromMillisecondsSinceEpoch(latestTimestamp).subtract(
        const Duration(hours: 12),
      );
      final cutoffMillis = cutoff.millisecondsSinceEpoch;

      filteredMap = SplayTreeMap.fromIterable(
        _periodicMap.entries.where(
          (entry) => (entry.key as int) * 1000 >= cutoffMillis,
        ),
        key: (entry) => entry.key,
        value: (entry) => entry.value,
      );
    }

    return filteredMap;
  }

  String _chartRangeDescription() {
    final filteredMap = _filteredChartMap();
    if (filteredMap.length < 2) return "Chart: recent stock history";

    final first = DateTime.fromMillisecondsSinceEpoch(
      (filteredMap.keys.first as int) * 1000,
    );
    final last = DateTime.fromMillisecondsSinceEpoch(
      (filteredMap.keys.last as int) * 1000,
    );
    final range = last.difference(first);
    final rangeText = range.inHours >= 1
        ? "${range.inHours}h"
        : "${range.inMinutes}m";

    if (_restockCount() > 5) {
      return "Chart: last $rangeText, using real time spacing";
    }

    return "Chart: $rangeText of recent history, using real time spacing";
  }

  LineChartData _mainChartData() {
    final filteredMap = _filteredChartMap();
    final spots = <FlSpot>[];
    final restockMarkerLines = <VerticalLine>[];
    double? maxY = 0;

    if (filteredMap.isEmpty) {
      return LineChartData();
    }

    final firstTimestamp = filteredMap.keys.first as int;
    int lastValue = 0;
    var hasPreviousValue = false;

    filteredMap.forEach((timestamp, value) {
      final xValue = ((timestamp as int) - firstTimestamp) / 3600;
      spots.add(FlSpot(xValue.toDouble(), value.toDouble()));
      if (value > maxY) maxY = value.toDouble();

      if (hasPreviousValue && value > 0 && lastValue == 0) {
        restockMarkerLines.add(
          VerticalLine(
            x: xValue.toDouble(),
            color: _themeProvider.getTextColor(Colors.green).withAlpha(150),
            strokeWidth: 1,
            dashArray: [4, 4],
          ),
        );
      }
      lastValue = value;
      hasPreviousValue = true;
    });

    double interval;
    if (maxY! > 1000) {
      interval = 1000;
    } else if (maxY! > 200 && maxY! <= 1000) {
      interval = 200;
    } else if (maxY! > 20 && maxY! <= 200) {
      interval = 20;
    } else {
      interval = 2;
    }

    final maxX = spots.isEmpty ? 0.0 : spots.last.x;
    final bottomInterval = maxX > 0
        ? (maxX / 4).clamp(1.0, 6.0).toDouble()
        : 1.0;

    return LineChartData(
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          fitInsideHorizontally: true,
          fitInsideVertically: false,
          getTooltipColor: (touchedSpot) => Colors.blueGrey.withAlpha(255),
          getTooltipItems: (value) {
            final tooltips = <LineTooltipItem>[];
            for (final spot in value) {
              final ts = firstTimestamp + (spot.x * 3600).round();
              final date = DateTime.fromMillisecondsSinceEpoch(ts * 1000);

              final LineTooltipItem thisItem = LineTooltipItem(
                "${spot.y.toInt()} items"
                "\nat ${_timeFormatter(date)}",
                const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                ),
              );
              tooltips.add(thisItem);
            }

            return tooltips;
          },
        ),
      ),
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        getDrawingHorizontalLine: (value) {
          return FlLine(
            color: _themeProvider.currentTheme == AppTheme.dark
                ? Colors.blueGrey
                : const Color(0xff37434d),
            strokeWidth: 0.4,
          );
        },
      ),
      titlesData: FlTitlesData(
        show: true,
        topTitles: const AxisTitles(
          sideTitles: SideTitles(
            showTitles: false,
          ),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(
            showTitles: false,
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            interval: bottomInterval,
            reservedSize: 28,
            getTitlesWidget: (xValue, titleMeta) {
              if (xValue < 0 || xValue > maxX) return const SizedBox.shrink();

              final ts = firstTimestamp + (xValue * 3600).round();
              final date = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
              final difference = DateTime.now().difference(date).inHours;

              Color myColor = Colors.transparent;
              if (difference < 24) {
                myColor = _themeProvider.getTextColor(Colors.green);
              } else {
                myColor = _themeProvider.getTextColor(Colors.blue);
              }
              final myStyle = TextStyle(
                color: myColor,
                fontSize: 10,
              );

              return SideTitleWidget(
                meta: titleMeta,
                child: Text(
                  _timeFormatter(date)!,
                  style: myStyle,
                ),
              );
            },
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            interval: interval,
            reservedSize: 35,
            getTitlesWidget: (yValue, titleMeta) {
              if (maxY! > 1000) {
                return Text(
                  "${(yValue / 1000).truncate().toStringAsFixed(0)}K",
                  style: TextStyle(
                    color: _themeProvider.currentTheme == AppTheme.dark
                        ? Colors.blueGrey
                        : const Color(0xff67727d),
                    fontSize: 10,
                  ),
                );
              } else if (yValue > 0) {
                return Text(
                  yValue.floor().toString(),
                  style: TextStyle(
                    color: _themeProvider.currentTheme == AppTheme.dark
                        ? Colors.blueGrey
                        : const Color(0xff67727d),
                    fontSize: 10,
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
      borderData: FlBorderData(
        show: true,
        border: Border.all(
          color: const Color(0xff37434d),
        ),
      ),
      minX: 0,
      maxX: maxX == 0 ? 1 : maxX,
      minY: 0,
      maxY: maxY == 0 ? 1.0 : maxY! + maxY! * 0.1,
      extraLinesData: ExtraLinesData(
        verticalLines: restockMarkerLines,
      ),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          isCurved: false,
          gradient: LinearGradient(colors: gradientColors),
          barWidth: 1.5,
          isStrokeCapRound: true,
          dotData: const FlDotData(
            show: false,
          ),
        ),
      ],
    );
  }

  void _calculateDetails() {
    final now = DateTime.now();
    final trip = countryArrival(
      country: widget.foreignStock.country!,
      traveling: widget.travelingCountry,
      landsAt: DateTime.fromMillisecondsSinceEpoch(widget.travelingTimeStamp! * 1000),
      ticket: widget.ticket,
      reductionPercent: _settingsProvider.travelTimeReduction,
      now: now,
    );
    _earliestArrival = trip.arrival;
    _earliestBackToTorn = trip.backInTorn;
    _leavesTorn = trip.leavesTorn;
    _flyingToThisCountry = trip.leg == TripLeg.toThisCountry;
    _flyingElsewhere = trip.leg == TripLeg.toTorn || trip.leg == TripLeg.elsewhere;
    if (_flyingToThisCountry && trip.landed) _landedInWidgetCountry = true;

    final arrival = _timeFormatter(trip.arrival);
    final back = _timeFormatter(trip.back);
    final there = widget.foreignStock.countryFullName;
    final current = widget.travelingCountryFullName;
    _tripExplanatory = switch (trip.leg) {
      TripLeg.home => "",
      TripLeg.toTorn =>
        "You are flying back to Torn\n\n$arrival is your earliest possible arrival time to $there after you land",
      TripLeg.toThisCountry when trip.landed => "You are visiting $current\n\n"
          "If you like it here and would like to come back later, $back is your earliest possible return time if you leave now",
      TripLeg.toThisCountry => "You are flying to $current\n\n"
          "If you like it there and would like to come back later, $back is your earliest possible return time if you leave quickly",
      TripLeg.elsewhere when trip.landed => "You are visiting $current\n\n"
          "$arrival is your earliest possible arrival time to $there after you make your way back to Torn.",
      TripLeg.elsewhere => "You are flying to $current.\n\n"
          "$arrival is your earliest possible arrival time to $there after you make your way back to Torn.",
    };
  }

  Future<void> _showDelayedTravelDialog() {
    final stock = widget.foreignStock;
    final suffix = '${stock.country!.index}${stock.id}';
    return showDelayedTravelDialog(
      context,
      DelayedTravelDialog(
        boardingTime: _delayedDepartureTime,
        country: stock.countryFullName,
        title: "Your flight to ${stock.countryFullName} is ready for boarding!",
        body: "Remember to bring your ${stock.name} import papers!",
        alarmLabel: stock.name,
        hint:
            'Be aware that the restock time calculation might not be exact. You can '
            'shift your notification earlier or later here',
        ids: (
          notification: int.parse('211$suffix'),
          inAppAlarm: int.parse('212$suffix'),
          alarmKit: 'delayed_travel_${stock.country!.index}_${stock.id}',
        ),
        payload: '211',
      ),
    );
  }

  String? _timeFormatter(DateTime time) {
    return TimeFormatter(
      inputTime: time,
      timeFormatSetting: _settingsProvider.currentTimeFormat,
      timeZoneSetting: _settingsProvider.currentTimeZone,
    ).formatHour;
  }

  String? _dateFormatter(DateTime time) {
    return TimeFormatter(
      inputTime: time,
      timeFormatSetting: _settingsProvider.currentTimeFormat,
      timeZoneSetting: _settingsProvider.currentTimeZone,
    ).formatMonthDay;
  }

  void _timerUpdate() {
    setState(() {
      _calculateDetails();
    });
    if (_expandableController.expanded) _loadForecast(retry: false);
  }

  Widget _arrivalTime() {
    return Row(
      children: [
        const Icon(MdiIcons.airplaneLanding, size: 12),
        const SizedBox(width: 2),
        if (_flyingToThisCountry)
          if (_landedInWidgetCountry)
            Text(
              "LANDED",
              style: TextStyle(
                fontSize: 11,
                color: _themeProvider.getTextColor(Colors.green),
                fontStyle: FontStyle.italic,
              ),
            )
          else
            Text(
              "${_timeFormatter(_earliestArrival)}",
              style: TextStyle(
                fontSize: 11,
                color: _themeProvider.getTextColor(Colors.green),
                fontStyle: FontStyle.italic,
              ),
            )
        else if (_flyingElsewhere)
          Row(
            children: [
              Text(
                "${_timeFormatter(_earliestArrival)}",
                style: TextStyle(
                  fontSize: 11,
                  color: _themeProvider.getTextColor(Colors.orange[700]),
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(width: 3),
              GestureDetector(
                child: Icon(
                  Icons.info_outline,
                  size: 13,
                  color: Colors.orange[700],
                ),
                onTap: () {
                  BotToast.showText(
                    text: _tripExplanatory,
                    textStyle: const TextStyle(
                      fontSize: 14,
                      color: Colors.white,
                    ),
                    contentColor: _themeProvider.getTextColor(Colors.grey[700]),
                    duration: const Duration(seconds: 6),
                    contentPadding: const EdgeInsets.all(10),
                  );
                },
              ),
            ],
          )
        else
          Text(
            "${_timeFormatter(_earliestArrival)}",
            style: const TextStyle(
              fontSize: 11,
            ),
          )
      ],
    );
  }

  void _copyToClipboard(String content, String successMessage) {
    Clipboard.setData(ClipboardData(text: content));
    BotToast.showText(
      text: successMessage,
      textStyle: const TextStyle(
        fontSize: 14,
        color: Colors.white,
      ),
      contentColor: Colors.green,
      duration: const Duration(seconds: 4),
      contentPadding: const EdgeInsets.all(10),
    );
  }

  Widget _buildVaultCopyBox({
    required String label,
    required int amount,
    required String successMessage,
    bool highlight = false,
  }) {
    final formattedAmount = formatProfit(inputInt: amount).replaceAll('.0', '');
    final borderColor = highlight ? Colors.blueGrey.shade300 : Colors.blueGrey.shade500;
    final labelColor = _themeProvider.mainText;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _copyToClipboard(amount.toString(), successMessage),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor, width: 1),
          color: Colors.transparent,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  MdiIcons.cash,
                  size: 16,
                  color: _themeProvider.getTextColor(Colors.green),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '$label \$$formattedAmount',
                    textAlign: TextAlign.center,
                    softWrap: true,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: labelColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                Text(
                  'Copy $label',
                  textAlign: TextAlign.center,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: labelColor,
                  ),
                ),
                Icon(
                  Icons.copy_rounded,
                  size: 14,
                  color: labelColor,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openWalletDialog({required int requiredTotal, required int missingAmount}) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false, // user must tap button!
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0.0,
          backgroundColor: Colors.transparent,
          content: SingleChildScrollView(
            child: Stack(
              children: <Widget>[
                SingleChildScrollView(
                  child: Container(
                    padding: const EdgeInsets.only(
                      top: 45,
                      bottom: 16,
                      left: 16,
                      right: 16,
                    ),
                    margin: const EdgeInsets.only(top: 15),
                    decoration: BoxDecoration(
                      color: _themeProvider.secondBackground,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 10.0,
                          offset: Offset(0.0, 10.0),
                        ),
                      ],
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
                              _cashCheckPressed = true;
                              context.read<WebViewProvider>().openBrowserPreference(
                                    context: context,
                                    url: url,
                                    browserTapType: BrowserTapType.short,
                                  );
                            },
                            onLongPress: () async {
                              const url = "https://www.torn.com/properties.php#/p=options&tab=vault";
                              Navigator.of(context).pop();
                              _cashCheckPressed = true;
                              context.read<WebViewProvider>().openBrowserPreference(
                                    context: context,
                                    url: url,
                                    browserTapType: BrowserTapType.long,
                                  );
                            },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                          child: ElevatedButton(
                            child: Row(
                              children: [
                                Image.asset(
                                  'images/icons/faction.png',
                                  width: 15,
                                  height: 15,
                                  color: Colors.white70,
                                ),
                                const SizedBox(width: 15),
                                const Text("Faction vault"),
                              ],
                            ),
                            onPressed: () async {
                              const url = 'https://www.torn.com/factions.php?step=your#/tab=armoury';
                              Navigator.of(context).pop();
                              _cashCheckPressed = true;
                              context.read<WebViewProvider>().openBrowserPreference(
                                    context: context,
                                    url: url,
                                    browserTapType: BrowserTapType.short,
                                  );
                            },
                            onLongPress: () async {
                              const url = "https://www.torn.com/factions.php?step=your#/tab=armoury";
                              Navigator.of(context).pop();
                              _cashCheckPressed = true;
                              context.read<WebViewProvider>().openBrowserPreference(
                                    context: context,
                                    url: url,
                                    browserTapType: BrowserTapType.long,
                                  );
                            },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                          child: ElevatedButton(
                            child: Row(
                              children: [
                                Image.asset(
                                  'images/icons/home/job.png',
                                  width: 15,
                                  height: 15,
                                  color: Colors.white70,
                                ),
                                const SizedBox(width: 15),
                                const Text("Company vault"),
                              ],
                            ),
                            onPressed: () async {
                              const url = 'https://www.torn.com/companies.php#/option=funds';
                              Navigator.of(context).pop();
                              _cashCheckPressed = true;
                              context.read<WebViewProvider>().openBrowserPreference(
                                    context: context,
                                    url: url,
                                    browserTapType: BrowserTapType.short,
                                  );
                            },
                            onLongPress: () async {
                              const url = "https://www.torn.com/companies.php#/option=funds";
                              Navigator.of(context).pop();
                              _cashCheckPressed = true;
                              context.read<WebViewProvider>().openBrowserPreference(
                                    context: context,
                                    url: url,
                                    browserTapType: BrowserTapType.long,
                                  );
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                          child: Column(
                            children: [
                              _buildVaultCopyBox(
                                label: 'Total',
                                amount: requiredTotal,
                                successMessage: 'Total amount copied to clipboard!',
                              ),
                              const SizedBox(height: 10),
                              _buildVaultCopyBox(
                                label: 'Missing',
                                amount: missingAmount,
                                successMessage: 'Missing amount copied to clipboard!',
                                highlight: true,
                              ),
                            ],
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
                    backgroundColor: _themeProvider.secondBackground,
                    child: CircleAvatar(
                      backgroundColor: _themeProvider.secondBackground,
                      radius: 22,
                      child: const SizedBox(
                        height: 34,
                        width: 34,
                        child: Icon(
                          MdiIcons.cash100,
                          color: Colors.green,
                        ),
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

  Future<void> _refreshMoney() async {
    BotToast.showText(
      text: "Refreshing cash on hand, might take a few seconds...",
      textStyle: const TextStyle(
        fontSize: 14,
        color: Colors.white,
      ),
      contentColor: Colors.grey[700]!,
      duration: const Duration(seconds: 4),
      contentPadding: const EdgeInsets.all(15),
    );
    // First try
    await Future.delayed(const Duration(seconds: 5));
    if (mounted) {
      widget.requestMoneyRefresh();
    }
    // Second try
    await Future.delayed(const Duration(seconds: 10));
    if (mounted) {
      widget.requestMoneyRefresh();
    }
    // Third try
    await Future.delayed(const Duration(seconds: 20));
    if (mounted) {
      widget.requestMoneyRefresh();
    }
  }

  /// Helper method to format time difference consistently
  String _formatTimeDifference(Duration timeDifference) {
    if (timeDifference.inMinutes < 1) {
      return 'now';
    } else if (timeDifference.inMinutes == 1 && timeDifference.inHours < 1) {
      return '1 min';
    } else if (timeDifference.inMinutes > 1 && timeDifference.inMinutes < 60) {
      return '${timeDifference.inMinutes} min';
    } else if (timeDifference.inHours == 1 && timeDifference.inDays < 1) {
      return '1 hour';
    } else if (timeDifference.inHours > 1 && timeDifference.inDays < 1) {
      return '${timeDifference.inHours} hours';
    } else if (timeDifference.inDays == 1) {
      return '1 day';
    } else if (timeDifference.inDays > 1) {
      return '${timeDifference.inDays} days';
    } else {
      return 'cached';
    }
  }
}
