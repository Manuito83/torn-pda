import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/territory_map/site_buildings.dart';
import 'package:torn_pda/models/territory_map/parked_rig.dart';
import 'package:torn_pda/providers/squawk_host_controller.dart';
import 'package:torn_pda/widgets/territory_map/site_art.dart';
import 'package:torn_pda/widgets/territory_map/city_night_layer.dart';
import 'package:torn_pda/widgets/territory_map/map_layer.dart';

class SiteLayer implements MapLayer, Listenable {
  SiteLayer(this._host, this._boards, this._lightTheme);

  final SquawkHostController _host;
  final BoardsLobby? Function() _boards;
  final bool Function() _lightTheme;
  final _art = SiteArt();

  bool get _shown => _host.gameShown && !_host.riding;

  @override
  void addListener(VoidCallback listener) => _host.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _host.removeListener(listener);

  double _grow(SiteBuilding building, double scale) =>
      building.kind == SiteKind.mast ? mastGrow(building.blocks.first.halfWidth, scale) : 1;

  @override
  void paint(Canvas canvas, MapViewport viewport) {
    if (!_shown) return;
    final scale = viewport.scale, unit = 1 / scale;
    final cup = boardsCupAt(_host.site, _boards()), size = markerSize(scale);
    if (cup != null && size > 0 && viewport.visible.inflate(60 * unit).contains(cup)) {
      _art.trophy(canvas, cup, size * unit);
    }
    final seen = <(SiteBuilding, double)>[];
    for (final building in _host.site) {
      final first = building.blocks.first, reach = first.halfLength + first.halfWidth + 40 + 60 * unit;
      if (viewport.visible.overlaps(Rect.fromCircle(center: building.centre, radius: reach))) {
        seen.add((building, _grow(building, scale)));
      }
    }
    if (seen.isEmpty) return;
    final dark = _host.night().dark, veil = nightVeil(dark, lightTheme: _lightTheme());
    final lit = lobbyDoorLit(dark: dark, underWorks: _host.underWorks);
    _art.shadows(canvas, seen);
    for (final (building, grow) in seen) {
      _art.flat(canvas, building, scale, grow, veil, doorLit: lit && building.kind == SiteKind.lobby3);
    }
  }

  @override
  Object? hitTest(Offset mapPoint, double scale) {
    final mast = _shown ? siteMast(_host.site) : null;
    if (mast == null) return null;
    final foot = mast.blocks.first.halfWidth;
    final touched = mastTouched(
      toMast: (mast.centre - mapPoint).distance * scale,
      foot: foot * mastGrow(foot, scale),
      scale: scale,
    );
    return touched ? const SiteMast() : null;
  }
}
