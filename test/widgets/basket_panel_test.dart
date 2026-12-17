import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/widgets/travel/basket_panel.dart';

void main() {
  testWidgets('a drag while closing does not leave the panel open', (tester) async {
    var open = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => BasketPanel(
              open: open,
              onClose: () => setState(() => open = false),
              color: Colors.white,
              child: const SizedBox(height: 250, child: Text('basket')),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('basket'), findsOneWidget);

    await tester.tapAt(const Offset(400, 550));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.drag(find.text('basket'), const Offset(0, 60));
    await tester.pumpAndSettle();

    expect(open, isFalse);
    expect(find.text('basket'), findsNothing);
  });
}
