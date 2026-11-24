import 'package:material_ui/material_ui.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/airport_buildings.dart';
import 'package:torn_pda/models/territory_map/city_mesh.dart';
import 'package:torn_pda/models/territory_map/parked_aircraft.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/widgets/territory_map/map_layer.dart';
import 'package:torn_pda/widgets/territory_map/parked_aircraft_art.dart';

class ParkedAircraftLayer implements MapLayer, Listenable {
  ParkedAircraftLayer(this._host, this._boards);

  final FlightHostController _host;
  final BoardsHangar? Function() _boards;
  final _art = ParkedAircraftArt();

  bool get _shown => _host.gameShown && !_host.riding;

  @override
  void addListener(VoidCallback listener) => _host.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _host.removeListener(listener);

  void dispose() => _art.dispose();

  void _countDoorSeen(MapViewport viewport) {
    if (!viewport.visible.inflate(80 / viewport.scale).contains(hangarDoorAt)) return;
    if (!_host.hangarOpen && hangarTouchable(lightOn: _host.lightOn, scale: viewport.scale)) _host.countHangarSeen();
  }

  void _paintWorks(Canvas canvas, MapViewport viewport) {
    final unit = 1 / viewport.scale, box = hangarWorksRect(viewport.scale);
    if (!viewport.visible.overlaps(box.inflate(40 * unit))) return;
    _host.countHangarSeen();
    _art.tarp(canvas, box, unit);
    _art.lamps(canvas, [box.topLeft, box.topRight], unit, _host.night().lights);
  }

  void _paintAircraft(Canvas canvas, MapViewport viewport, AircraftKind kind, RideEnd parked) {
    final at = parked.spot, unit = markerSize(viewport.scale) / viewport.scale;
    if (unit == 0 || !viewport.visible.inflate(60 / viewport.scale).contains(at)) return;
    final radius = aircraftMarkerRadius * unit, locked = !aircraftOpen(kind, _host.progress.book);
    _art.aircraft(canvas, at, radius, parked.heading, unit, kind: kind, locked: locked);
    if (aircraftLabelShown(viewport.scale)) _art.label(canvas, at, radius, unit, kind);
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
      _paintAircraft(canvas, viewport, key, value);
    }
    _paintAircraft(canvas, viewport, AircraftKind.sparrow, _host.parked);
  }

  @override
  Object? hitTest(Offset mapPoint, double scale) {
    if (!_shown) return null;
    final parked = _host.parked, shown = markerSize(scale) > 0;
    final hit = parkedTouch(
      parked: parked,
      hangar: _host.progress.hangar,
      underWorks: _host.underWorks,
      inWorks: hangarWorksRect(scale).inflate(8 / scale).contains(mapPoint),
      doorShut: !_host.hangarOpen && hangarTouchable(lightOn: _host.lightOn, scale: scale),
      inHangar: airportHangar3(_host.airport)?.covers(mapPoint) ?? false,
      toAircraft: shown ? (parked.spot - mapPoint).distance * scale : double.infinity,
      toDoor: (hangarDoorAt - mapPoint).distance * scale,
    );
    final spare = hit != null || !shown
        ? null
        : spareTouched({
            for (final MapEntry(:key, :value) in _host.spares.entries) key: (value.spot - mapPoint).distance * scale,
          });
    final boards = _boards(), cup = boardsCupAt(_host.airport, boards);
    if (hit != null || spare != null || boards == null || !shown) return hit ?? spare;
    final touched = boardsHangarTouched(
      inside: insideRing(mapPoint.dx, mapPoint.dy, boards.ring),
      toCentre: ((cup ?? boards.centre) - mapPoint).distance * scale,
    );
    return touched ? boards : null;
  }
}
