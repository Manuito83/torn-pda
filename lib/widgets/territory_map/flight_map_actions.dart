import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/airport_buildings.dart';
import 'package:torn_pda/models/territory_map/city_planes.dart';
import 'package:torn_pda/models/territory_map/flight_factions.dart';
import 'package:torn_pda/models/territory_map/flight_today.dart';
import 'package:torn_pda/models/territory_map/flight_usage.dart';
import 'package:torn_pda/models/territory_map/parked_aircraft.dart';
import 'package:torn_pda/providers/city_life_controller.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/providers/territory_map_controller.dart';
import 'package:torn_pda/widgets/territory_map/aircraft_sheet.dart';
import 'package:torn_pda/widgets/territory_map/boarding_dialog.dart';
import 'package:torn_pda/widgets/territory_map/city_life_layer.dart';
import 'package:torn_pda/widgets/territory_map/flight_boards_sheet.dart';
import 'package:torn_pda/widgets/territory_map/flight_ride_route.dart';
import 'package:torn_pda/widgets/territory_map/school_dialog.dart';

void _planePoked(FlightHostController host, String joke) {
  if (!host.gameShown || host.underWorks) return showPlaneJoke(joke);
  final isNew = host.jokesHeard.add(joke);
  if (!isNew || !towerNudgeDue(host.jokesHeard, host.progress.hangar)) return showPlaneJoke(joke);
  showMapToast('Tower: stop poking my traffic. Try Hangar 3');
}

// True when a plane took the tap
bool planeTapped(CityLifeController life, Plane? plane, FlightMapActions? actions) {
  final spot = plane == null ? null : boardSpotOf(plane), joke = life.tapPlane(plane);
  if (joke == null) return false;
  if (actions == null) {
    showPlaneJoke(joke);
  } else {
    actions._airliner(joke, spot);
  }
  return true;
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
    // No other sheet while one boards
    if (host.progress.desk.asking && (hit is RideEnd || hit is AircraftKind || hit is BoardsHangar)) return true;
    switch (hit) {
      case RideEnd():
        host.touchAircraft();
        openAircraft();
      case AircraftKind():
        host.touchAircraft(hit);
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

  FactionView _factions() => flightFactions(
    ownership: map.displayOwnership,
    colors: map.colors,
    wars: map.shownWars,
    myFactionId: map.myFactionId,
  );

  void _prepare({required bool sheet}) {
    host.prepareScene(
      mapImage,
      mapBounds(),
      background(),
      _factions,
      map.state?.factions[map.myFactionId]?.tagImage,
      sheet: sheet,
    );
  }

  void _openBoards() {
    map.select(null);
    _prepare(sheet: false);
    showFlightBoards(context, host, onRace: _raceGhost).whenComplete(host.boardsClosed);
  }

  // A flying airliner, else just the joke
  Future<void> _airliner(String joke, BoardSpot? spot) async {
    if (host.riding || host.progress.desk.asking) return;
    if (spot == null || !host.schoolShown) return _planePoked(host, joke);
    host.progress.usage.count(flightAirlinerTapFeature);
    final missing = boardMissionsNeeded - scoredMissions(host.progress.book);
    if (missing > 0) {
      return showMapToast('$joke\nBoarding opens in $missing scored flight${missing == 1 ? '' : 's'}');
    }
    map.select(null);
    _prepare(sheet: false);
    final scenario = await showBoarding(context, host, spot.phase).whenComplete(host.boardsClosed);
    if (scenario != null && context.mounted) _ride(board: (spot: spot, scenario: scenario));
  }

  void _ride({
    String? lesson,
    String? race,
    String? contract,
    String? job,
    ({BoardSpot spot, BoardScenario scenario})? board,
    bool daily = false,
    AircraftKind aircraft = AircraftKind.sparrow,
    Uint8List? ghostBytes,
    String? ghostName,
  }) {
    if (host.riding || host.progress.desk.asking) return;
    rideFromMap(
      context,
      host,
      lesson: lesson,
      race: race,
      contract: contract,
      job: job,
      board: board,
      daily: daily,
      aircraft: aircraft,
      today: flightToday(DateTime.now(), _factions().mine),
      ghostBytes: ghostBytes,
      ghostName: ghostName,
      background: background(),
      mapCamera: mapCamera,
      centreMap: centreMap,
    );
  }

  void _board(AircraftKind aircraft) => _ride(aircraft: aircraft);

  void _school(SchoolPick pick) => switch (pick.kind) {
    SchoolFlight.lesson => _ride(lesson: pick.id),
    SchoolFlight.race => _ride(race: pick.id),
    SchoolFlight.contract => _ride(contract: pick.id),
    SchoolFlight.job => _ride(job: pick.id),
    SchoolFlight.daily => _ride(daily: true),
  };

  void _raceGhost(String race, Uint8List ghost, String pilot) => _ride(race: race, ghostBytes: ghost, ghostName: pilot);

  Widget withSheets(Widget view) => ListenableBuilder(
    listenable: host,
    builder: (context, _) => Stack(
      fit: StackFit.expand,
      children: [
        view,
        if (host.sheetOpen)
          AircraftSheet(host: host, onBoard: _board, onSchool: _school, onRetry: openAircraft, onRace: _raceGhost),
        if (host.doorSheetOpen) HangarSheet(host: host),
      ],
    ),
  );
}
