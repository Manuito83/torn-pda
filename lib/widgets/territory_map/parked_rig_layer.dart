import 'package:material_ui/material_ui.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/site_buildings.dart';
import 'package:torn_pda/models/territory_map/city_mesh.dart';
import 'package:torn_pda/models/territory_map/parked_rig.dart';
import 'package:torn_pda/providers/squawk_host_controller.dart';
import 'package:torn_pda/widgets/territory_map/map_layer.dart';
import 'package:torn_pda/widgets/territory_map/parked_rig_art.dart';

class ParkedRigLayer implements MapLayer, Listenable {
  ParkedRigLayer(this._host, this._boards);

  final SquawkHostController _host;
  final BoardsLobby? Function() _boards;
  final _art = ParkedRigArt();

  bool get _shown => _host.gameShown && !_host.riding;

  @override
  void addListener(VoidCallback listener) => _host.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _host.removeListener(listener);

  void dispose() => _art.dispose();

  void _countDoorSeen(MapViewport viewport) {
    if (!viewport.visible.inflate(80 / viewport.scale).contains(lobbyDoorAt)) return;
    if (!_host.lobbyOpen && lobbyTouchable(lightOn: _host.lightOn, scale: viewport.scale)) _host.countLobbySeen();
  }

  void _paintWorks(Canvas canvas, MapViewport viewport) {
    final unit = 1 / viewport.scale, box = lobbyWorksRect(viewport.scale);
    if (!viewport.visible.overlaps(box.inflate(40 * unit))) return;
    _host.countLobbySeen();
    _art.tarp(canvas, box, unit);
    _art.lamps(canvas, [box.topLeft, box.topRight], unit, _host.night().lights);
  }

  void _paintRig(Canvas canvas, MapViewport viewport, RigKind kind, RideEnd parked) {
    final at = parked.spot, unit = markerSize(viewport.scale) / viewport.scale;
    if (unit == 0 || !viewport.visible.inflate(60 / viewport.scale).contains(at)) return;
    final radius = rigMarkerRadius * unit, locked = !rigOpen(kind, _host.progress.book);
    _art.rig(canvas, at, radius, parked.heading, unit, kind: kind, locked: locked);
    if (rigLabelShown(viewport.scale)) _art.label(canvas, at, radius, unit, kind);
  }

  @override
  void paint(Canvas canvas, MapViewport viewport) {
    if (!_shown) return;
    if (_host.underWorks) {
      _paintWorks(canvas, viewport);
    } else {
      _countDoorSeen(viewport);
    }
    for (final MapEntry(:key, :value) in _host.spares.entries) {
      _paintRig(canvas, viewport, key, value);
    }
    _paintRig(canvas, viewport, RigKind.sparrow, _host.parked);
  }

  @override
  Object? hitTest(Offset mapPoint, double scale) {
    if (!_shown) return null;
    final parked = _host.parked, shown = markerSize(scale) > 0;
    final hit = parkedTouch(
      parked: parked,
      lobby: _host.progress.lobby,
      underWorks: _host.underWorks,
      inWorks: lobbyWorksRect(scale).inflate(8 / scale).contains(mapPoint),
      doorShut: !_host.lobbyOpen && lobbyTouchable(lightOn: _host.lightOn, scale: scale),
      inLobby: siteLobby3(_host.site)?.covers(mapPoint) ?? false,
      toRig: shown ? (parked.spot - mapPoint).distance * scale : double.infinity,
      toDoor: (lobbyDoorAt - mapPoint).distance * scale,
    );
    final spare = hit != null || !shown
        ? null
        : spareTouched({
            for (final MapEntry(:key, :value) in _host.spares.entries) key: (value.spot - mapPoint).distance * scale,
          });
    final boards = _boards(), cup = boardsCupAt(_host.site, boards);
    if (hit != null || spare != null || boards == null || !shown) return hit ?? spare;
    final touched = boardsLobbyTouched(
      inside: insideRing(mapPoint.dx, mapPoint.dy, boards.ring),
      toCentre: ((cup ?? boards.centre) - mapPoint).distance * scale,
    );
    return touched ? boards : null;
  }
}
