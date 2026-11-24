import 'dart:async';

import 'package:bot_toast/bot_toast.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/widgets/chat/chat_overlay.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';
import 'package:torn_pda/widgets/webviews/split_divider.dart';

import 'chat_fakes.dart';

void main() {
  useTempPathProvider();

  late WebViewProvider web;
  var live = true;

  setUp(() async {
    await Prefs().setWebViewSecondaryTabs('{"tabsSave":[]}');
    await Prefs().setWebViewMainTab('{"tabsSave":[]}');
    await Prefs().setSplitBrowsersLayout('');
    await Prefs().setWebViewLastActiveTab(0);
    pdaChat().tornTab.reset();
    pdaChat().prefs.inAppEnabled = true;
    pdaChat().session.keyValid.value = true;
    live = true;
  });

  tearDown(() {
    pdaChat().windows.bigWindow.value = null;
    pdaChat().windows.quickWindows.value = const [];
    pdaChat().tornTab.reset();
    pdaChat().isLive = NativeChat.tabAlive;
  });

  Future<GlobalKey<NavigatorState>> start(WidgetTester tester) async {
    web = (await tester.runAsync(() async {
      final provider = WebViewProvider()..splitScreenPosition = WebViewSplitPosition.left;
      await provider.addTab(url: 'https://www.torn.com/index.php', tabUid: 'tab0');
      return provider;
    }))!;
    pdaChat().isLive = (_) => live;
    pdaChat().tornTab.watch(web);
    final key = GlobalKey<NavigatorState>();
    pdaChat().windows.navigatorKey = key;
    addTearDown(() => pdaChat().windows.navigatorKey = null);
    await tester.pumpWidget(
      ChangeNotifierProvider<WebViewProvider>.value(
        value: web,
        child: MaterialApp(
          navigatorKey: key,
          navigatorObservers: [BotToastNavigatorObserver()],
          builder: BotToastInit(),
          home: const SizedBox(),
        ),
      ),
    );
    return key;
  }

  testWidgets('from the windows, they stay where they are', (tester) async {
    final key = await start(tester);
    pdaChat().windows.openQuickWindow('faction');
    pdaChat().windows.openBigWindow();
    pdaChat().windows.setBigWindowRoom('global');
    final bigWindow = pdaChat().windows.bigWindow.value;
    key.currentState!.push(MaterialPageRoute<void>(builder: (_) => const SizedBox()));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    unawaited(pdaChat().tornTab.openBrowser(keepChat: true));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(pdaChat().windows.quickWindows.value, ['faction']);
    expect(pdaChat().windows.bigWindow.value, same(bigWindow));
    expect(key.currentState!.canPop(), isFalse);
    expect(web.browserShowInForeground, isTrue);
    pdaChat().windows.closeQuickWindow();
    pdaChat().windows.closeBigWindow();
  });

  testWidgets('the bubble steps off a split divider', (tester) async {
    pdaChat().prefs
      ..introSeen = true
      ..bubbleSpot = ['0.5', '0.5', '0'];
    final split = ValueNotifier<double?>(null);
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ChangeNotifierProvider<WebViewProvider>(
        create: (_) => WebViewProvider(),
        child: MaterialApp(
          navigatorKey: key,
          navigatorObservers: [BotToastNavigatorObserver(), pdaChat().windows.rootWatch],
          builder: (context, child) => Stack(
            children: [
              BotToastInit()(context, child),
              ChatOverlay(navigatorKey: key),
            ],
          ),
          home: ValueListenableBuilder<double?>(
            valueListenable: split,
            builder: (context, left, _) => left == null
                ? const SizedBox()
                : Row(
                    children: [
                      SizedBox(width: left),
                      SplitDivider(width: 800, ratio: 0.4, onRatioChanged: (_) {}),
                      const Expanded(child: SizedBox()),
                    ],
                  ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    Rect head() => Rect.fromCenter(center: tester.getCenter(find.byIcon(Icons.forum_rounded)), width: 48, height: 48);
    final free = head();
    final shared = tester.element(find.byType(ChatOverlay)).read<WebViewProvider>().splitDividerRect;

    split.value = free.center.dx - 2;
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final divider = shared.value!;
    expect(divider, Rect.fromLTWH(free.center.dx - 2, 0, kSplitDividerWidth, 600));
    final moved = head();
    expect(moved.right <= divider.left || moved.left >= divider.right, isTrue);
    expect(moved.top, free.top);

    split.value = null;
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(shared.value, isNull);
    expect(head(), free);
  });
}
