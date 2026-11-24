import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/airport_buildings.dart';
import 'package:torn_pda/models/territory_map/airport_ground.dart';
import 'package:torn_pda/models/territory_map/city_planes.dart';
import 'package:torn_pda/models/territory_map/city_night.dart';
import 'package:torn_pda/models/territory_map/flight_usage.dart';
import 'package:torn_pda/models/territory_map/flight_weather.dart';
import 'package:torn_pda/models/territory_map/parked_aircraft.dart';
import 'package:torn_pda/providers/flight_boards_controller.dart';
import 'package:torn_pda/providers/flight_progress_controller.dart';
import 'package:torn_pda/providers/flight_scene_loader.dart';
import 'package:torn_pda/providers/friends_provider.dart';
import 'package:torn_pda/providers/territory_map_orientation.dart';
import 'package:torn_pda/utils/territory_map/flight_weather_feed.dart';

class FlightHostController extends ChangeNotifier {
  FlightHostController(this._orientation, {required this.saveBars, required this.progress}) {
    progress.addListener(_progressChanged);
    loader.addListener(notifyListeners);
    _progressChanged();
  }

  final TerritoryMapOrientation _orientation;
  final FlightProgressController progress;
  final loader = FlightSceneLoader();
  final _weatherFeed = FlightWeatherFeed();

  NightLevel Function() night = () => daylight;

  final jokesHeard = <String>{};

  // Returns how to put the bars back
  final VoidCallback Function() saveBars;
  VoidCallback? _restoreBars;

  Weather weather = parseMetar(flightReport(null, DateTime.now()));

  RideEnd parked = hangarSpot;
  Map<AircraftKind, RideEnd> spares = const {};
  AircraftKind sheetAircraft = AircraftKind.sparrow;

  List<AirportBuilding> airport = const [];
  AirportGroundPlan? ground;
  TaxiRoutes _taxiways = noTaxiRoutes;
  Future<void>? _airportLoad;
  bool sheetOpen = false;

  bool doorSheetOpen = false;
  bool boardsSheetOpen = false;
  bool riding = false;
  Route<void>? ride;
  final _dialogs = <Route<Object?>>{};

  FlightBoardsController? _boards;
  bool _turnedPhone = false;
  bool _disposed = false;
  bool _hangarCounted = false;

  bool get disposed => _disposed;
  bool get gameShown => progress.shown && progress.loaded;
  bool get boardsShown => gameShown && progress.boardsShown;
  bool get anySheetOpen => sheetOpen || doorSheetOpen || boardsSheetOpen;
  bool get sceneReady => loader.prep == FlightPrep.ready && !progress.desk.asking;
  bool get hangarOpen => progress.hangar == HangarState.open;
  bool get underWorks => progress.underWorks;
  bool get schoolShown => schoolInHangar(level: progress.level, hangar: progress.hangar);
  bool get lightOn => !hangarOpen && night().dark >= 1;
  TaxiRoutes get taxiways => gameShown && !riding ? _taxiways : noTaxiRoutes;

  void nightChanged() => notifyListeners();

  void _progressChanged() {
    if (gameShown) _airportLoad ??= _readAirport();
    notifyListeners();
  }

  Future<void> _readAirport() async {
    try {
      final world = await loader.loadWorld(), plan = airportPlan(world);
      if (_disposed || plan == null) return;
      airport = airportBuildings(plan, hangarSpot.spot);
      ground = airportGroundPlan(world);
      spares = spareAircraft(airportGround(world));
      final ways = terminalTaxiRoutes(world);
      _taxiways = (inbound: taxiRoutesFrom(ways.inbound), outbound: taxiRoutesFrom(ways.outbound));
      notifyListeners();
    } catch (_) {
      _airportLoad = null;
    }
  }

  bool touchTower() {
    if (underWorks || !towerLineShown(progress.hangar)) return false;
    progress.step(HangarStep.tookKey);
    doorSheetOpen = false;
    notifyListeners();
    return true;
  }

  void countHangarSeen() {
    if (_hangarCounted) return;
    _hangarCounted = true;
    progress.usage.count(flightHangarVisibleFeature);
  }

