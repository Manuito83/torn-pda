import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/items_model.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart';
import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/basket_ready.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/shop_capacity.dart';
import 'package:torn_pda/models/travel/stock_file.dart';
import 'package:torn_pda/models/travel/stock_sources.dart';
import 'package:torn_pda/providers/api/api_v1_calls.dart';
import 'package:torn_pda/providers/foreign_stock_basket_controller.dart';
import 'package:torn_pda/providers/foreign_stock_forecast_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/travel_clocks_controller.dart';
import 'package:torn_pda/utils/remote_files.dart';

const _tick = Duration(seconds: 30);
const _stockFileEvery = Duration(minutes: 3);

class BasketReadyController extends ChangeNotifier {
  BasketReadyController({required SettingsProvider settings, required bool Function() visible})
    : _settings = settings,
      _visible = visible;

  final SettingsProvider _settings;
  final bool Function() _visible;
  final _files = RemoteFiles();
  late final _stockFiles = StockFileCache(_files);

  late final _forecasts = ForeignStockForecastController(useFile: () => _settings.foreignStocksHistoryFromFile);
  late final baskets = ForeignStockBasketController(
    forecasts: _forecasts,
    tourismDay: () => isTourismDay(DateTime.now()),
  );
  final clocks = TravelClocksController();

  // Absent from a file is not gone
  final _stocks = <String, ForeignStock>{};
  DateTime? _fileAt;
  bool _failed = false;
  ItemsModel? _items;
  OwnProfileExtended? _profile;
  List<BasketReady>? _ready;
  Timer? _ticker;
  bool _refreshing = false;
  bool _disposed = false;

  // Null until the first pass
  List<BasketReady>? get ready => _ready;

  ReadySummary? get summary => _ready == null ? null : readySummary(_ready!);

  bool get failed => _failed;

  OwnProfileExtended? get profile => _profile;

  String itemName(int itemId) => _items?.items?['$itemId']?.name ?? '#$itemId';

  // Once, then only follows the profile
  void start(OwnProfileExtended? profile) {
    useProfile(profile);
    if (_ticker != null) return;
    _refresh();
    _ticker = Timer.periodic(_tick, (_) {
      if (_visible()) _refresh();
    });
  }

  void useProfile(OwnProfileExtended? profile) {
    final travel = profile?.travel;
    final changed =
        travel?.destination != _profile?.travel?.destination || travel?.timestamp != _profile?.travel?.timestamp;
    _profile = profile;
    clocks.useProfile(profile);
    if (changed && _ready != null) _compute();
  }

  // Saved for this trip
  Future<void> leaveFor(String countryCode, int profit) {
    baskets.countTrip(countryCode, profit: profit);
    return baskets.repeat(countryCode);
  }

  Future<void> _refresh() async {
    if (_refreshing || !_settings.basketReadyIconEnabledRemoteConfig) return;
    _refreshing = true;
    try {
      await baskets.load();
      if (baskets.countries.isEmpty) {
        _ready = [];
        return;
      }
      final now = DateTime.now();
      final fileTurn = _fileAt == null || now.difference(_fileAt!) >= _stockFileEvery;
      if (fileTurn) {
        _fileAt = now;
        _failed = !await _readFile(now);
        if (_disposed) return;
        if (_items == null) {
          final items = await ApiCallsV1.getItems();
          if (_disposed) return;
          if (items is ItemsModel) _items = items;
        }
      }
      await clocks.reloadActive();
      unawaited(clocks.loadOc(wanted: _settings.travelOrganizedCrimeWarning));
      final model = stockModel(_stocks.values);
      await Future.wait(
        baskets.countries.map(
          (code) => baskets.loadForecasts(code, basketStocks(model, _items, code), retry: fileTurn),
        ),
      );
      if (!_disposed) _compute();
    } finally {
      _refreshing = false;
      _changed();
    }
  }

  // False if off, unreachable or old
  Future<bool> _readFile(DateTime now) async {
    if (_files.sample) return false;
    final files = await _stockFiles.read(
      viaWorker: _settings.foreignStocksPdaServerRemoteConfig,
      workerFile: _settings.foreignStocksPlayerDataRemoteConfig,
    );
    if (!files.reached) return false;
    final excluded = _settings.foreignStocksRemoteExcluded;
    final file = newestStockFile(
      firebase: files.firebase,
      worker: files.worker,
      now: now,
      keep: (stock) => stockInMix(stock.source, excluded),
    );
    if (file == null) {
      _forgetFile();
      return false;
    }
    _stocks
      ..addAll(file.stocks)
      // Held stocks obey the mix too
      ..removeWhere((_, stock) => !stockInMix(stock.source, excluded));
    return true;
  }

  // Old stocks count as no data
  void _forgetFile() {
    _stocks.clear();
    _stockFiles.clear();
  }

  void _compute() {
    final flight = basketFlight(
      _profile?.travel,
      ticket: _settings.travelTicket,
      reductionPercent: _settings.travelTimeReduction,
    );
    if (flight == null) {
      _ready = [];
      _changed();
      return;
    }
    final now = DateTime.now();
    final model = stockModel(_stocks.values);
    final ready = <BasketReady>[];
    for (final code in baskets.countries) {
      final basket = baskets.basket(code);
      final country = CountryHelper.fromCode(code);
      if (basket == null || country == null) continue;
      final stocks = basketStocks(model, _items, code);
      final view = isHere(country, flight, now)
          ? baskets.view(
              code,
              stocks,
              flight: flight,
              feePercent: _settings.foreignStockSellingFee,
              limit: clocks.limit(now),
              now: now,
            )
          : null;
      final result = basketReady(
        basket,
        baskets.itemsAt(
          code,
          stocks,
          arrival: nextBasketTrip(country, flight, now: now).arrival,
          now: now,
        ),
        flight: flight,
        feePercent: _settings.foreignStockSellingFee,
        now: now,
        limit: clocks.limit(now),
        here: view == null
            ? null
            : basketHere(basket, [
                for (final line in view.lines)
                  (itemId: line.stock.itemId, quantity: line.quantity, profit: line.profit, forecast: line.forecast),
              ], view.trip),
      );
      if (result != null) ready.add(result);
    }
    _ready = ready;
    _changed();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    baskets.dispose();
    _forecasts.dispose();
    clocks.dispose();
    super.dispose();
  }
}
