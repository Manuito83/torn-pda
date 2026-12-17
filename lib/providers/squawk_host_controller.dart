import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/site_buildings.dart';
import 'package:torn_pda/models/territory_map/site_ground.dart';
import 'package:torn_pda/models/territory_map/city_planes.dart';
import 'package:torn_pda/models/territory_map/city_night.dart';
import 'package:torn_pda/models/territory_map/squawk_usage.dart';
import 'package:torn_pda/models/territory_map/squawk_weather.dart';
import 'package:torn_pda/models/territory_map/parked_rig.dart';
import 'package:torn_pda/providers/squawk_boards_controller.dart';
import 'package:torn_pda/providers/squawk_controller.dart';
import 'package:torn_pda/providers/squawk_scene_loader.dart';
import 'package:torn_pda/providers/friends_provider.dart';
import 'package:torn_pda/providers/territory_map_orientation.dart';
import 'package:torn_pda/utils/territory_map/squawk_weather_feed.dart';

class SquawkHostController extends ChangeNotifier {
  SquawkHostController(this._orientation, {required this.saveBars, required this.progress}) {
    progress.addListener(_progressChanged);
    loader.addListener(notifyListeners);
    _progressChanged();
  }

  final TerritoryMapOrientation _orientation;
  final SquawkController progress;
  final loader = SquawkSceneLoader();
  final _weatherFeed = SquawkWeatherFeed();

  NightLevel Function() night = () => daylight;

  final jokesHeard = <String>{};

  // Returns how to put the bars back
  final VoidCallback Function() saveBars;
  VoidCallback? _restoreBars;

  Weather weather = parseReport(squawkReport(null, DateTime.now()));

  RideEnd parked = padSpot;
  Map<RigKind, RideEnd> spares = const {};
  RigKind sheetRig = RigKind.sparrow;

  List<SiteBuilding> site = const [];
  SiteGroundPlan? ground;
  TaxiRoutes _taxiways = noTaxiRoutes;
  Future<void>? _siteLoad;
  bool sheetOpen = false;

  bool doorSheetOpen = false;
  bool boardsSheetOpen = false;
  bool riding = false;
  Route<void>? ride;
  final _dialogs = <Route<Object?>>{};

  SquawkBoardsController? _boards;
  bool _turnedPhone = false;
  bool _disposed = false;
  bool _lobbyCounted = false;

  bool get disposed => _disposed;
  bool get gameShown => progress.shown && progress.loaded;
  bool get boardsShown => gameShown && progress.boardsShown;
  bool get anySheetOpen => sheetOpen || doorSheetOpen || boardsSheetOpen;
  bool get sceneReady => loader.prep == SquawkPrep.ready && !progress.desk.asking;
  bool get lobbyOpen => progress.lobby == LobbyState.open;
  bool get underWorks => progress.underWorks;
  bool get courseShown => courseInLobby(level: progress.level, lobby: progress.lobby);
  bool get lightOn => !lobbyOpen && night().dark >= 1;
  TaxiRoutes get taxiways => gameShown && !riding ? _taxiways : noTaxiRoutes;

  void nightChanged() => notifyListeners();

  void _progressChanged() {
    if (gameShown) _siteLoad ??= _readSite();
    notifyListeners();
  }

  Future<void> _readSite() async {
    try {
      final world = await loader.loadWorld(), plan = sitePlan(world);
      if (_disposed || plan == null) return;
      site = siteBuildings(plan, padSpot.spot);
      ground = siteGroundPlan(world);
      spares = spareRig(siteGround(world));
      final ways = terminalLaneRoutes(world);
      _taxiways = (inbound: taxiRoutesFrom(ways.inbound), outbound: taxiRoutesFrom(ways.outbound));
      notifyListeners();
    } catch (_) {
      _siteLoad = null;
    }
  }

  bool touchMast() {
    if (underWorks || !noteShown(progress.lobby)) return false;
    progress.step(LobbyStep.tookKey);
    doorSheetOpen = false;
    notifyListeners();
    return true;
  }

  void countLobbySeen() {
    if (_lobbyCounted) return;
    _lobbyCounted = true;
    progress.usage.count(squawkLobbyVisibleFeature);
  }

  bool touchDoor() {
    progress.usage.count(squawkLobbyTapFeature);
    final step = lobbyTapStep(progress.lobby);
    progress.step(step);
    doorSheetOpen = step != LobbyStep.opened;
    // closeSheet notifies too
    if (doorSheetOpen && sheetOpen) {
      closeSheet();
    } else {
      notifyListeners();
    }
    return step == LobbyStep.opened;
  }

  void touchWorks() => progress.usage.count(squawkLobbyTapFeature);

  void touchRig([RigKind kind = RigKind.sparrow]) {
    sheetRig = kind;
    progress.usage.count(squawkRigTapFeature);
    progress.usage.count(squawkRigFeature(SquawkRigCount.tap, kind));
  }

  SquawkBoardsController boardsFor(FriendsProvider friends) =>
      _boards ??= SquawkBoardsController(friends: friends)..addListener(notifyListeners);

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
    if (loader.prep == SquawkPrep.failed) progress.usage.count(squawkLoadFailFeature);
  }

  Future<void> _refreshWeather() async {
    final report = await _weatherFeed.report();
    if (_disposed || riding || report.trim() == weather.raw) return;
    weather = parseReport(report);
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
    parked = end.parked ? end : padSpot;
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