  bool touchDoor() {
    progress.usage.count(flightHangarTapFeature);
    final step = hangarTapStep(progress.hangar);
    progress.step(step);
    doorSheetOpen = step != HangarStep.opened;
    // closeSheet notifies too
    if (doorSheetOpen && sheetOpen) {
      closeSheet();
    } else {
      notifyListeners();
    }
    return step == HangarStep.opened;
  }

  void touchWorks() => progress.usage.count(flightHangarTapFeature);

  void touchAircraft([AircraftKind kind = AircraftKind.sparrow]) {
    sheetAircraft = kind;
    progress.usage.count(flightAircraftTapFeature);
    progress.usage.count(flightAircraftFeature(FlightAircraftCount.tap, kind));
  }

  FlightBoardsController boardsFor(FriendsProvider friends) =>
      _boards ??= FlightBoardsController(friends: friends)..addListener(notifyListeners);

  void dialogOpened(Route<Object?> route) {
    if (_disposed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => route.navigator?.removeRoute(route));
    } else {
      _dialogs.add(route);
    }
  }

  void dialogClosed(Route<Object?> route) => _dialogs.remove(route);

  void closeDoorSheet() {
    doorSheetOpen = false;
    notifyListeners();
  }

  void prepareScene(
    ui.Image? Function() mapImage,
    ui.Rect mapBounds,
    ui.Color background,
    FactionView Function() factions,
    String? tagImage, {
    required bool sheet,
  }) {
    loader.keep();
    sheetOpen = sheet;
    boardsSheetOpen = !sheet;
    doorSheetOpen = false;
    notifyListeners();
    unawaited(_refreshWeather());
    if (loader.needsLoad) unawaited(_prepare(mapImage(), mapBounds, background, factions(), tagImage));
  }

  Future<void> _prepare(
    ui.Image? mapImage,
    ui.Rect mapBounds,
    ui.Color background,
    FactionView factions,
    String? tagImage,
  ) async {
    await loader.prepare(mapImage, mapBounds, background, factions, tagImage);
    if (loader.prep == FlightPrep.failed) progress.usage.count(flightLoadFailFeature);
  }

  Future<void> _refreshWeather() async {
    final report = await _weatherFeed.report();
    if (_disposed || riding || report.trim() == weather.raw) return;
    weather = parseMetar(report);
    notifyListeners();
  }

  void closeSheet() {
    if (_disposed) return;
    sheetOpen = false;
    if (!riding) loader.dropLater();
    notifyListeners();
  }

  void boardsClosed() {
    if (_disposed) return;
    boardsSheetOpen = false;
    if (!sheetOpen && !riding) loader.dropLater();
    notifyListeners();
  }

  void startRide({double? dark}) {
    if (_disposed) return;
    loader.keep();
    riding = true;
    sheetOpen = false;
    _turnedPhone = !_orientation.landscape;
    if (_turnedPhone) _orientation.toggle();
    loader.scene?.setTime(dark ?? night().dark);
    _restoreBars = saveBars();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    notifyListeners();
  }

  void land(RideEnd end) {
    if (_disposed) return;
    parked = end.parked ? end : hangarSpot;
    notifyListeners();
  }

  void endRide() {
    if (_disposed) return;
    riding = false;
    ride = null;
    if (_turnedPhone && _orientation.landscape) _orientation.toggle();
    _turnedPhone = false;
    _restoreBars?.call();
    _restoreBars = null;
    loader.dropLater();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    progress.removeListener(_progressChanged);
    loader.removeListener(notifyListeners);
    _boards?.dispose();
    if (_turnedPhone && riding && _orientation.landscape) _orientation.toggle();
    final routes = [?ride, ..._dialogs], scene = loader.release(), restoreBars = riding ? _restoreBars : null;
    riding = false;
    _turnedPhone = false;
    ride = null;
    _restoreBars = null;
    _dialogs.clear();
    loader.dispose();
    if (routes.isEmpty && restoreBars == null) {
      scene?.dispose();
    } else {
      // After the frame; route before scene
      WidgetsBinding.instance.addPostFrameCallback((_) {
        restoreBars?.call();
        for (final route in routes) {
          if (route.isActive) route.navigator?.removeRoute(route);
        }
        WidgetsBinding.instance.addPostFrameCallback((_) => scene?.dispose());
      });
    }
    super.dispose();
  }
}
