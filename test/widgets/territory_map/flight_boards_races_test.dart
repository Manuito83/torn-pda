import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_board_filters.dart';
import 'package:torn_pda/models/territory_map/flight_boards.dart';
import 'package:torn_pda/providers/flight_boards_controller.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/providers/flight_progress_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/territory_map_orientation.dart';
import 'package:torn_pda/providers/territory_map_usage.dart';
import 'package:torn_pda/widgets/territory_map/flight_board_parts.dart';
import 'package:torn_pda/widgets/territory_map/flight_boards_races.dart';

import '../../models/territory_map/flight_boards_samples.dart';
import '../../models/territory_map/needs_game.dart';

void main() {
  testWidgets('a race the stats do not list yet is still asked', skip: needsGame != false, (tester) async {
    final progress = FlightProgressController(
      readOff: () => false,
      readLevel: () => 4,
      fetchListed: () async => null,
      usage: TerritoryMapUsage.withSender((_, _) async {}),
    )..level = 4;
    final host = FlightHostController(
      TerritoryMapOrientation(SettingsProvider()),
      progress: progress,
      saveBars: () => () {},
    );
    final asked = <String>[];
    final files = <String, Uint8List>{
      flightStatsPath: gz({'generated_at': 1000, 'pilots': 0, 'races': <String, Object>{}}),
    };
    final boards = FlightBoardsController(
      download: (path, etag) async {
        asked.add(path);
        final bytes = files[path];
        return bytes == null ? null : (bytes: bytes, etag: 'v1');
      },
      readFriendIds: () => {},
      readPlayerId: () => 100,
      readFactionId: () => 7,
    );
    addTearDown(() {
      boards.dispose();
      host.dispose();
      progress.dispose();
    });
    final race = offeredRaces(host).first.id;

    await tester.runAsync(boards.loadStats);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: boards,
            builder: (_, _) => RacesTab(host: host, boards: boards, scope: BoardScope.everyone, query: ''),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(asked, contains(flightRacePath(race, physicsVersion)));
    expect(find.text('Nothing yet'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
