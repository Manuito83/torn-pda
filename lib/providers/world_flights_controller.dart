import 'dart:async';
import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/territory_map/world_land.dart';
import 'package:torn_pda/models/travel/flight_routes.dart';
import 'package:torn_pda/models/travel/stock_events.dart';
import 'package:torn_pda/models/travel/stock_file.dart';
import 'package:torn_pda/models/travel/travel_stats.dart';
import 'package:torn_pda/providers/faction_flights_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/utils/remote_files.dart';

const _refreshEvery = Duration(minutes: 1);

class WorldFlightsController extends ChangeNotifier {
  WorldFlightsController({required SettingsProvider settings, RemoteFiles? files, this.source = const FlightsSource()})
    : _settings = settings,
      _files = files ?? RemoteFiles();

  final SettingsProvider _settings;
  final RemoteFiles _files;
  final FlightsSource source;

  WorldLand? land;
  List<FlightRoute>? routes;
  List<StockEvent> events = const [];
  TravelStats? stats;
  bool loading = false;
  bool failed = false;

  ({List<FlightRoute> routes, int generatedAt})? _routesFile;
  final _etags = <String, String>{};
  Timer? _timer;
  bool _disposed = false;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  // Only with the page in front
  void run(bool running) {
    if (!running) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    if (_timer != null) return;
    _timer = Timer.periodic(_refreshEvery, (_) => refresh());
    unawaited(refresh());
  }

  // Keeps what it had on a 304
  Future<void> _read<T>(String path, T Function(Uint8List bytes) parse, void Function(T file) keep) async {
    final download = await _files.downloadStockFile(
      path,
      viaWorker: _settings.foreignStocksWorkerReadRemoteConfig,
      etag: _etags[path] ?? '',
    );
    final bytes = download.bytes;
    if (bytes == null) return;
    keep(parse(bytes));
    _etags[path] = download.etag;
  }

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    _changed();
    if (land == null) {
      try {
        land = await source.land();
      } catch (e) {
        log('world flights: land unreadable: $e');
      }
    }
    try {
      await _read(flightsFilePath, flightRoutesFromFile, (file) => _routesFile = file);
      final file = _routesFile!;
      // Old and empty is a quiet night
      final down = file.routes.isNotEmpty && publishedFileOld(file.generatedAt, flightsFileMaxAge, now: DateTime.now());
      routes = down ? null : file.routes;
      failed = down;
    } catch (e) {
      failed = true;
      log('world flights: routes unreadable: $e');
    }
    try {
      await _read(stockEventsFilePath, stockEventsFromFile, (file) => events = file);
    } catch (e) {
      log('world flights: events unreadable: $e');
    }
    try {
      await _read(travelStatsFilePath, travelStatsFromFile, (file) => stats = file);
    } catch (e) {
      log('world flights: stats unreadable: $e');
    }
    if (stats case final read? when publishedFileOld(read.generatedAt, travelStatsMaxAge, now: DateTime.now())) {
      stats = null;
    }
    loading = false;
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
