import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/utils/firebase_firestore.dart';

const _readTimeout = Duration(seconds: 15);

// Null when the document doesn't exist
typedef StockHistoryRead = Future<Map<String, dynamic>?> Function(String codeName);

enum StockHistoryStatus { loading, failed, missing, ready }

typedef StockAlternative = ({String codeName, String name, int quantity, int quantityAt, int profit});

typedef AlternativeSearch = ({bool loading, bool failed, StockAlternative? best, ItemForecast? forecast});

Future<Map<String, dynamic>?> _readFromFirestore(String codeName) async {
  final snapshot = await FirestoreHelper().getStockInformation(codeName);
  return snapshot.data() as Map<String, dynamic>?;
}

class ForeignStockForecastController extends ChangeNotifier {
  ForeignStockForecastController({StockHistoryRead read = _readFromFirestore}) : _read = read;

  final StockHistoryRead _read;
  final _histories = <String, StockHistory>{};
  final _statuses = <String, StockHistoryStatus>{};
  final _pending = <String, Future<void>>{};
  bool _disposed = false;

  StockHistoryStatus? status(String codeName) => _statuses[codeName];

  // Read once per visit
  Future<void> load(String codeName, {bool retry = true}) {
    if (_pending[codeName] case final reading?) return reading;
    final current = _statuses[codeName];
    if (current != null && (current != StockHistoryStatus.failed || !retry)) return Future.value();
    return _pending[codeName] = _readHistory(codeName).whenComplete(() {
      _pending.remove(codeName);
    });
  }

  Future<void> _readHistory(String codeName) async {
    _statuses[codeName] = StockHistoryStatus.loading;
    _changed();
    try {
      final json = await _read(codeName).timeout(_readTimeout);
      if (json == null) {
        _statuses[codeName] = StockHistoryStatus.missing;
      } else {
        _histories[codeName] = StockHistory.fromJson(json);
        _statuses[codeName] = StockHistoryStatus.ready;
      }
    } catch (e) {
      log('foreign stock forecast: $codeName failed: $e');
      _statuses[codeName] = StockHistoryStatus.failed;
    }
    _changed();
  }

  ItemForecast? forecast(
    String codeName, {
    required int quantity,
    required int quantityAt,
    required DateTime arrival,
    DateTime? now,
  }) {
    final history = _histories[codeName];
    if (history == null) return null;
    return itemForecast(
      history,
      quantity: quantity,
      quantityAt: quantityAt,
      now: now ?? DateTime.now(),
      arrival: arrival,
    );
  }

  // Reads the country only if empty
  Future<void> loadWithAlternatives(
    String codeName, {
    required int quantity,
    required int quantityAt,
    required DateTime arrival,
    required Iterable<StockAlternative> options,
    DateTime? now,
    bool retry = true,
  }) async {
    await load(codeName, retry: retry);
    final own = forecast(codeName, quantity: quantity, quantityAt: quantityAt, arrival: arrival, now: now);
    if (!arrivesEmpty(own?.arrival)) return;
    await Future.wait(
      options.where((option) => option.codeName != codeName).map((option) => load(option.codeName, retry: retry)),
    );
  }

  // Null unless the item arrives empty
  AlternativeSearch? alternative(
    String codeName, {
    required int quantity,
    required int quantityAt,
    required DateTime arrival,
    required Iterable<StockAlternative> options,
    DateTime? now,
  }) {
    final own = forecast(codeName, quantity: quantity, quantityAt: quantityAt, arrival: arrival, now: now);
    if (!arrivesEmpty(own?.arrival)) return null;
    var loading = false;
    var failed = false;
    final forecasts = <String, ItemForecast>{};
    final candidates = <({StockAlternative item, ArrivalStock? arrival, int profit})>[];
    for (final option in options) {
      if (option.codeName == codeName) continue;
      switch (_statuses[option.codeName]) {
        case StockHistoryStatus.loading:
          loading = true;
        case StockHistoryStatus.failed:
          failed = true;
        case StockHistoryStatus.ready:
          final optionForecast = forecast(
            option.codeName,
            quantity: option.quantity,
            quantityAt: option.quantityAt,
            arrival: arrival,
            now: now,
          )!;
          forecasts[option.codeName] = optionForecast;
          candidates.add((item: option, arrival: optionForecast.arrival, profit: option.profit));
        case StockHistoryStatus.missing || null:
          break;
      }
    }
    final best = bestAlternative(candidates, minProfit: 1);
    return (loading: loading, failed: failed, best: best, forecast: forecasts[best?.codeName]);
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _histories.clear();
    _statuses.clear();
    _pending.clear();
    super.dispose();
  }
}
