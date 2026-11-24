import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/models/travel/stock_history_file.dart';
import 'package:torn_pda/utils/firebase_firestore.dart';
import 'package:torn_pda/utils/remote_files.dart';

const _readTimeout = Duration(seconds: 15);
const _fileTimeout = Duration(seconds: 6);
const _fileEvery = Duration(minutes: 10);

// Null when the document doesn't exist
typedef StockHistoryRead = Future<Map<String, dynamic>?> Function(String codeName);

// Null bytes means 304
typedef StockFileRead = Future<({Uint8List? bytes, String etag})> Function(String path, String etag);

enum StockHistoryStatus { loading, failed, missing, ready }

typedef StockAlternative = ({String codeName, String name, int quantity, int quantityAt, int profit});

typedef AlternativeSearch = ({bool loading, bool failed, StockAlternative? best, ItemForecast? forecast});

Future<Map<String, dynamic>?> _readFromFirestore(String codeName) async {
  final snapshot = await FirestoreHelper().getStockInformation(codeName);
  return snapshot.data() as Map<String, dynamic>?;
}

Future<({Uint8List? bytes, String etag})> _readFromWorker(String path, String etag) =>
    RemoteFiles().downloadStockFile(path, viaWorker: true, etag: etag, timeout: _fileTimeout);

class ForeignStockForecastController extends ChangeNotifier {
  ForeignStockForecastController({
    StockHistoryRead read = _readFromFirestore,
    StockFileRead readFile = _readFromWorker,
    bool Function()? useFile,
    DateTime Function() now = DateTime.now,
  }) : _read = read,
       _readFile = readFile,
       _useFile = useFile ?? (() => false),
       _now = now;

  final StockHistoryRead _read;
  final StockFileRead _readFile;
  final bool Function() _useFile;
  final DateTime Function() _now;
  final _histories = <String, StockHistory>{};
  final _statuses = <String, StockHistoryStatus>{};
  final _pending = <String, Future<void>>{};
  // Per country, failures too
  final _files = <String, ({StockHistoryFile? file, String etag, DateTime readAt})>{};
  final _filesPending = <String, Future<StockHistoryFile?>>{};
  // Last file try per item
  final _fileTries = <String, DateTime>{};
  // Kept until the file has them
  final _fromFirestore = <String>{};
  bool _disposed = false;

  StockHistoryStatus? status(String codeName) => _statuses[codeName];

  // Read once per visit
  Future<void> load(String codeName, {bool retry = true}) {
    if (_pending[codeName] case final reading?) return reading;
    final current = _statuses[codeName];
    final fileTry = _fileTries[codeName];
    final refresh = fileTry != null && _now().difference(fileTry) >= _fileEvery;
    if (current != null && !refresh && (current != StockHistoryStatus.failed || !retry)) return Future.value();
    return _pending[codeName] = _readHistory(codeName).whenComplete(() {
      _pending.remove(codeName);
    });
  }

  // Failed refresh keeps the old history
  Future<void> _readHistory(String codeName) async {
    final refresh = switch (_statuses[codeName]) {
      StockHistoryStatus.ready || StockHistoryStatus.missing => true,
      _ => false,
    };
    if (!refresh) {
      _statuses[codeName] = StockHistoryStatus.loading;
      _changed();
    }
    final useFile = _useFile();
    if (useFile) {
      _fileTries[codeName] = _now();
    } else {
      _fileTries.remove(codeName);
    }
    try {
      if (useFile) {
        final file = await _countryFile(codeName.split('-').first);
        if (fileHistory(file, codeName, now: _now()) case final history?) {
          _histories[codeName] = history;
          _statuses[codeName] = StockHistoryStatus.ready;
          _fromFirestore.remove(codeName);
          _changed();
          return;
        }
        if (refresh && _fromFirestore.contains(codeName)) return;
      }
      final json = await _read(codeName).timeout(_readTimeout);
      _fromFirestore.add(codeName);
      if (json == null) {
        _histories.remove(codeName);
        _statuses[codeName] = StockHistoryStatus.missing;
      } else {
        _histories[codeName] = StockHistory.fromJson(json);
        _statuses[codeName] = StockHistoryStatus.ready;
      }
    } catch (e) {
      log('foreign stock forecast: $codeName failed: $e');
      if (!refresh) _statuses[codeName] = StockHistoryStatus.failed;
    }
    _changed();
  }

  Future<StockHistoryFile?> _countryFile(String country) {
    final cached = _files[country];
    if (cached != null && _now().difference(cached.readAt) < _fileEvery) return Future.value(cached.file);
    return _filesPending[country] ??= _downloadFile(country, cached).whenComplete(() {
      _filesPending.remove(country);
    });
  }

  Future<StockHistoryFile?> _downloadFile(
    String country,
    ({StockHistoryFile? file, String etag, DateTime readAt})? cached,
  ) async {
    var file = cached?.file;
    var etag = cached?.etag ?? '';
    try {
      final download = await _readFile(stockHistoryPath(country), etag);
      if (download.bytes case final bytes?) {
        final read = stockHistoryFromGzip(bytes);
        // R2 can lag behind the worker
        if (read.generatedAt >= (file?.generatedAt ?? 0)) (file, etag) = (read, download.etag);
      }
    } on FormatException catch (e) {
      log('foreign stock forecast: $country file broken: $e');
      (file, etag) = (null, '');
    } catch (e) {
      log('foreign stock forecast: $country file failed: $e');
    }
    _files[country] = (file: file, etag: etag, readAt: _now());
    return file;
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
    return itemForecast(history, quantity: quantity, quantityAt: quantityAt, now: now ?? _now(), arrival: arrival);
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
    _files.clear();
    _filesPending.clear();
    _fileTries.clear();
    _fromFirestore.clear();
    super.dispose();
  }
}
