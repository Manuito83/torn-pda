import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/chat/chat_faction_headlines.dart';
import 'package:torn_pda/widgets/profile/headlines_clock.dart';

void main() {
  testWidgets('a headline leaves the screen when it ends', (tester) async {
    final start = DateTime.now();
    final headline = ChatFactionHeadline(
      id: 1,
      text: 'War soon',
      startAt: start.subtract(const Duration(hours: 1)),
      endAt: start.add(const Duration(seconds: 2)),
    );

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: HeadlinesClock(headlines: [headline], builder: (now) => Text(headline.liveAt(now) ? headline.text : '')),
      ),
    );
    expect(find.text('War soon'), findsOneWidget);

    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2100)));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('War soon'), findsNothing);
  });
}
