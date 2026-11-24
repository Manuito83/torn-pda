import 'package:material_ui/material_ui.dart';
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

  void _paintWindow(Canvas canvas, MapViewport viewport) {
    final unit = 1 / viewport.scale;
    if (!viewport.visible.inflate(80 * unit).contains(hangarDoorAt)) return;
    final shut = !_host.hangarOpen;
    if (shut && hangarTouchable(lightOn: _host.lightOn, scale: viewport.scale)) _host.countHangarSeen();
    if (shut && !_host.lightOn) return;
    _art.window(canvas, hangarDoorAt, unit);
  }

  void _paintWorks(Canvas canvas, MapViewport viewport) {
    final unit = 1 / viewport.scale, box = hangarWorksRect(viewport.scale);
    if (!viewport.visible.overlaps(box.inflate(40 * unit))) return;
    _host.countHangarSeen();
    _art.tarp(canvas, box, unit);
    _art.lamps(canvas, [box.topLeft, box.topRight], unit, _host.night().lights);
  }

  void _paintAircraft(Canvas canvas, MapViewport viewport) {
    final at = _host.parked.spot, unit = markerSize(viewport.scale) / viewport.scale;
    if (unit == 0 || !viewport.visible.inflate(60 / viewport.scale).contains(at)) return;
    final radius = aircraftMarkerRadius * unit;
    _art.aircraft(canvas, at, radius, _host.parked.heading, unit);
    if (aircraftLabelShown(viewport.scale)) _art.label(canvas, at, radius, unit);
  }

  @override
  void paint(Canvas canvas, MapViewport viewport) {
    if (!_shown) return;
    if (_host.underWorks) {
      _paintWorks(canvas, viewport);
    } else {
      _paintWindow(canvas, viewport);
    }
    _paintAircraft(canvas, viewport);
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
    final boards = _boards(), cup = boardsCupAt(_host.airport, boards);
    if (hit != null || boards == null || !shown) return hit;
    final touched = boardsHangarTouched(
      inside: insideRing(mapPoint.dx, mapPoint.dy, boards.ring),
      toCentre: ((cup ?? boards.centre) - mapPoint).distance * scale,
    );
    return touched ? boards : null;
  }
}
