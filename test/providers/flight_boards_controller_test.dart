import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/flight_board_filters.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_boards.dart';
import 'package:torn_pda/models/territory_map/flight_ghost.dart';
import 'package:torn_pda/providers/flight_boards_controller.dart';

import '../models/territory_map/flight_boards_samples.dart';

void main() {
  late Map<String, Uint8List?> files;
  late List<String> asked;
  late FlightBoardsController controller;
  late Future<({Uint8List? bytes, String etag})?> Function(String path, String etag) answer;

  setUp(() {
    files = {};
    asked = [];
    answer = (path, etag) async {
      asked.add('$path|$etag');
      final bytes = files[path];
      return bytes == null ? null : (bytes: bytes, etag: 'v1');
    };
    controller = FlightBoardsController(
      download: (path, etag) => answer(path, etag),
      readFriendIds: () => {300},
      readPlayerId: () => 100,
      readFactionId: () => 7,
      deadline: const Duration(milliseconds: 300),
    );
  });

  tearDown(() => controller.dispose());

  test('a published file loads', () async {
    files[flightPilotsPath] = pilotsSample();
    final states = <BoardState>[];
    controller.addListener(() => states.add(controller.pilots.state));
    await controller.loadPilots();
    expect(states, [BoardState.loading, BoardState.ready]);
    expect(controller.pilotRows(PointsPeriod.allTime).map((p) => p.id), [200, 300, 100, 400]);
    expect(controller.pilotRows(PointsPeriod.last30).map((p) => p.id), [100, 200, 300, 400]);
    expect(controller.pilotStanding(PointsPeriod.last30).place, 1);
  });

  test('loadPilots notifies after the current turn', () async {
    files[flightPilotsPath] = pilotsSample();
    var calls = 0;
    controller.addListener(() => calls++);
    final pending = controller.loadPilots();
    expect(calls, 0);
    await pending;
    expect(calls, 2);
  });

  test('dispose stops notifications', () async {
    files[flightPilotsPath] = pilotsSample();
    final early = FlightBoardsController(download: (path, etag) => answer(path, etag));
    var earlyCalls = 0;
    early.addListener(() => earlyCalls++);
    final earlyLoad = early.loadPilots();
    early.dispose();
    await earlyLoad;
    expect(earlyCalls, 0);

    final gate = Completer<({Uint8List? bytes, String etag})?>();
    final mid = FlightBoardsController(download: (_, _) => gate.future);
    var midCalls = 0;
    mid.addListener(() => midCalls++);
    final midLoad = mid.loadPilots();
    await Future<void>.delayed(Duration.zero);
    expect(midCalls, 1);
    mid.dispose();
    gate.complete((bytes: pilotsSample(), etag: 'v1'));
    await midLoad;
    expect(midCalls, 1);
  });

  test('a missing file stays empty', () async {
    await controller.loadPilots();
    expect(controller.pilots.state, BoardState.empty);
    expect(controller.pilots.error, BoardError.missing);
    expect(controller.pilotRows(PointsPeriod.allTime), isEmpty);
    expect(controller.pilotStanding(PointsPeriod.allTime).kind, StandingKind.none);
  });

  test('a broken file does not block the others', () async {
    files[flightPilotsPath] = Uint8List.fromList([1, 2, 3]);
    files[flightStatsPath] = statsSample();
    await controller.loadPilots();
    await controller.loadStats();
    expect(controller.pilots.state, BoardState.empty);
    expect(controller.pilots.error, BoardError.failed);
    expect(controller.stats.state, BoardState.ready);
    expect(controller.currentEra('rings_skyline'), 3);
  });

  test('a silent download gives up at the deadline', () async {
    answer = (path, etag) => Completer<({Uint8List? bytes, String etag})?>().future;
    await controller.loadPilots();
    expect(controller.pilots.state, BoardState.empty);
    expect(controller.pilots.error, BoardError.failed);
  });

  test('a failed refresh keeps the data and the etag', () async {
    files[flightPilotsPath] = pilotsSample();
    await controller.loadPilots();
    answer = (path, etag) async {
      asked.add('$path|$etag');
      throw Exception('offline');
    };
    await controller.loadPilots();
    expect(controller.pilots.state, BoardState.ready);
    expect(controller.pilots.error, BoardError.failed);
    expect(controller.pilots.data?.pilots, hasLength(4));
    expect(asked.last, '$flightPilotsPath|v1');
  });

  test('a 404 on refresh forgets the etag', () async {
    files[flightPilotsPath] = pilotsSample();
    await controller.loadPilots();
    files.remove(flightPilotsPath);
    await controller.loadPilots();
    expect(controller.pilots.error, BoardError.missing);
    files[flightPilotsPath] = pilotsSample();
    await controller.loadPilots();
    expect(asked.last, '$flightPilotsPath|');
    expect(controller.pilots.state, BoardState.ready);
  });

  test('reloading the pilots refreshes the cached order', () async {
    files[flightPilotsPath] = pilotsSample();
    await controller.loadPilots();
    expect(controller.pilotRows(PointsPeriod.allTime).first.id, 200);
    files[flightPilotsPath] = gz({
      'pilots': [pilot(500, 'Zoe', 0, '', 1, 1), pilot(200, 'Ana', 7, 'MOON', 2, 2)],
    });
    await controller.loadPilots();
    expect(controller.pilotRows(PointsPeriod.allTime).map((p) => p.id), [500, 200]);
  });

  test('a 304 keeps what is held', () async {
    files[flightPilotsPath] = pilotsSample();
    await controller.loadPilots();
    answer = (path, etag) async => (bytes: null, etag: etag);
    await controller.loadPilots();
    expect(controller.pilots.state, BoardState.ready);
    expect(controller.pilots.error, isNull);
    expect(controller.pilots.data?.pilots, hasLength(4));
  });

  test('race boards load by era', () async {
    files[flightRacePath('rings_skyline', 3)] = raceSample(capped: true);
    await controller.loadRace('rings_skyline', 3);
    expect(controller.raceRows('rings_skyline', 3).length, 3);
    expect(controller.raceStanding('rings_skyline', 3, hasLap: true).kind, StandingKind.outsideTop);
    expect(controller.raceStanding('rings_skyline', 3).kind, StandingKind.unknown);
    expect(controller.race('rings_skyline', 2).state, BoardState.idle);
  });

  test('factions: mine and the default rival', () async {
    files[flightFactionsPath] = factionsSample();
    await controller.loadFactions();
    expect(controller.myFaction?.id, 7);
    expect(controller.defaultRival?.id, 3);
    expect(controller.factionRows(FactionSort.points).map((f) => f.id), [3, 7, 11]);
  });

  group('ghost download', () {
    const path = 'flight/ghosts/rings_skyline/p3/200.bin';

    test('a published lap comes back as bytes', () async {
      files[path] = Uint8List.fromList([1, 2, 3]);
      final ghost = await controller.loadGhost('rings_skyline', 3, 200);
      expect(ghost.bytes, [1, 2, 3]);
      expect(ghost.problem, isNull);
      expect(asked, ['$path|']);
    });

    test('a 404 or a file over the limit is not available', () async {
      expect((await controller.loadGhost('rings_skyline', 3, 200)).problem, GhostProblem.missing);
      files[path] = Uint8List(maxRecordingBytes + 1);
      final big = await controller.loadGhost('rings_skyline', 3, 200);
      expect(big.problem, GhostProblem.missing);
      expect(big.bytes, isNull);
    });

    test('an error or a slow answer is a failure to retry', () async {
      answer = (path, etag) async => throw Exception('offline');
      expect((await controller.loadGhost('rings_skyline', 3, 200)).problem, GhostProblem.failed);
      answer = (path, etag) => Completer<({Uint8List? bytes, String etag})?>().future;
      expect((await controller.loadGhost('rings_skyline', 3, 200)).problem, GhostProblem.failed);
    });
  });
}
