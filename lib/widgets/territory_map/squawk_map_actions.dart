import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/site_buildings.dart';
import 'package:torn_pda/models/territory_map/city_planes.dart';
import 'package:torn_pda/models/territory_map/squawk_factions.dart';
import 'package:torn_pda/models/territory_map/squawk_today.dart';
import 'package:torn_pda/models/territory_map/squawk_usage.dart';
import 'package:torn_pda/models/territory_map/parked_rig.dart';
import 'package:torn_pda/providers/city_life_controller.dart';
import 'package:torn_pda/providers/squawk_host_controller.dart';
import 'package:torn_pda/providers/territory_map_controller.dart';
import 'package:torn_pda/widgets/territory_map/rig_sheet.dart';
import 'package:torn_pda/widgets/territory_map/boarding_dialog.dart';
import 'package:torn_pda/widgets/territory_map/city_life_layer.dart';
import 'package:torn_pda/widgets/territory_map/squawk_boards_sheet.dart';
import 'package:torn_pda/widgets/territory_map/squawk_ride_route.dart';
import 'package:torn_pda/widgets/territory_map/course_dialog.dart';

void _planePoked(SquawkHostController host, String joke) {
  if (!host.gameShown || host.underWorks) return showPlaneJoke(joke);
  final isNew = host.jokesHeard.add(joke);
  if (!isNew || !mastNudgeDue(host.jokesHeard, host.progress.lobby)) return showPlaneJoke(joke);
  showMapToast('Tower: stop poking my traffic. Try Hangar 3');
}

// True when a plane took the tap
bool planeTapped(CityLifeController life, Plane? plane, SquawkMapActions? actions) {
  final spot = plane == null ? null : boardSpotOf(plane), joke = life.tapPlane(plane);
  if (joke == null) return false;
  if (actions == null) {
    showPlaneJoke(joke);
  } else {
    actions._liner(joke, spot);
  }
  return true;
}

class SquawkMapActions {
  SquawkMapActions({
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
  final SquawkHostController host;
  final TerritoryMapController map;

  final ui.Image? Function() mapImage;
  final ui.Rect Function() mapBounds;
  final Color Function() background;
  final CameraShot Function() mapCamera;
  final CameraShot Function(Offset spot) centreMap;

  bool tapped(Object? hit) {
    // No other sheet while one boards
    if (host.progress.desk.asking && (hit is RideEnd || hit is RigKind || hit is BoardsLobby)) return true;
    switch (hit) {
      case RideEnd():
        host.touchRig();
        openRig();
      case RigKind():
        host.touchRig(hit);
        openRig();
      case LobbyState():
        map.select(null);
        if (host.touchDoor()) showMapToast('Hangar 3 open: the school is inside');
      case BoardsLobby():
        _openBoards();
      case LobbyWorks():
        map.select(null);
        host.touchWorks();
        showMapToast(mastWorksLine);
      case SiteMast():
        map.select(null);
        showMapToast(mastReply(gaveKey: host.touchMast(), underWorks: host.underWorks, lobby: host.progress.lobby));
      default:
        return false;
    }
    return true;
  }

  void openRig() {
    map.select(null);
    _prepare(sheet: true);
  }

  FactionView _factions() => squawkFactions(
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
    showSquawkBoards(context, host, onRace: _raceReplay).whenComplete(host.boardsClosed);
  }

  // A flying liner, else just the joke
  Future<void> _liner(String joke, BoardSpot? spot) async {
    if (host.riding || host.progress.desk.asking) return;
    if (spot == null || !host.courseShown) return _planePoked(host, joke);
    host.progress.usage.count(squawkLinerTapFeature);
    if (!boardOpen(host.progress.book)) {
      final missing = boardMissionsNeeded - scoredMissions(host.progress.book);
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
    RigKind rig = RigKind.sparrow,
    Uint8List? replayBytes,
    String? replayName,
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
      rig: rig,
      today: squawkToday(DateTime.now(), _factions().mine),
      replayBytes: replayBytes,
      replayName: replayName,
      background: background(),
      mapCamera: mapCamera,
      centreMap: centreMap,
    );
  }

  void _board(RigKind rig) => _ride(rig: rig);

  void _course(CoursePick pick) => switch (pick.kind) {
    CourseRun.lesson => _ride(lesson: pick.id),
    CourseRun.race => _ride(race: pick.id),
    CourseRun.contract => _ride(contract: pick.id),
    CourseRun.job => _ride(job: pick.id),
    CourseRun.daily => _ride(daily: true),
  };

  void _raceReplay(String race, Uint8List replay, String racer) =>
      _ride(race: race, replayBytes: replay, replayName: racer);

  Widget withSheets(Widget view) => ListenableBuilder(
    listenable: host,
    builder: (context, _) => Stack(
      fit: StackFit.expand,
      children: [
        view,
        if (host.sheetOpen)
          RigSheet(host: host, onBoard: _board, onCourse: _course, onRetry: openRig, onRace: _raceReplay),
        if (host.doorSheetOpen) LobbySheet(host: host),
      ],
    ),
  );
}
