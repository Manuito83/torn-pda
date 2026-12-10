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

import '../../models/territory_map/needs_game.dart';

void main() {
  late SquawkController progress;
  late SquawkHostController host;

  setUp(() {
    progress = SquawkController(
      readOff: () => false,
      readLevel: () => 4,
      fetchListed: () async => null,
      usage: TerritoryMapUsage.withSender((_, _) async {}),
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
}
