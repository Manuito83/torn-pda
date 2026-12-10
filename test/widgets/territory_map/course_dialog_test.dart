import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/squawk_usage.dart';
import 'package:torn_pda/providers/squawk_host_controller.dart';
import 'package:torn_pda/providers/squawk_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/territory_map_orientation.dart';
import 'package:torn_pda/providers/territory_map_usage.dart';
import 'package:torn_pda/widgets/territory_map/course_dialog.dart';
import 'package:torn_pda/widgets/territory_map/squawk_ride_route.dart';

import '../../models/territory_map/needs_game.dart';

void main() {
  late SquawkController progress;
  late SquawkHostController host;
  late bool down;
  String? reason;

  setUp(() {
    down = true;
    reason = null;
    progress = SquawkController(
      readOff: () => false,
      readLevel: () => 4,
      readPlayerId: () => 7,
      fetchListed: () async => null,
      usage: TerritoryMapUsage.withSender((_, _) async {}),
      desk: SessionDesk(
        call: (_, _) async {
          await Future<void>.delayed(const Duration(seconds: 1));
          return down ? throw SessionCallFailed('unavailable', reason) : const {'token': 'tok', 'seed': 7};
        },
        hasBasicBadge: () async => false,
        readOutbox: () async => '[{"token":"tok","task":"white_arc","recording":"CQk="}]',
        writeOutbox: (_) async {},
      ),
    )..level = 4;
    host = SquawkHostController(TerritoryMapOrientation(SettingsProvider()), progress: progress, saveBars: () => () {});
    addTearDown(() {
      host.dispose();
      progress.dispose();
    });
  });

  Future<CoursePick?> pickOf(WidgetTester tester, String row) async {
    CoursePick? pick;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) =>
              TextButton(onPressed: () async => pick = await showCourse(context, host), child: const Text('Open')),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(row));
    await tester.pumpAndSettle();
    await tester.tap(find.text(row));
    await tester.pumpAndSettle();
    final open = find.byType(CourseList).evaluate().isNotEmpty;
    if (open) Navigator.of(tester.element(find.byType(CourseList))).pop();
    await tester.pumpAndSettle();
    return pick;
  }

  testWidgets('without the basic grant only lessons and easy races fly', skip: needsGame != false, (tester) async {
    expect(await pickOf(tester, 'CROSSWIND'), (kind: CourseRun.lesson, id: 'crosswind'));
    expect(await pickOf(tester, 'SKYLINE RUN'), (kind: CourseRun.race, id: 'rings_skyline'));
    expect(await pickOf(tester, 'NIGHT RATING'), isNull);
    expect(await pickOf(tester, 'NORTH CANYON'), isNull);
    expect(await pickOf(tester, 'MANUITO CHECKRIDE'), isNull);
  });

  testWidgets("the basic grant opens Duke's first trials and the canyon race", skip: needsGame != false, (
    tester,
  ) async {
    progress.book = CrewBook.fromJson('{"basic":"valid"}');
    expect(await pickOf(tester, 'FOG RATING'), (kind: CourseRun.lesson, id: 'fog_rating'));
    expect(await pickOf(tester, 'NORTH CANYON'), (kind: CourseRun.race, id: 'rings_north_canyon'));
    expect(await pickOf(tester, 'NIGHT RUN'), isNull);
    expect(await pickOf(tester, 'TOWER SLALOM'), isNull);
    expect(await pickOf(tester, 'MANUITO CHECKRIDE'), isNull);
  });

  testWidgets('a contract flies only after its own run', skip: needsGame != false, (tester) async {
    progress.book = CrewBook.fromJson('{"missions":["smuggle_2_night"]}');
    expect(await pickOf(tester, 'NIGHT CONTRACT'), (kind: CourseRun.contract, id: 'smuggle_2_night'));
    expect(await pickOf(tester, 'HEAVY CONTRACT'), isNull);
  });

  testWidgets('a lobby job flies as a job', skip: needsGame != false, (tester) async {
    expect(await pickOf(tester, 'PAINT RAID'), (kind: CourseRun.job, id: 'paint_raid'));
  });

  Future<void> openWith(WidgetTester tester, void Function(BuildContext context) open) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(onPressed: () => open(context), child: const Text('Open')),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
  }

  String? note(WidgetTester tester) => tester.widget<CourseList>(find.byType(CourseList)).note;

  testWidgets('opening School sends what was kept', skip: needsGame != false, (tester) async {
    await progress.desk.load();
    await openWith(tester, (context) => showCourse(context, host));
    expect(note(tester), 'Syncing');
    await tester.pump(const Duration(seconds: 1));
    expect(note(tester), 'Waiting to sync');
    Navigator.of(tester.element(find.byType(CourseList))).pop();
    await tester.pumpAndSettle();

    down = false;
    await openWith(tester, (context) => showCourse(context, host));
    await tester.pump(const Duration(seconds: 1));
    expect(note(tester), isNull);
  });

  testWidgets('School says an old app lost the take', skip: needsGame != false, (tester) async {
    reason = 'update_app';
    await progress.desk.load();
    await openWith(tester, (context) => showCourse(context, host));
    await tester.pump(const Duration(seconds: 1));
    expect(note(tester), 'Not saved - update the app');
  });

  group('no ticket', skip: needsGame, () {
    late List<SessionTicket?> tickets;

    Future<void> openDown(WidgetTester tester) async {
      tickets = [];
      await openWith(tester, (context) async => tickets.add(await askTicket(context, host, 'white_arc')));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text("Can't reach the server"), findsOneWidget);
      expect(tickets, isEmpty);
    }

    testWidgets('Fly anyway goes unsigned, Cancel stays on the map', (tester) async {
      await openDown(tester);
      await tester.tap(find.text('Fly anyway'));
      await tester.pumpAndSettle();
      expect(tickets.single?.missed, isTrue);
      await openDown(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tickets, [null]);
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('Retry asks until the server signs', (tester) async {
      await openDown(tester);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Retry'), findsOneWidget);
      down = false;
      await tester.tap(find.text('Retry'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(tickets.single?.token, 'tok');
    });

    testWidgets('a late answer never closes the map', (tester) async {
      await openDown(tester);
      down = false;
      await tester.tap(find.text('Retry'));
      await tester.pump(const Duration(milliseconds: 950));
      await tester.tap(find.text('Fly anyway'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpAndSettle();
      expect(tickets.single?.missed, isTrue);
      expect(find.text('Open'), findsOneWidget);
    });
  });
}
