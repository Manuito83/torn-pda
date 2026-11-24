import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/providers/flight_progress_controller.dart';
import 'package:torn_pda/providers/flight_scene_loader.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/territory_map_orientation.dart';
import 'package:torn_pda/providers/territory_map_usage.dart';
import 'package:torn_pda/widgets/territory_map/boarding_dialog.dart';
import 'package:torn_pda/widgets/territory_map/closes_with_flight.dart';
import 'package:torn_pda/widgets/territory_map/locker_dialog.dart';

void main() {
  late int restored;
  late TerritoryMapOrientation orientation;
  late FlightHostController host;

  setUp(() {
    restored = 0;
    orientation = TerritoryMapOrientation(SettingsProvider());
    final progress = FlightProgressController(
      readOff: () => false,
      readLevel: () => 0,
      fetchListed: () async => null,
      usage: TerritoryMapUsage.withSender((_, _) async {}),
    );
    addTearDown(progress.dispose);
    host = FlightHostController(
      orientation,
      progress: progress,
      saveBars: () =>
          () => restored++,
    );
  });

  testWidgets('a ride cut by dispose puts the phone back once', (tester) async {
    host.startRide();
    expect(orientation.landscape, isTrue);
    host.dispose();
    tester.binding.scheduleFrame();
    await tester.pump();
    expect(restored, 1);
    expect(orientation.landscape, isFalse);

    host.endRide();
    host.startRide();
    host.land(hangarSpot);
    expect(restored, 1);
    expect(orientation.landscape, isFalse);
    expect(host.riding, isFalse);
  });

  testWidgets('dispose closes the open dialogs of the game', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => ClosesWithFlight(host: host, child: const Text('Logbook')),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Logbook'), findsOneWidget);

    host.dispose();
    tester.binding.scheduleFrame();
    await tester.pumpAndSettle();
    expect(find.text('Logbook'), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('the airliner list and the locker close with the game', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () {
              showBoarding(context, host, BoardPhase.cruising);
              showLocker(context, host);
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(SimpleDialog), findsOneWidget);
    expect(find.byType(LockerList), findsOneWidget);

    host.dispose();
    tester.binding.scheduleFrame();
    await tester.pumpAndSettle();
    expect(find.byType(SimpleDialog), findsNothing);
    expect(find.byType(LockerList), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('a game sheet closes the one before it', (tester) async {
    host.loader.prep = FlightPrep.ready;
    void open({required bool sheet}) => host.prepareScene(
      () => null,
      Rect.zero,
      const Color(0xFF000000),
      () => const FactionView(),
      null,
      sheet: sheet,
    );

    open(sheet: true);
    host.touchDoor();
    expect((host.sheetOpen, host.doorSheetOpen), (false, true));

    open(sheet: true);
    expect((host.sheetOpen, host.doorSheetOpen), (true, false));

    open(sheet: false);
    expect((host.sheetOpen, host.anySheetOpen), (false, true));
    host.boardsClosed();
    expect(host.anySheetOpen, isFalse);

    host.dispose();
    await tester.pump();
  });

  testWidgets('a disposed host loads nothing and starts no timers', (tester) async {
    host.dispose();
    host.loader.dropLater();
    await host.loader.prepare(null, Rect.zero, const Color(0xFF000000), const FactionView(), null);
    expect(host.loader.prep, FlightPrep.idle);
  });
}
