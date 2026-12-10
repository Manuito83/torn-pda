import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/utils/territory_map/squawk_images.dart';

const _worldAsset = 'packages/squawk/assets/world/city-v1.bin';
const _loadTimeout = Duration(seconds: 25);
const _keepScene = Duration(seconds: 30);
const _emblemTimeout = Duration(seconds: 5);

MapOverlay _tintOf((World, FactionView) args) => roofTint(args.$1, args.$2);

enum SquawkPrep { idle, loading, ready, failed }

class SquawkSceneLoader extends ChangeNotifier {
  World? _world;
  Future<World>? _worldLoad;
  SquawkScene? _scene;
  MapOverlay? decal;
  MapOverlay? tint;
  SquawkPrep prep = SquawkPrep.idle;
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

  SquawkScene? get scene => prep == SquawkPrep.ready ? _scene : null;
  bool get needsLoad => prep == SquawkPrep.idle || prep == SquawkPrep.failed;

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
    prep = SquawkPrep.loading;
    notifyListeners();
    final scene = SquawkScene();
    final timeout = Timer(_loadTimeout, () {
      if (run != _run || _closed) return;
      debugPrint('squawk: scene timed out');
      _run++;
      prep = SquawkPrep.failed;
      notifyListeners();
    });
    final emblemLoad = factions.mine.isEmpty ? Future<FactionEmblem?>.value() : _emblemOnTime(tagImage);
    try {
      await loadWorld();
      final loaded = await Future.wait([
        if (mapImage != null) mapDecal(mapImage, mapBounds, background) else Future<MapOverlay?>.value(),
        factions.colors.isEmpty ? Future<MapOverlay?>.value() : compute(_tintOf, (_world!, factions)),
        scene.load(_world!, padEnd: padSpot).then((_) => null),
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
      prep = SquawkPrep.ready;
    } catch (e) {
      debugPrint('squawk: scene failed: $e');
      scene.dispose();
      if (_closed || run != _run) return;
      prep = SquawkPrep.failed;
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
      debugPrint('squawk: emblem skipped: $e');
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
      if (prep != SquawkPrep.failed) prep = SquawkPrep.idle;
      notifyListeners();
    });
  }

  SquawkScene? release() {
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
