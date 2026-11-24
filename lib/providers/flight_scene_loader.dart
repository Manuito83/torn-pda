import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/utils/territory_map/flight_images.dart';

const _worldAsset = 'packages/torn_flight/assets/world/flight-world-v1.bin';
const _loadTimeout = Duration(seconds: 25);
const _keepScene = Duration(seconds: 30);
const _emblemTimeout = Duration(seconds: 5);

MapOverlay _tintOf((World, FactionView) args) => roofTint(args.$1, args.$2);

enum FlightPrep { idle, loading, ready, failed }

class FlightSceneLoader extends ChangeNotifier {
  World? _world;
  Future<World>? _worldLoad;
  FlightScene? _scene;
  MapOverlay? decal;
  MapOverlay? tint;
  FlightPrep prep = FlightPrep.idle;
  ({String tag, FactionEmblem emblem})? _emblem;
  int _run = 0;
  Timer? _drop;
  bool _closed = false;

  World? get world => _world;

  Future<World> loadWorld() => _worldLoad ??= _readWorld();

  Future<World> _readWorld() async {
    try {
      final world = await compute(readWorld, (await rootBundle.load(_worldAsset)).buffer.asUint8List());
      _world = world;
      return world;
    } catch (_) {
      _worldLoad = null;
      rethrow;
    }
  }

  FlightScene? get scene => prep == FlightPrep.ready ? _scene : null;
  bool get needsLoad => prep == FlightPrep.idle || prep == FlightPrep.failed;

  void keep() => _drop?.cancel();

  Future<void> prepare(
    ui.Image? mapImage,
    ui.Rect mapBounds,
    ui.Color background,
    FactionView factions,
    String? tagImage,
  ) async {
    if (_closed) return mapImage?.dispose();
    final run = ++_run;
    prep = FlightPrep.loading;
    notifyListeners();
    final scene = FlightScene();
    final timeout = Timer(_loadTimeout, () {
      if (run != _run || _closed) return;
      debugPrint('flight: scene timed out');
      _run++;
      prep = FlightPrep.failed;
      notifyListeners();
    });
    final emblemLoad = factions.mine.isEmpty ? Future<FactionEmblem?>.value() : _emblemOnTime(tagImage);
    try {
      await loadWorld();
      final loaded = await Future.wait([
        if (mapImage != null) mapDecal(mapImage, mapBounds, background) else Future<MapOverlay?>.value(),
        factions.colors.isEmpty ? Future<MapOverlay?>.value() : compute(_tintOf, (_world!, factions)),
        scene.load(_world!, hangar: hangarSpot).then((_) => null),
      ]);
      final emblem = await emblemLoad;
      if (_closed || run != _run) return scene.dispose();
      decal = loaded[0];
      tint = loaded[1];
      _scene = scene
        ..setMapOverlay(decal)
        ..setFactionView(
          FactionView(colors: factions.colors, mine: factions.mine, atWar: factions.atWar, emblem: emblem),
        )
        ..setConflicts(conflictSites(_world!, factions.atWar));
      prep = FlightPrep.ready;
    } catch (e) {
      debugPrint('flight: scene failed: $e');
      scene.dispose();
      if (_closed || run != _run) return;
      prep = FlightPrep.failed;
    } finally {
      timeout.cancel();
      mapImage?.dispose();
    }
    notifyListeners();
  }

  Future<FactionEmblem?> _emblemOnTime(String? tagImage) async {
    final kept = _emblem;
    if (kept != null && kept.tag == tagImage) return kept.emblem;
    try {
      final emblem = await downloadEmblem(tagImage).timeout(_emblemTimeout);
      if (emblem != null && tagImage != null) _emblem = (tag: tagImage, emblem: emblem);
      return emblem;
    } catch (e) {
      debugPrint('flight: emblem skipped: $e');
      return null;
    }
  }

  void dropLater() {
    if (_closed) return;
    _drop?.cancel();
    _drop = Timer(_keepScene, () {
      _run++;
      _scene?.dispose();
      _scene = null;
      decal = null;
      tint = null;
      if (prep != FlightPrep.failed) prep = FlightPrep.idle;
      notifyListeners();
    });
  }

  FlightScene? release() {
    _closed = true;
    _drop?.cancel();
    _run++;
    final scene = _scene;
    _scene = null;
    return scene;
  }

  @override
  void dispose() {
    release()?.dispose();
    super.dispose();
  }
}
