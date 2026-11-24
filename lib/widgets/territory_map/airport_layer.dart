import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/territory_map/airport_buildings.dart';
import 'package:torn_pda/models/territory_map/parked_aircraft.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/widgets/territory_map/airport_art.dart';
import 'package:torn_pda/widgets/territory_map/city_night_layer.dart';
import 'package:torn_pda/widgets/territory_map/map_layer.dart';

class AirportLayer implements MapLayer, Listenable {
  AirportLayer(this._host, this._boards, this._lightTheme);

  final FlightHostController _host;
  final BoardsHangar? Function() _boards;
  final bool Function() _lightTheme;
  final _art = AirportArt();

  bool get _shown => _host.gameShown && !_host.riding;

  @override
  void addListener(VoidCallback listener) => _host.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _host.removeListener(listener);

  double _grow(AirportBuilding building, double scale) =>
      building.kind == AirportKind.tower ? towerGrow(building.blocks.first.halfWidth, scale) : 1;

  @override
  void paint(Canvas canvas, MapViewport viewport) {
    if (!_shown) return;
    final scale = viewport.scale, unit = 1 / scale;
    final cup = boardsCupAt(_host.airport, _boards()), size = markerSize(scale);
    if (cup != null && size > 0 && viewport.visible.inflate(60 * unit).contains(cup)) {
      _art.trophy(canvas, cup, size * unit);
    }
    final seen = <(AirportBuilding, double)>[];
    for (final building in _host.airport) {
      final first = building.blocks.first, reach = first.halfLength + first.halfWidth + 40 + 60 * unit;
      if (viewport.visible.overlaps(Rect.fromCircle(center: building.centre, radius: reach))) {
        seen.add((building, _grow(building, scale)));
      }
    }
    if (seen.isEmpty) return;
    final dark = _host.night().dark, veil = nightVeil(dark, lightTheme: _lightTheme());
    final lit = hangarDoorLit(dark: dark, underWorks: _host.underWorks);
    _art.shadows(canvas, seen);
    for (final (building, grow) in seen) {
      _art.flat(canvas, building, scale, grow, veil, doorLit: lit && building.kind == AirportKind.hangar3);
    }
  }

  @override
  Object? hitTest(Offset mapPoint, double scale) {
    final tower = _shown ? airportTower(_host.airport) : null;
    if (tower == null) return null;
    final foot = tower.blocks.first.halfWidth;
    final touched = towerTouched(
      toTower: (tower.centre - mapPoint).distance * scale,
      foot: foot * towerGrow(foot, scale),
      scale: scale,
    );
    return touched ? const AirportTower() : null;
  }
}
