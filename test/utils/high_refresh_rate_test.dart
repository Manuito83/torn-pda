import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/utils/sembast_db.dart';
import 'package:torn_pda/utils/shared_prefs.dart';

import '../chat/chat_fakes.dart';

void main() {
  useTempPathProvider();
  const key = 'pda_highRefreshRateEnabled';

  setUp(() async {
    await PrefsDatabase.remove(key);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    await PrefsDatabase.close();
  });

  test(
    'Android defaults to high refresh without writing a user preference',
    () async {
      expect(await Prefs().getHighRefreshRateEnabled(), isTrue);
      expect(await PrefsDatabase.containsKey(key), isFalse);
    },
  );

  test('Android respects an existing opt-out after restart', () async {
    await PrefsDatabase.setBool(key, false);
    await PrefsDatabase.close();
    expect(await Prefs().getHighRefreshRateEnabled(), isFalse);
  });

  test('iOS keeps its default and can still opt in', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(await Prefs().getHighRefreshRateEnabled(), isFalse);
    await Prefs().setHighRefreshRateEnabled(true);
    expect(await Prefs().getHighRefreshRateEnabled(), isTrue);
  });
}
