import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/airport_buildings.dart';
import 'package:torn_pda/models/territory_map/flight_factions.dart';
import 'package:torn_pda/models/territory_map/parked_aircraft.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/providers/territory_map_controller.dart';
import 'package:torn_pda/widgets/territory_map/aircraft_sheet.dart';
import 'package:torn_pda/widgets/territory_map/city_life_layer.dart';
import 'package:torn_pda/widgets/territory_map/flight_boards_sheet.dart';
import 'package:torn_pda/widgets/territory_map/flight_ride_route.dart';

void planePoked(FlightHostController? host, String joke) {
  if (host == null || !host.gameShown || host.underWorks) return showPlaneJoke(joke);
  final isNew = host.jokesHeard.add(joke);
  if (!isNew || !towerNudgeDue(host.jokesHeard, host.progress.hangar)) return showPlaneJoke(joke);
  showMapToast('Tower: stop poking my traffic. Try Hangar 3');
}

class FlightMapActions {
  FlightMapActions({
    required this.context,
    required this.host,
    required this.map,
    required this.mapImage,
    required this.mapBounds,
    required this.background,
    required this.mapCamera,
    required this.centreMap,
  });

  final BuildContext context;
  final FlightHostController host;
  final TerritoryMapController map;

  final ui.Image? Function() mapImage;
  final ui.Rect Function() mapBounds;
  final Color Function() background;
  final CameraShot Function() mapCamera;
  final CameraShot Function(Offset spot) centreMap;

  bool tapped(Object? hit) {
    switch (hit) {
      case RideEnd():
        host.touchAircraft();
        openAircraft();
      case HangarState():
        map.select(null);
        if (host.touchDoor()) showMapToast('Hangar 3 open: the school is inside');
      case BoardsHangar():
        _openBoards();
      case HangarWorks():
        map.select(null);
        host.touchWorks();
        showMapToast(towerWorksLine);
      case AirportTower():
        map.select(null);
        showMapToast(towerReply(gaveKey: host.touchTower(), underWorks: host.underWorks, hangar: host.progress.hangar));
      default:
        return false;
    }
    return true;
  }

  void openAircraft() {
    map.select(null);
    _prepare(sheet: true);
  }

  void _prepare({required bool sheet}) {
    host.prepareScene(
      mapImage,
      mapBounds(),
      background(),
      () => flightFactions(
        ownership: map.displayOwnership,
        colors: map.colors,
        wars: map.shownWars,
        myFactionId: map.myFactionId,
      ),
      map.state?.factions[map.myFactionId]?.tagImage,
      sheet: sheet,
    );
  }

  void _openBoards() {
    map.select(null);
    _prepare(sheet: false);
    showFlightBoards(context, host, onRace: _raceGhost).whenComplete(host.boardsClosed);
  }

  void _ride({String? lesson, String? race, Uint8List? ghostBytes, String? ghostName}) {
    rideFromMap(
      context,
      host,
      lesson: lesson,
      race: race,
      ghostBytes: ghostBytes,
      ghostName: ghostName,
      background: background(),
      mapCamera: mapCamera,
      centreMap: centreMap,
    );
  }

  void _board([String? lesson]) => _ride(lesson: lesson);

  void _raceGhost(String race, Uint8List ghost, String pilot) => _ride(race: race, ghostBytes: ghost, ghostName: pilot);

  Widget withSheets(Widget view) => ListenableBuilder(
    listenable: host,
    builder: (context, _) => Stack(
      fit: StackFit.expand,
      children: [
        view,
        if (host.sheetOpen)
          AircraftSheet(host: host, onBoard: _board, onLesson: _board, onRetry: openAircraft, onRace: _raceGhost),
        if (host.doorSheetOpen) HangarSheet(host: host),
      ],
    ),
  );
}
