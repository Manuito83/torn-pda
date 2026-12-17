import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/widgets/territory_map/squawk_board_parts.dart';

void main() {
  BoardRow row(int place, {bool mine = false}) =>
      BoardRow(place: '#$place', name: mine ? 'Me' : 'Racer $place', tag: '', value: '$place pts', mine: mine);

  Future<void> show(WidgetTester tester, {required int racers, required int myPlace}) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: BoardList(
          rows: [for (var i = 1; i <= racers; i++) row(i, mine: i == myPlace)],
          mine: row(myPlace, mine: true),
        ),
      ),
    ),
  );

  testWidgets('my row shows once while the list has it on screen', (tester) async {
    await show(tester, racers: 1, myPlace: 1);
    await tester.pump();
    expect(find.text('Me'), findsOneWidget);
    expect(find.byType(Divider), findsNothing);
  });

  testWidgets('my row sticks to the bottom until scrolled into view', (tester) async {
    await show(tester, racers: 100, myPlace: 50);
    await tester.pump();
    expect(find.text('Me'), findsOneWidget);
    expect(find.byType(Divider), findsOneWidget);

    final position = tester.state<ScrollableState>(find.byType(Scrollable)).position;
    position.jumpTo(position.maxScrollExtent / 2);
    await tester.pump();
    await tester.pump();
    expect(find.text('Me'), findsOneWidget);
    expect(find.byType(Divider), findsNothing);

    position.jumpTo(0);
    await tester.pump();
    await tester.pump();
    expect(find.byType(Divider), findsOneWidget);
  });

  testWidgets('my row stays at the bottom when a search hides it', (tester) async {
    await show(tester, racers: 1, myPlace: 1);
    await tester.pump();
    await show(tester, racers: 3, myPlace: 50);
    await tester.pump();
    expect(find.text('Me'), findsOneWidget);
    expect(find.byType(Divider), findsOneWidget);
  });

  testWidgets('last place shows once at the end of the list', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 517.3);
    addTearDown(tester.view.reset);
    await show(tester, racers: 100, myPlace: 100);
    final position = tester.state<ScrollableState>(find.byType(Scrollable)).position;
    for (var i = 0; i < 4; i++) {
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
    }
    await tester.pump();
    expect(find.text('Me'), findsOneWidget);
    expect(find.byType(Divider), findsNothing);
  });
}
