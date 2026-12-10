import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/site_buildings.dart';
import 'package:torn_pda/models/territory_map/city_camera.dart';
import 'package:torn_pda/models/territory_map/city_mesh.dart';
import 'package:torn_pda/models/territory_map/parked_rig.dart';
import 'package:torn_pda/providers/squawk_host_controller.dart';
import 'package:torn_pda/providers/territory_map_3d_controller.dart';
import 'package:torn_pda/widgets/territory_map/parked_rig_art.dart';

class ParkedRig3dPainter extends CustomPainter {
  ParkedRig3dPainter({required this.host, required this.scene, required this.art})
    : super(repaint: Listenable.merge([host, scene]));

  final SquawkHostController host;
  final TerritoryMap3dController scene;
  final ParkedRigArt art;
  final _matrix = Float64List(16);

  void _rig(Canvas canvas, CityProjection p, Size size, RigKind kind, RideEnd parked) {
    final spot = parked.spot;
    if (!p.place(spot.dx, spot.dy, 0)) return;
    if (p.sx < -60 || p.sy < -60 || p.sx > size.width + 60 || p.sy > size.height + 60) return;
    final k = p.k;
    if (markerSize(k) == 0) return;
    final screen = Offset(p.sx, p.sy), unit = markerSize(k) / k;
    if (p.flatten(spot, _matrix)) {
      canvas
        ..save()
        ..transform(_matrix);
      final locked = !rigOpen(kind, host.progress.book);
      art.rig(canvas, spot, rigMarkerRadius * unit, parked.heading, unit, kind: kind, locked: locked);
      canvas.restore();
    }
    if (rigLabelShown(k)) art.label(canvas, screen, rigMarkerRadius, 1, kind);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (!host.gameShown || host.riding || scene.mesh == null || size.isEmpty) return;
    canvas.clipRect(Offset.zero & size);
    for (final MapEntry(:key, :value) in host.spares.entries) {
      _rig(canvas, scene.projection, size, key, value);
    }
    _rig(canvas, scene.projection, size, RigKind.sparrow, host.parked);
  }

  @override
  bool shouldRepaint(ParkedRig3dPainter old) => old.host != host || old.scene != scene || old.art != art;
}

Object? parkedRigHit3d(SquawkHostController host, TerritoryMap3dController scene, Offset at, BoardsLobby? boards) {
  if (!host.gameShown || host.riding || scene.mesh == null) return null;
  final p = scene.projection, parked = host.parked, door = lobbyDoorAt, ground = p.groundAt(at);
  var toRig = double.infinity, toDoor = double.infinity, inWorks = false, doorShut = false;
  if (p.place(parked.spot.dx, parked.spot.dy, 0) && markerSize(p.k) > 0) {
    toRig = (Offset(p.sx, p.sy) - at).distance;
  }
  if (p.place(door.dx, door.dy, 0)) {
    final k = p.k;
    toDoor = (Offset(p.sx, p.sy) - at).distance;
    inWorks = lobbyWorksRect(k).inflate(8 / k).contains(ground);
    doorShut = !host.lobbyOpen && lobbyTouchable(lightOn: host.lightOn, scale: k);
  }
  final hit = parkedTouch(
    parked: parked,
    lobby: host.progress.lobby,
    underWorks: host.underWorks,
    inWorks: inWorks,
    doorShut: doorShut,
    inLobby: siteLobby3(host.site)?.covers(ground) ?? false,
    toRig: toRig,
    toDoor: toDoor,
  );
  final spare = hit != null
      ? null
      : spareTouched({
          for (final MapEntry(:key, :value) in host.spares.entries)
            if (p.place(value.spot.dx, value.spot.dy, 0) && markerSize(p.k) > 0)
              key: (Offset(p.sx, p.sy) - at).distance,
        });
  final cup = boardsCupAt(host.site, boards);
  if (hit != null || spare != null || boards == null || cup == null) return hit ?? spare;
  if (!p.place(cup.dx, cup.dy, 0) || markerSize(p.k) == 0) return null;
  final touched = boardsLobbyTouched(
    inside: insideRing(ground.dx, ground.dy, boards.ring),
    toCentre: (Offset(p.sx, p.sy) - at).distance,
  );
  return touched ? boards : null;
}
