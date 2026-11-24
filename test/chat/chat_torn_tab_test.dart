import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/chat/chat_torn_tab.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/widgets/chat/chat_theme.dart';
import 'package:torn_pda/widgets/chat/chat_widgets.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';

import 'chat_fakes.dart';

void main() {
  useTempPathProvider();

  const torn = 'https://www.torn.com/index.php';
  const other = 'https://www.example.org';
  final original = pdaChat().sendTouch;
  final originalSession = pdaChat().sessionOk;
  final originalLoading = pdaChat().isLoading;

  setUp(() async {
    await Prefs().setWebViewSecondaryTabs('{"tabsSave":[]}');
    await Prefs().setWebViewMainTab('{"tabsSave":[]}');
    await Prefs().setSplitBrowsersLayout('');
    await Prefs().setWebViewLastActiveTab(0);
    pdaChat().tornTab.reset();
    pdaChat().isLive = (_) => true;
    pdaChat().prefs.inAppEnabled = true;
    pdaChat().session.keyValid.value = true;
  });

  tearDown(() {
    pdaChat().tornTab.reset();
    pdaChat().isLive = NativeChat.tabAlive;
    pdaChat().sendTouch = original;
    pdaChat().sessionOk = originalSession;
    pdaChat().isLoading = originalLoading;
    pdaChat().tornTab.setGrace(30);
  });

  Future<WebViewProvider> browser(List<String> urls) async {
    final web = WebViewProvider()..splitScreenPosition = WebViewSplitPosition.left;
    for (var i = 0; i < urls.length; i++) {
      await web.addTab(url: urls[i], tabUid: 'tab$i');
    }
    return web;
  }

  group('torn tab open', () {
    test('only the shown tab counts', () async {
      final web = await browser([other, torn, torn]);
      expect(NativeChat.tornTabOpen(web), isFalse);
      web.activateTab(1);
      expect(NativeChat.tornTabOpen(web), isTrue);
      web.activateTab(0);
      expect(NativeChat.tornTabOpen(web), isFalse);
    });

    test('a tab that is not mounted is not live', () async {
      pdaChat().isLive = NativeChat.tabAlive;
      final web = await browser([torn]);
      expect(NativeChat.tornTabOpen(web), isFalse);
    });

    test('a dead page does not count', () async {
      final web = await browser([torn, torn]);
      pdaChat().isLive = (tab) => tab.id != 'tab0';
      expect(NativeChat.tornTabOpen(web), isFalse);
      web.activateTab(1);
      expect(NativeChat.tornTabOpen(web), isTrue);
    });

    test('either side of a split browser counts', () async {
      var web = await browser([other, torn, other]);
      web.updateSplitScreenWidth(1000);
      web.moveTabToOtherGroup(1);
      expect(NativeChat.tornTabOpen(web), isTrue);

      web = await browser([torn, other, other]);
      web.updateSplitScreenWidth(1000);
      web.moveTabToOtherGroup(2);
      expect(NativeChat.tornTabOpen(web), isTrue);
    });

    test('a Torn tab behind the shown ones does not count', () async {
      final web = await browser([other, torn, other]);
      web.updateSplitScreenWidth(1000);
      web.moveTabToOtherGroup(2);
      expect(NativeChat.tornTabOpen(web), isFalse);
    });

    test('a shown tab that is still loading counts', () async {
      pdaChat().isLive = (_) => false;
      pdaChat().isLoading = (_) => true;
      final web = await browser([torn]);
      expect(NativeChat.tornTabOpen(web), isFalse);
      web.browserShowInForeground = true;
      expect(NativeChat.tornTabOpen(web), isTrue);
      expect(NativeChat.tornTabOpen(web, loaded: true), isFalse);
    });

    test('any Torn tab is known, awake or not', () async {
      pdaChat().isLive = (_) => false;
      final web = await browser([other]);
      pdaChat().tornTab.watch(web);
      expect(pdaChat().tornTab.exists.value, isFalse);
      await web.addTab(url: torn, tabUid: 'tabT');
      expect(pdaChat().tornTab.exists.value, isTrue);
      await web.removeTab(position: 1);
      expect(pdaChat().tornTab.exists.value, isFalse);
    });

    test('a shown tab that is not mounted does not count', () async {
      pdaChat().isLive = (_) => false;
      pdaChat().isLoading = NativeChat.tabLoading;
      final web = await browser([torn]);
      web.browserShowInForeground = true;
      expect(NativeChat.tornTabOpen(web), isFalse);
    });

    test('tornTabIndex falls back to the tab made for the chat', () {
      const urls = [other, other, other];
      expect(tornTabIndex(const [other, other, null], [0, 1, 2], made: 2), 2);
      expect(tornTabIndex(urls, [0, 1, 2], made: 2), isNull);
      expect(tornTabIndex(urls, [0, 1, 2]), isNull);
      expect(tornTabIndex(const [torn, other], [0, 1], made: 1), 0);
    });

    test('tornTabIndex prefers a live tab', () {
      const urls = [torn, other, torn];
      expect(tornTabIndex(urls, [0, 1, 2], live: (i) => i == 2), 2);
      expect(tornTabIndex(urls, [0, 1, 2], live: (_) => false), 0);
      expect(tornTabIndex(const [other], [0], live: (_) => true), isNull);
    });

    test('open browser reuses a Torn tab', () {
      const urls = ['https://www.google.com', torn, null, 'https://torn.com/forums.php'];
      expect(tornTabIndex(urls, [3, 0, 1, 2, 3]), 3);
      expect(tornTabIndex(urls, [0, 2, 3, 0, 1, 2, 3]), 3);
      expect(tornTabIndex(urls, [9, 0, 1, 2, 3]), 1);
      expect(tornTabIndex(['https://nottorn.com', 'https://torn.com.evil.net', 'about:blank'], [0, 1, 2]), isNull);
      expect(tornTabIndex(const [], [0]), isNull);
    });
  });

  group('pause', () {
    late WebViewProvider web;
    var live = true;

    void change({required bool torn}) {
      live = torn;
      pdaChat().tornTab.watch(web);
    }

    setUp(() => live = true);

    Future<void> open(WidgetTester tester) async {
      web = (await tester.runAsync(() => browser([torn])))!;
      pdaChat().isLive = (_) => live;
      addTearDown(pdaChat().tornTab.reset);
      pdaChat().tornTab.watch(web);
    }

    testWidgets('comes after the margin and ends at once', (tester) async {
      await open(tester);
      expect(pdaChat().tornTab.missing.value, isFalse);

      change(torn: false);
      await tester.pump(const Duration(seconds: 29));
      expect(pdaChat().tornTab.missing.value, isFalse);
      await tester.pump(const Duration(seconds: 2));
      expect(pdaChat().tornTab.missing.value, isTrue);

      change(torn: true);
      expect(pdaChat().tornTab.missing.value, isFalse);
    });

    testWidgets('coming back restarts the margin', (tester) async {
      await open(tester);

      change(torn: false);
      await tester.pump(const Duration(seconds: 10));
      change(torn: true);
      await tester.pump(const Duration(seconds: 1));
      change(torn: false);
      await tester.pump(const Duration(seconds: 29));
      expect(pdaChat().tornTab.missing.value, isFalse);
      await tester.pump(const Duration(seconds: 2));
      expect(pdaChat().tornTab.missing.value, isTrue);
      change(torn: true);
    });

    testWidgets('a lost live tab keeps the margin with a good session', (tester) async {
      pdaChat().sessionOk = () => true;
      await open(tester);

      change(torn: false);
      await tester.pump(const Duration(seconds: 29));
      expect(pdaChat().tornTab.missing.value, isFalse);
      await tester.pump(const Duration(seconds: 2));
      expect(pdaChat().tornTab.missing.value, isTrue);
      change(torn: true);
    });

    testWidgets('the margin comes from the setting, zero means none', (tester) async {
      pdaChat().tornTab.setGrace(5);
      await open(tester);
      change(torn: false);
      await tester.pump(const Duration(seconds: 4));
      expect(pdaChat().tornTab.missing.value, isFalse);
      await tester.pump(const Duration(seconds: 2));
      expect(pdaChat().tornTab.missing.value, isTrue);
      change(torn: true);

      pdaChat().tornTab.setGrace(0);
      change(torn: false);
      expect(pdaChat().tornTab.missing.value, isTrue);
      change(torn: true);
    });

    testWidgets('no live tab at start pauses without the margin', (tester) async {
      pdaChat().sessionOk = () => true;
      live = false;
      await open(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(pdaChat().tornTab.missing.value, isFalse);
      await tester.pump(const Duration(seconds: 2));
      expect(pdaChat().tornTab.missing.value, isTrue);
      change(torn: true);
    });

    testWidgets('no live tab at start keeps the margin without a session', (tester) async {
      pdaChat().sessionOk = () => false;
      live = false;
      await open(tester);
      await tester.pump(const Duration(seconds: 25));
      expect(pdaChat().tornTab.missing.value, isFalse);
      await tester.pump(const Duration(seconds: 6));
      expect(pdaChat().tornTab.missing.value, isTrue);
      change(torn: true);
    });

    testWidgets('a tab alive within the settle time never pauses', (tester) async {
      pdaChat().sessionOk = () => true;
      live = false;
      await open(tester);
      await tester.pump(const Duration(seconds: 1));
      live = true;
      await tester.pump(const Duration(seconds: 1));
      expect(pdaChat().tornTab.missing.value, isFalse);
      await tester.pump(const Duration(seconds: 5));
      expect(pdaChat().tornTab.missing.value, isFalse);
    });

    testWidgets('opening a window while paused leaves the browser alone', (tester) async {
      await open(tester);
      pdaChat().tornTab.missing.value = true;
      final tabs = web.tabList.length;
      pdaChat().windows.openQuickWindow('dm:1');
      await tester.pump(const Duration(seconds: 5));
      expect(pdaChat().windows.quickWindows.value, ['dm:1']);
      expect(web.browserShowInForeground, isFalse);
      expect(web.tabList.length, tabs);
      pdaChat().windows.closeQuickWindow();
      pdaChat().tornTab.missing.value = false;
    });

    testWidgets('opening the chat page while paused leaves the browser alone', (tester) async {
      await open(tester);
      final key = GlobalKey<NavigatorState>();
      pdaChat().windows.navigatorKey = key;
      addTearDown(() => pdaChat().windows.navigatorKey = null);
      await tester.pumpWidget(
        ChangeNotifierProvider<WebViewProvider>.value(
          value: web,
          child: MaterialApp(navigatorKey: key, home: const SizedBox()),
        ),
      );
      pdaChat().tornTab.missing.value = true;
      final tabs = web.tabList.length;
      unawaited(pdaChat().windows.open(key.currentState!));
      await tester.pump(const Duration(seconds: 5));
      expect(pdaChat().windows.screenOpen.value, isTrue);
      expect(web.browserShowInForeground, isFalse);
      expect(web.tabList.length, tabs);
      key.currentState!.popUntil((route) => route.isFirst);
      await tester.pump();
      pdaChat().tornTab.missing.value = false;
    });

    testWidgets('a tab that wakes ends the pause', (tester) async {
      live = false;
      await open(tester);
      await tester.pump(const Duration(seconds: 31));
      expect(pdaChat().tornTab.missing.value, isTrue);

      live = true;
      await tester.pump(const Duration(seconds: 1));
      expect(pdaChat().tornTab.missing.value, isFalse);
    });
  });

  group('gate', () {
    var taps = 0;

    Future<void> show(WidgetTester tester) async {
      taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ChatPausedGate(
                    child: Scaffold(
                      body: TextButton(onPressed: () => taps++, child: const Text('page')),
                    ),
                  ),
                ),
              ),
              child: const Text('chat'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('chat'));
      await tester.pumpAndSettle();
    }

    testWidgets('blocks the page behind the card', (tester) async {
      await show(tester);
      await tester.tap(find.text('page'));
      expect(taps, 1);

      pdaChat().tornTab.missing.value = true;
      await tester.pump();
      await tester.tap(find.text('page'), warnIfMissed: false);
      expect(taps, 1);

      pdaChat().tornTab.missing.value = false;
      await tester.pump();
      await tester.tap(find.text('page'));
      expect(taps, 2);
    });

    testWidgets('close chat only closes it', (tester) async {
      final web = (await tester.runAsync(() => browser([other])))!;
      pdaChat().tornTab.watch(web);
      await show(tester);
      pdaChat().tornTab.missing.value = true;
      await tester.pump();
      await tester.tap(find.text('Close chat'));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(find.text('chat'), findsOneWidget);
      expect(web.browserShowInForeground, isFalse);
      expect(web.tabList.length, 1);
      pdaChat().tornTab.reset();
    });
  });

  group('background', () {
    testWidgets('does not count as losing the tab', (tester) async {
      final web = (await tester.runAsync(() => browser([torn])))!;
      pdaChat().isLive = (_) => false;
      addTearDown(pdaChat().tornTab.reset);
      pdaChat().tornTab.watch(web);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 20));
      expect(pdaChat().tornTab.missing.value, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });

    testWidgets('a chat that is off never pauses', (tester) async {
      final web = (await tester.runAsync(() => browser([torn])))!;
      pdaChat().isLive = (_) => false;
      pdaChat().session.keyValid.value = false;
      addTearDown(pdaChat().tornTab.reset);
      pdaChat().tornTab.watch(web);
      await tester.pump(const Duration(seconds: 20));
      expect(pdaChat().tornTab.missing.value, isFalse);
    });
  });

  group('touch', () {
    test('never goes out while paused', () {
      var sent = 0;
      pdaChat().sendTouch = () async => sent++;
      pdaChat().tornTab.missing.value = true;
      pdaChat().touch();
      expect(sent, 0);
      pdaChat().tornTab.missing.value = false;
      pdaChat().touch();
      expect(sent, 1);
    });

    testWidgets('a tap touches, a scroll does not', (tester) async {
      var sent = 0;
      pdaChat().sendTouch = () async => sent++;
      await tester.pumpWidget(
        MaterialApp(
          home: ChatTaps(
            child: ListView(children: [for (var i = 0; i < 50; i++) SizedBox(height: 60, child: Text('row $i'))]),
          ),
        ),
      );
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(sent, 0);
      await tester.tap(find.text('row 6'));
      expect(sent, 1);
    });
  });
}
