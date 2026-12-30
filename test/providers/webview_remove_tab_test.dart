import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/utils/shared_prefs.dart';

/// Tests for tabs that change while [WebViewProvider.removeTab] waits for the stack animation
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('remove_tab_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
    tempDir.deleteSync(recursive: true);
  });

  setUp(() async {
    await Prefs().setWebViewSecondaryTabs('{"tabsSave":[]}');
    await Prefs().setWebViewMainTab('{"tabsSave":[]}');
    await Prefs().setSplitBrowsersLayout('');
    await Prefs().setWebViewLastActiveTab(0);
  });

  Future<WebViewProvider> build() async {
    final p = WebViewProvider();
    for (var i = 0; i < 3; i++) {
      await p.addTab(url: 'https://www.torn.com/page$i.php', tabUid: 'tab$i');
    }
    p.activateTab(2);
    return p;
  }

  List<String> ids(WebViewProvider p) => [for (final t in p.tabList) t.id];

  test('closing the last tab shows the one before it', () async {
    final p = await build();

    await p.removeTab(position: 2);

    expect(ids(p), ['tab0', 'tab1']);
    expect(p.currentTab, 1);
  });

  test('a tab opened during the close stays active', () async {
    final p = await build();

    final closing = p.removeTab(position: 2);
    await p.addTab(url: 'https://www.torn.com/page3.php', tabUid: 'tab3');
    p.activateTab(3);
    await closing;

    expect(ids(p), ['tab0', 'tab1', 'tab3']);
    expect(p.tabList[p.currentTab].id, 'tab3');
  });

  test('closing the same tab twice removes only that tab', () async {
    final p = await build();

    await Future.wait([p.removeTab(position: 2), p.removeTab(position: 2)]);

    expect(ids(p), ['tab0', 'tab1']);
    expect(p.currentTab, 1);
  });

  test('closing a tab behind the last one keeps the last one active', () async {
    final p = await build();

    await p.removeTab(position: 1);

    expect(ids(p), ['tab0', 'tab2']);
    expect(p.tabList[p.currentTab].id, 'tab2');
  });
}
