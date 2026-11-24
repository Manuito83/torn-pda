import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:torn_pda/models/chat/chat_profile_icon.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/widgets/chat/chat_icon_menu.dart';
import 'package:torn_pda/widgets/chat/chat_windows.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';

import 'chat_fakes.dart';

void main() {
  useTempPathProvider();

  group('profile chat icon', () {
    bool handle(
      Object? raw, {
      ChatProfileIcon choice = ChatProfileIcon.pda,
      bool usable = true,
      bool connected = true,
      void Function(String)? open,
    }) => handleChatProfileIcon(raw, choice: choice, usable: usable, connected: connected, open: open ?? (_) {});

    test('opens the private chat of that player', () {
      final opened = <String>[];
      expect(handle('3330200', open: opened.add), isTrue);
      expect(handle(42, open: opened.add), isTrue);
      expect(opened, ['dm:3330200', 'dm:42']);
    });

    test('leaves the click to Torn when the choice is Torn', () {
      final opened = <String>[];
      expect(handle('42', choice: ChatProfileIcon.torn, open: opened.add), isFalse);
      expect(opened, isEmpty);
    });

    test('leaves the click to Torn when the chat is off or not connected', () {
      final opened = <String>[];
      expect(handle('42', usable: false, open: opened.add), isFalse);
      expect(handle('42', connected: false, open: opened.add), isFalse);
      expect(opened, isEmpty);
    });

    test('only real player ids are taken', () {
      final opened = <String>[];
      for (final raw in [null, '', '0', '-5', '12abc', '1 2', '1234567890123456789', 4.5, true, <String>[]]) {
        expect(handle(raw, open: opened.add), isFalse, reason: '$raw');
      }
      expect(opened, isEmpty);
    });
  });

  group('browser icon toggle', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      pdaChat().windows.bigWindow.value = null;
      pdaChat().windows.quickWindows.value = [];
    });

    tearDown(() {
      pdaChat().windows.bigWindow.value = null;
      pdaChat().windows.quickWindows.value = [];
    });

    test('opens when closed and closes when shown', () {
      expect(pdaChat().windows.toggleBigWindow(), isTrue);
      expect(pdaChat().windows.bigWindowShown, isTrue);

      expect(pdaChat().windows.toggleBigWindow(), isFalse);
      expect(pdaChat().windows.bigWindow.value, isNull);
    });

    test('restores a minimized window with its room', () {
      pdaChat().windows.openBigWindow();
      pdaChat().windows.setBigWindowRoom('dm:7');
      pdaChat().windows.minimizeBigWindow();

      expect(pdaChat().windows.toggleBigWindow(), isTrue);
      expect(pdaChat().windows.bigWindowShown, isTrue);
      expect(pdaChat().windows.bigWindow.value?.roomId, 'dm:7');
    });

    test('closes a window that no panel owns, from either panel', () {
      pdaChat().windows.openBigWindow();
      expect(pdaChat().windows.toggleBigWindow(side: SplitSide.right), isFalse);
      expect(pdaChat().windows.bigWindow.value, isNull);
    });

    test('brings a covered window to the front and closes it only from the top', () {
      pdaChat().windows.openBigWindow();
      pdaChat().windows.openQuickWindow('dm:9');
      expect(pdaChat().windows.stackOrder.last, 'dm:9');

      expect(pdaChat().windows.toggleBigWindow(), isTrue);
      expect(pdaChat().windows.stackOrder.last, ChatWindows.bigWindowId);

      expect(pdaChat().windows.toggleBigWindow(), isFalse);
      expect(pdaChat().windows.bigWindow.value, isNull);
    });

    test('the other panel moves the window instead of closing it', () {
      pdaChat().windows.openBigWindow(side: SplitSide.left);
      expect(pdaChat().windows.toggleBigWindow(side: SplitSide.right), isTrue);
      expect(pdaChat().windows.bigWindow.value?.side, SplitSide.right);

      expect(pdaChat().windows.toggleBigWindow(side: SplitSide.right), isFalse);
      expect(pdaChat().windows.bigWindow.value, isNull);
    });
  });

  group('unread badge', () {
    Future<void> mount(WidgetTester tester, int unread) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            actions: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: SizedBox(width: 24, height: 24, key: Key('left')),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ChatIconWithBadge(
                  key: const Key('slot'),
                  icon: const Icon(Icons.chat_bubble_outline_rounded),
                  unread: unread,
                  counts: const {},
                  brightness: Brightness.light,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: SizedBox(width: 24, height: 24, key: Key('right')),
              ),
            ],
          ),
        ),
      ),
    );

    testWidgets('counts up to 99 and then shows 99+', (tester) async {
      for (final (unread, shown) in [(1, '1'), (9, '9'), (10, '10'), (99, '99'), (250, '99+')]) {
        await mount(tester, unread);
        expect(find.text(shown), findsOneWidget, reason: '$unread');
      }
    });

    testWidgets('keeps its size and never changes the slot of the icon', (tester) async {
      Future<(Size, Size)> measure(int count) async {
        await mount(tester, count);
        return (tester.getSize(find.byKey(const Key('slot'))), tester.getSize(find.byType(ChatIconBadge)));
      }

      final (slotOne, badgeOne) = await measure(1);
      final (slotMany, badgeMany) = await measure(250);
      expect(slotMany, slotOne);
      expect(badgeMany.height, badgeOne.height);
      expect(badgeMany.height, greaterThanOrEqualTo(16));

      final badge = tester.getRect(find.byType(ChatIconBadge));
      expect(badge.right, lessThan(tester.getRect(find.byKey(const Key('right'))).left));
      expect(badge.top, greaterThanOrEqualTo(0));
      expect(
        tester.getRect(find.byKey(const Key('slot'))).center.dy,
        tester.getRect(find.byKey(const Key('left'))).center.dy,
      );
    });

    Future<void> mountBar(
      WidgetTester tester, {
      bool material3 = false,
      double iconSize = 24,
      double textScale = 1,
      Map<String, int> counts = const {},
    }) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: material3),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            appBar: AppBar(
              actionsIconTheme: IconThemeData(size: iconSize),
              actions: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: ChatIconWithBadge(
                    icon: Icon(Icons.chat_bubble_outline_rounded, size: iconSize),
                    unread: 2,
                    counts: counts,
                    brightness: Brightness.dark,
                  ),
                ),
                IconButton(icon: const Icon(Icons.refresh), onPressed: () {}),
              ],
            ),
          ),
        ),
      );
    }

    testWidgets('stays level with the reload icon in any bar and icon size', (tester) async {
      for (final material3 in [true, false]) {
        for (final iconSize in [24.0, 30.0]) {
          for (final textScale in [1.0, 1.5]) {
            await mountBar(tester, material3: material3, iconSize: iconSize, textScale: textScale);
            final chat = tester.getCenter(find.byIcon(Icons.chat_bubble_outline_rounded));
            final reload = tester.getCenter(find.byIcon(Icons.refresh));
            expect(chat.dy, closeTo(reload.dy, 0.5));
          }
        }
      }
    });

    testWidgets('badge and dots stay next to the bubble', (tester) async {
      await mountBar(tester, textScale: 1.5, counts: {pdaChat().prefs.bubbleOptions.first: 3});
      final bubble = tester.getRect(find.byIcon(Icons.chat_bubble_outline_rounded));
      final badge = tester.getRect(find.byType(ChatIconBadge));
      final dot = tester.getRect(
        find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).shape == BoxShape.circle,
        ),
      );
      expect(badge.top, greaterThanOrEqualTo(0));
      expect(badge.center.dy, lessThan(bubble.top + bubble.height / 3));
      expect(badge.center.dx, greaterThan(bubble.center.dx));
      expect(dot.center.dy, greaterThan(bubble.center.dy));
      expect(dot.center.dx, greaterThan(bubble.center.dx));
    });
  });
}
