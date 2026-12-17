import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/squawk_board_filters.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/squawk_boards.dart';
import 'package:torn_pda/models/territory_map/squawk_replay.dart';
import 'package:torn_pda/providers/squawk_boards_controller.dart';

import '../models/territory_map/squawk_boards_samples.dart';

void main() {
  late Map<String, Uint8List?> files;
  late List<String> asked;
  late SquawkBoardsController controller;
  late Future<({Uint8List? bytes, String etag})?> Function(String path, String etag) answer;

  setUp(() {
    files = {};
    asked = [];
    answer = (path, etag) async {
      asked.add('$path|$etag');
      final bytes = files[path];
      return bytes == null ? null : (bytes: bytes, etag: 'v1');
    };
    controller = SquawkBoardsController(
      download: (path, etag) => answer(path, etag),
      readFriendIds: () => {300},
      readPlayerId: () => 100,
      readFactionId: () => 7,
      deadline: const Duration(milliseconds: 300),
    );
  });

  tearDown(() => controller.dispose());

  test('a published file loads', () async {
    files[squawkRacersPath] = racersSample();
    final states = <BoardState>[];
    controller.addListener(() => states.add(controller.racers.state));
    await controller.loadRacers();
    expect(states, [BoardState.loading, BoardState.ready]);
    expect(controller.racerRows(PointsPeriod.allTime).map((p) => p.id), [200, 300, 100, 400]);
    expect(controller.racerRows(PointsPeriod.last30).map((p) => p.id), [100, 200, 300, 400]);
    expect(controller.racerStanding(PointsPeriod.last30).place, 1);
  });

  test('loadRacers notifies after the current turn', () async {
    files[squawkRacersPath] = racersSample();
    var calls = 0;
    controller.addListener(() => calls++);
    final pending = controller.loadRacers();
    expect(calls, 0);
    await pending;
    expect(calls, 2);
  });

  test('dispose stops notifications', () async {
    files[squawkRacersPath] = racersSample();
    final early = SquawkBoardsController(download: (path, etag) => answer(path, etag));
    var earlyCalls = 0;
    early.addListener(() => earlyCalls++);
    final earlyLoad = early.loadRacers();
    early.dispose();
    await earlyLoad;
    expect(earlyCalls, 0);

    final gate = Completer<({Uint8List? bytes, String etag})?>();
    final mid = SquawkBoardsController(download: (_, _) => gate.future);
    var midCalls = 0;
    mid.addListener(() => midCalls++);
    final midLoad = mid.loadRacers();
    await Future<void>.delayed(Duration.zero);
    expect(midCalls, 1);
    mid.dispose();
    gate.complete((bytes: racersSample(), etag: 'v1'));
    await midLoad;
    expect(midCalls, 1);
  });

  test('a missing file stays empty', () async {
    await controller.loadRacers();
    expect(controller.racers.state, BoardState.empty);
    expect(controller.racers.error, BoardError.missing);
    expect(controller.racerRows(PointsPeriod.allTime), isEmpty);
    expect(controller.racerStanding(PointsPeriod.allTime).kind, StandingKind.none);
  });

  test('a broken file does not block the others', () async {
    files[squawkRacersPath] = Uint8List.fromList([1, 2, 3]);
    files[squawkStatsPath] = statsSample();
    await controller.loadRacers();
    await controller.loadStats();
    expect(controller.racers.state, BoardState.empty);
    expect(controller.racers.error, BoardError.failed);
    expect(controller.stats.state, BoardState.ready);
    expect(controller.currentEra('rings_skyline'), 3);
  });

  test('a silent download gives up at the deadline', () async {
    answer = (path, etag) => Completer<({Uint8List? bytes, String etag})?>().future;
    await controller.loadRacers();
    expect(controller.racers.state, BoardState.empty);
    expect(controller.racers.error, BoardError.failed);
  });

  test('a failed refresh keeps the data and the etag', () async {
    files[squawkRacersPath] = racersSample();
    await controller.loadRacers();
    answer = (path, etag) async {
      asked.add('$path|$etag');
      throw Exception('offline');
    };
    await controller.loadRacers();
    expect(controller.racers.state, BoardState.ready);
    expect(controller.racers.error, BoardError.failed);
    expect(controller.racers.data?.racers, hasLength(4));
    expect(asked.last, '$squawkRacersPath|v1');
  });

  test('a 404 on refresh forgets the etag', () async {
    files[squawkRacersPath] = racersSample();
    await controller.loadRacers();
    files.remove(squawkRacersPath);
    await controller.loadRacers();
    expect(controller.racers.error, BoardError.missing);
    files[squawkRacersPath] = racersSample();
    await controller.loadRacers();
    expect(asked.last, '$squawkRacersPath|');
    expect(controller.racers.state, BoardState.ready);
  });

  test('reloading the racers refreshes the cached order', () async {
    files[squawkRacersPath] = racersSample();
    await controller.loadRacers();
    expect(controller.racerRows(PointsPeriod.allTime).first.id, 200);
    files[squawkRacersPath] = gz({
      'racers': [racer(500, 'Zoe', 0, '', 1, 1), racer(200, 'Ana', 7, 'MOON', 2, 2)],
    });
    await controller.loadRacers();
    expect(controller.racerRows(PointsPeriod.allTime).map((p) => p.id), [500, 200]);
  });

  test('a 304 keeps what is held', () async {
    files[squawkRacersPath] = racersSample();
    await controller.loadRacers();
    answer = (path, etag) async => (bytes: null, etag: etag);
    await controller.loadRacers();
    expect(controller.racers.state, BoardState.ready);
    expect(controller.racers.error, isNull);
    expect(controller.racers.data?.racers, hasLength(4));
  });

  test('race boards load by era', () async {
    files[squawkRacePath('rings_skyline', 3)] = raceSample(capped: true);
    await controller.loadRace('rings_skyline', 3);
    expect(controller.raceRows('rings_skyline', 3).length, 3);
    expect(controller.raceStanding('rings_skyline', 3, hasLap: true).kind, StandingKind.outsideTop);
    expect(controller.raceStanding('rings_skyline', 3).kind, StandingKind.unknown);
    expect(controller.race('rings_skyline', 2).state, BoardState.idle);
  });

  test('factions: mine and the default rival', () async {
    files[squawkFactionsPath] = factionsSample();
    await controller.loadFactions();
    expect(controller.myFaction?.id, 7);
    expect(controller.defaultRival?.id, 3);
    expect(controller.factionRows(FactionSort.points).map((f) => f.id), [3, 7, 11]);
  });

  group('replay download', () {
    const path = 'squawk/replays/rings_skyline/p3/200.bin';

    test('a published lap comes back as bytes', () async {
      files[path] = Uint8List.fromList([1, 2, 3]);
      final replay = await controller.loadReplay('rings_skyline', 3, 200);
      expect(replay.bytes, [1, 2, 3]);
      expect(replay.problem, isNull);
      expect(asked, ['$path|']);
    });

    test('a 404 or a file over the limit is not available', () async {
      expect((await controller.loadReplay('rings_skyline', 3, 200)).problem, ReplayProblem.missing);
      files[path] = Uint8List(maxRecordingBytes + 1);
      final big = await controller.loadReplay('rings_skyline', 3, 200);
      expect(big.problem, ReplayProblem.missing);
      expect(big.bytes, isNull);
    });

    test('an error or a slow answer is a failure to retry', () async {
      answer = (path, etag) async => throw Exception('offline');
      expect((await controller.loadReplay('rings_skyline', 3, 200)).problem, ReplayProblem.failed);
      answer = (path, etag) => Completer<({Uint8List? bytes, String etag})?>().future;
      expect((await controller.loadReplay('rings_skyline', 3, 200)).problem, ReplayProblem.failed);
    });
  });
}
