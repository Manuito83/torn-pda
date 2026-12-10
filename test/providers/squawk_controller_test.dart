import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/squawk_access.dart';
import 'package:torn_pda/models/territory_map/squawk_usage.dart';
import 'package:torn_pda/models/territory_map/parked_rig.dart';
import 'package:torn_pda/providers/squawk_controller.dart';
import 'package:torn_pda/providers/territory_map_usage.dart';
import 'package:torn_pda/utils/sembast_db.dart';
import 'package:torn_pda/utils/shared_prefs.dart';

import '../models/territory_map/needs_game.dart';

SquawkGate? listedAt(int? level) => level == null ? null : (level: level, all: false);

void main() {
  late int remote;
  late int asked;
  late Future<int?> Function() answer;
  late SquawkController controller;

  setUp(() {
    remote = 0;
    asked = 0;
    answer = () async => null;
    controller = SquawkController(
      readLevel: () => remote,
      fetchListed: () async {
        asked++;
        return listedAt(await answer());
      },
    );
  });

  tearDown(() => controller.dispose());

  test('the player\'s entry opens what Remote Config keeps shut', () async {
    answer = () async => 1;
    await controller.loadLevel();
    expect(controller.level, 1);
  });

  test('Remote Config wins when it is higher', () async {
    remote = 2;
    answer = () async => 1;
    await controller.loadLevel();
    expect(controller.level, 2);
  });

  test('an unanswered list leaves only Remote Config', () async {
    remote = 1;
    answer = () => Completer<int?>().future.timeout(const Duration(milliseconds: 20), onTimeout: () => null);
    await controller.loadLevel();
    expect(controller.level, 1);
  });

  test('a failed read is asked again next time', () async {
    await controller.loadLevel();
    await controller.loadLevel();
    expect(asked, 2);
  });

  test('a good answer is read once per session', () async {
    answer = () async => 1;
    await controller.loadLevel();
    await controller.loadLevel();
    expect(asked, 1);
    expect(controller.level, 1);
  });

  test('a changed Remote Config shows without asking again', () async {
    answer = () async => 0;
    await controller.loadLevel();
    remote = 3;
    await controller.loadLevel();
    expect(controller.level, 3);
    expect(asked, 1);
  });

  test('Remote Config is only read with a map open', () async {
    var reads = 0;
    controller.dispose();
    controller = SquawkController(
      readOff: () {
        reads++;
        return true;
      },
      fetchListed: () async => null,
    );
    await controller.refresh();
    expect(reads, 0);

    await controller.mapOpened();
    await controller.mapOpened();
    controller.mapClosed();
    await controller.refresh();
    expect(reads, 3);

    controller.mapClosed();
    await controller.refresh();
    expect(reads, 3);
  });

  group('boards', skip: needsGame, () {
    late bool open;
    int? listed;

    setUp(() {
      open = false;
      controller.dispose();
      controller = SquawkController(
        readLevel: () => 1,
        readBoardsOpen: () => open,
        fetchListed: () async => listedAt(listed),
      );
    });

    test('shut for a player off the list', () async {
      listed = null;
      await controller.loadLevel();
      expect(controller.shown, isTrue);
      expect(controller.boardsShown, isFalse);
    });

    test('open for a player on the list', () async {
      listed = 1;
      await controller.loadLevel();
      expect(controller.boardsShown, isTrue);
    });

    test('open for everyone once Remote Config says so', () async {
      listed = null;
      await controller.loadLevel();
      open = true;
      await controller.loadLevel();
      expect(controller.boardsShown, isTrue);
    });

    test('tells the screen when only the boards change', () async {
      listed = null;
      await controller.loadLevel();
      var told = 0;
      controller.addListener(() => told++);
      await controller.loadLevel();
      expect(told, 0);
      open = true;
      await controller.loadLevel();
      expect(told, 1);
    });
  });

  group('session', skip: needsGame, () {
    late List<String> calls;
    late bool held;
    late List<String> badges;

    SquawkController withDesk({int playerId = 7, int level = coursesLevel}) => SquawkController(
      readLevel: () => level,
      fetchListed: () async => null,
      readPlayerId: () => playerId,
      desk: SessionDesk(
        call: (name, data) async {
          calls.add(name);
          return {'token': 'tok', 'seed': 7, 'missing': const <String>[], 'badges': badges};
        },
        hasBasicBadge: () async => held,
        readOutbox: () async => null,
        writeOutbox: (_) async {},
      ),
    );

    setUp(() async {
      calls = [];
      held = false;
      badges = [];
      controller.dispose();
      controller = withDesk();
      await controller.loadLevel();
    });

    test('a pending badge turns valid once the server holds it', () async {
      controller.saveBook(CrewBook.fromJson('{"basic":"pending"}'));
      await controller.syncSession();
      expect(controller.book.basic, BadgeState.pending);
      held = true;
      await controller.syncSession();
      expect(controller.book.basic, BadgeState.valid);
    });

    test('a valid basic grant flies its lessons offline, trials and races ask the server', () async {
      controller.saveBook(CrewBook.fromJson('{"basic":"valid"}'));
      final lesson = await controller.sessionTicket('crosswind');
      await controller.syncSession();
      expect(lesson.token, isNull);
      expect(calls, isEmpty);
      final trial = await controller.sessionTicket('night_rating');
      await controller.sessionTicket('rings_skyline');
      expect(trial.token, 'tok');
      expect(calls, ['beginSession', 'beginSession']);
    });

    test('every rating the server holds turns valid', () async {
      badges = ['basic', 'night'];
      controller.saveBook(CrewBook.fromJson('{"basic":"valid","badges":{"night":"pending","fog":"pending"}}'));
      await controller.syncSession();
      expect(controller.book.badges, containsPair('night', BadgeState.valid));
      expect(controller.book.badges, containsPair('fog', BadgeState.pending));
    });

    test('signed out, the server is never called', () async {
      controller.dispose();
      controller = withDesk(playerId: 0);
      await controller.loadLevel();
      controller.saveBook(CrewBook.fromJson('{"basic":"pending"}'));
      final ticket = await controller.sessionTicket('task_a');
      await controller.syncSession();
      expect(ticket.token, isNull);
      expect(calls, isEmpty);
    });

    test('a free run gets a server ticket a level below course', () async {
      controller.dispose();
      controller = withDesk(level: freeLevel);
      await controller.loadLevel();
      expect((await controller.sessionTicket('night_rating')).token, isNull);
      expect((await controller.freeTicket()).token, 'tok');
      expect(calls, ['beginSession']);
    });

    test('signed out, a free run keeps a local ticket', () async {
      controller.dispose();
      controller = withDesk(playerId: 0, level: freeLevel);
      await controller.loadLevel();
      expect((await controller.freeTicket()).token, isNull);
      expect(calls, isEmpty);
    });
  });

  group('stage', () {
    late Directory dir;
    late List<String> stages;
    late List<String> counted;
    const pathProvider = MethodChannel('plugins.flutter.io/path_provider');

    setUpAll(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      dir = Directory.systemTemp.createTempSync('squawk_stage_test');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        pathProvider,
        (call) async => dir.path,
      );
    });

    tearDownAll(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(pathProvider, null);
      dir.deleteSync(recursive: true);
    });

    setUp(() async {
      await PrefsDatabase.clearAll();
      await Prefs().setSquawkStage(SquawkStage.played.name);
      stages = [];
      counted = [];
    });

    Future<void> startAndLoad({bool off = false, int remote = 0, int? listed}) async {
      final usage = TerritoryMapUsage.withSender((feature, _) async => counted.add(feature), (name, value) async {
        if (name == 'squawk_stage') stages.add(value);
      });
      final squawk = SquawkController(
        readOff: () => off,
        readLevel: () => remote,
        fetchListed: () async => listedAt(listed),
        readPlayerId: () => 0,
        usage: usage,
      );
      await squawk.reportStartStage();
      await squawk.load();
      await pumpEventQueue();
      await Prefs().setTerritoryMapUsageDay(1);
      await usage.sync(disabled: false);
      squawk.dispose();
    }

    test('off or level 0 sends nothing', () async {
      await startAndLoad(off: true, remote: coursesLevel);
      await startAndLoad();
      expect(stages, isEmpty);
      expect(counted, isEmpty);
    });

    test('a level from the list waits for the load', skip: needsGame, () async {
      await startAndLoad(listed: freeLevel);
      expect(stages, ['played']);
    });

    test('an all-open entry shows everything, the stage stays real', skip: needsGame, () async {
      final usage = TerritoryMapUsage.withSender((_, _) async {}, (name, value) async {
        if (name == 'squawk_stage') stages.add(value);
      });
      final squawk = SquawkController(
        readOff: () => false,
        readLevel: () => 0,
        fetchListed: () async => (level: manuitoLevel, all: true),
        readPlayerId: () => 0,
        usage: usage,
      );
      await squawk.reportStartStage();
      await squawk.load();
      await pumpEventQueue();
      expect((squawk.book.open, courseInLobby(level: squawk.level, lobby: squawk.lobby)), (true, true));

      await Prefs().setTerritoryMapUsageDay(1);
      await usage.sync(disabled: false);
      expect(stages, ['played']);
      squawk.dispose();
    });

    test('a switch thrown with the map open hides the game', skip: needsGame, () async {
      var off = false, told = 0;
      final squawk = SquawkController(
        readOff: () => off,
        readLevel: () => coursesLevel,
        fetchListed: () async => null,
        readPlayerId: () => 0,
        usage: TerritoryMapUsage.withSender((_, _) async {}, (_, _) async {}),
      );
      await squawk.mapOpened();
      await pumpEventQueue();
      squawk.addListener(() => told++);

      off = true;
      await squawk.refresh();
      expect(squawk.shown, isFalse);
      expect(told, 1);

      off = false;
      await squawk.refresh();
      expect(squawk.shown, isTrue);
      expect(told, 2);
      squawk.dispose();
    });

    test('a kept flight goes out when a map opens again', skip: needsGame, () async {
      final calls = <String>[];
      var down = true;
      final squawk = SquawkController(
        readOff: () => false,
        readLevel: () => coursesLevel,
        fetchListed: () async => null,
        readPlayerId: () => 7,
        usage: TerritoryMapUsage.withSender((_, _) async {}, (_, _) async {}),
        desk: SessionDesk(
          call: (name, _) async {
            calls.add(name);
            return down ? throw const SessionCallFailed('unavailable') : const {'status': 'ok'};
          },
          hasBasicBadge: () async => false,
          readOutbox: () async => '[{"token":"tok","task":"white_arc","recording":"CQk="}]',
          writeOutbox: (_) async {},
        ),
      );
      addTearDown(squawk.dispose);

      Future<void> openMap() async {
        await squawk.mapOpened();
        await pumpEventQueue();
        squawk.mapClosed();
      }

      await openMap();
      expect(calls, ['endSession']);
      expect(squawk.sessionWaiting, isTrue);
      down = false;
      await openMap();
      expect(calls, hasLength(2));
      expect((squawk.sessionWaiting, squawk.sessionFailed), (false, false));
      await openMap();
      expect(calls, hasLength(2));
    });

    Future<void> countBoards({required bool off, required int remote}) async {
      final usage = TerritoryMapUsage.withSender((feature, _) async => counted.add(feature));
      final squawk = SquawkController(
        readOff: () => off,
        readLevel: () => remote,
        fetchListed: () async => null,
        readPlayerId: () => 0,
        usage: usage,
      );
      await squawk.load();
      await pumpEventQueue();
      squawk.count(squawkBoardsOpenFeature);
      await pumpEventQueue();
      await Prefs().setTerritoryMapUsageDay(1);
      await usage.sync(disabled: false);
      squawk.dispose();
    }

    test('board counts need the game to be on', () async {
      await countBoards(off: true, remote: coursesLevel);
      await countBoards(off: false, remote: 0);
      expect(counted, isEmpty);
    });

    test('board counts go out while the game shows', skip: needsGame, () async {
      await countBoards(off: false, remote: coursesLevel);
      expect(counted, [squawkBoardsOpenFeature]);
    });
  });
}
