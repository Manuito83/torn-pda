import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/territory_map/airport_buildings.dart';
import 'package:torn_pda/models/territory_map/city_camera.dart';
import 'package:torn_pda/models/territory_map/city_mesh.dart';
import 'package:torn_pda/models/territory_map/parked_aircraft.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/providers/territory_map_3d_controller.dart';
import 'package:torn_pda/widgets/territory_map/parked_aircraft_art.dart';

class ParkedAircraft3dPainter extends CustomPainter {
  ParkedAircraft3dPainter({required this.host, required this.scene, required this.art})
    : super(repaint: Listenable.merge([host, scene]));

  final FlightHostController host;
  final TerritoryMap3dController scene;
  final ParkedAircraftArt art;
  final _matrix = Float64List(16);

  void _aircraft(Canvas canvas, CityProjection p, Size size) {
    final spot = host.parked.spot;
    if (!p.place(spot.dx, spot.dy, 0)) return;
    if (p.sx < -60 || p.sy < -60 || p.sx > size.width + 60 || p.sy > size.height + 60) return;
    final k = p.k;
    if (markerSize(k) == 0) return;
    final screen = Offset(p.sx, p.sy), unit = markerSize(k) / k;
    if (p.flatten(spot, _matrix)) {
      canvas
        ..save()
        ..transform(_matrix);
      art.aircraft(canvas, spot, aircraftMarkerRadius * unit, host.parked.heading, unit);
      canvas.restore();
    }
    if (aircraftLabelShown(k)) art.label(canvas, screen, aircraftMarkerRadius, 1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (!host.gameShown || host.riding || scene.mesh == null || size.isEmpty) return;
    canvas.clipRect(Offset.zero & size);
    _aircraft(canvas, scene.projection, size);
  }

  @override
  bool shouldRepaint(ParkedAircraft3dPainter old) => old.host != host || old.scene != scene || old.art != art;
}

Object? parkedAircraftHit3d(
  FlightHostController host,
  TerritoryMap3dController scene,
  Offset at,
  BoardsHangar? boards,
) {
  if (!host.gameShown || host.riding || scene.mesh == null) return null;
  final p = scene.projection, parked = host.parked, door = hangarDoorAt, ground = p.groundAt(at);
  var toAircraft = double.infinity, toDoor = double.infinity, inWorks = false, doorShut = false;
  if (p.place(parked.spot.dx, parked.spot.dy, 0) && markerSize(p.k) > 0) {
    toAircraft = (Offset(p.sx, p.sy) - at).distance;
  }
  if (p.place(door.dx, door.dy, 0)) {
    final k = p.k;
    toDoor = (Offset(p.sx, p.sy) - at).distance;
    inWorks = hangarWorksRect(k).inflate(8 / k).contains(ground);
    doorShut = !host.hangarOpen && hangarTouchable(lightOn: host.lightOn, scale: k);
  }
  final hit = parkedTouch(
    parked: parked,
    hangar: host.progress.hangar,
    underWorks: host.underWorks,
    inWorks: inWorks,
    doorShut: doorShut,
    inHangar: airportHangar3(host.airport)?.covers(ground) ?? false,
    toAircraft: toAircraft,
    toDoor: toDoor,
  );
  final cup = boardsCupAt(host.airport, boards);
  if (hit != null || boards == null || cup == null) return hit;
  if (!p.place(cup.dx, cup.dy, 0) || markerSize(p.k) == 0) return null;
  final touched = boardsHangarTouched(
    inside: insideRing(ground.dx, ground.dy, boards.ring),
    toCentre: (Offset(p.sx, p.sy) - at).distance,
  );
  return touched ? boards : null;
}
