import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_usage.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/providers/flight_progress_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/territory_map_orientation.dart';
import 'package:torn_pda/providers/territory_map_usage.dart';
import 'package:torn_pda/widgets/territory_map/school_dialog.dart';

import '../../models/territory_map/needs_game.dart';

void main() {
  late FlightProgressController progress;
  late FlightHostController host;

  setUp(() {
    progress = FlightProgressController(
      readOff: () => false,
      readLevel: () => 4,
      fetchListed: () async => null,
      usage: TerritoryMapUsage.withSender((_, _) async {}),
    )..level = 4;
    host = FlightHostController(TerritoryMapOrientation(SettingsProvider()), progress: progress, saveBars: () => () {});
    addTearDown(() {
      host.dispose();
      progress.dispose();
    });
  });

  Future<SchoolPick?> pickOf(WidgetTester tester, String row) async {
    SchoolPick? pick;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) =>
              TextButton(onPressed: () async => pick = await showSchool(context, host), child: const Text('School')),
        ),
      ),
    );
    await tester.tap(find.text('School'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(row));
    await tester.pumpAndSettle();
    await tester.tap(find.text(row));
    await tester.pumpAndSettle();
    final open = find.byType(SchoolList).evaluate().isNotEmpty;
    if (open) Navigator.of(tester.element(find.byType(SchoolList))).pop();
    await tester.pumpAndSettle();
    return pick;
  }

  testWidgets('without the PPL only lessons and easy races fly', skip: needsGame != false, (tester) async {
    expect(await pickOf(tester, 'CROSSWIND'), (kind: SchoolFlight.lesson, id: 'crosswind'));
    expect(await pickOf(tester, 'SKYLINE RUN'), (kind: SchoolFlight.race, id: 'rings_skyline'));
    expect(await pickOf(tester, 'NIGHT RATING'), isNull);
    expect(await pickOf(tester, 'NORTH CANYON'), isNull);
    expect(await pickOf(tester, 'MANUITO CHECKRIDE'), isNull);
  });

  testWidgets("the PPL opens Duke's first exams and the canyon race", skip: needsGame != false, (tester) async {
    progress.book = PilotBook.fromJson('{"basic":"valid"}');
    expect(await pickOf(tester, 'FOG RATING'), (kind: SchoolFlight.lesson, id: 'fog_rating'));
    expect(await pickOf(tester, 'NORTH CANYON'), (kind: SchoolFlight.race, id: 'rings_north_canyon'));
    expect(await pickOf(tester, 'NIGHT RUN'), isNull);
    expect(await pickOf(tester, 'TOWER SLALOM'), isNull);
    expect(await pickOf(tester, 'MANUITO CHECKRIDE'), isNull);
  });

  testWidgets('a contract flies only after its own run', skip: needsGame != false, (tester) async {
    progress.book = PilotBook.fromJson('{"missions":["smuggle_2_night"]}');
    expect(await pickOf(tester, 'NIGHT CONTRACT'), (kind: SchoolFlight.contract, id: 'smuggle_2_night'));
    expect(await pickOf(tester, 'HEAVY CONTRACT'), isNull);
  });

  testWidgets('a hangar job flies as a job', skip: needsGame != false, (tester) async {
    expect(await pickOf(tester, 'PAINT RAID'), (kind: SchoolFlight.job, id: 'paint_raid'));
  });
}
