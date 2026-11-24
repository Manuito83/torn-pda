import 'dart:async';
import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/territory_map/world_land.dart';
import 'package:torn_pda/models/travel/flight_routes.dart';
import 'package:torn_pda/models/travel/stock_events.dart';
import 'package:torn_pda/models/travel/stock_file.dart';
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
  bool loading = false;
  bool failed = false;

  ({List<FlightRoute> routes, int generatedAt})? _routesFile;
  String _routesEtag = '';
  String _eventsEtag = '';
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
      final download = await _files.downloadStockFile(
        flightsFilePath,
        viaWorker: _settings.foreignStocksWorkerReadRemoteConfig,
        etag: _routesEtag,
      );
      if (download.bytes case final bytes?) {
        _routesFile = flightRoutesFromFile(bytes);
        _routesEtag = download.etag;
      }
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
      final download = await _files.downloadStockFile(
        stockEventsFilePath,
        viaWorker: _settings.foreignStocksWorkerReadRemoteConfig,
        etag: _eventsEtag,
      );
      if (download.bytes case final bytes?) {
        events = stockEventsFromFile(bytes);
        _eventsEtag = download.etag;
      }
    } catch (e) {
      log('world flights: events unreadable: $e');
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
