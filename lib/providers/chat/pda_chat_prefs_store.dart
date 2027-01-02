import 'dart:async';
import 'dart:convert';

import 'package:provider/provider.dart';
import 'package:torn_pda/main.dart' show navigatorKey;
import 'package:torn_pda/providers/chat/chat_prefs.dart';
import 'package:torn_pda/providers/chat/chat_prefs_store.dart';
import 'package:torn_pda/torn-pda-native/auth/native_user_provider.dart';
import 'package:torn_pda/utils/background_prefs.dart';
import 'package:torn_pda/utils/sembast_db.dart';

class PdaChatPrefsStore extends ChatPrefsStore {
  const PdaChatPrefsStore();

  @override
  Future<bool> getBool(String key, bool defaultValue) => PrefsDatabase.getBool(key, defaultValue);

  @override
  Future<void> setBool(String key, bool value) async {
    await PrefsDatabase.setBool(key, value);
    if (key != ChatPrefs.dmPushKey) return;
    // Background isolates read it from SharedPreferences
    await BackgroundPrefs().setTornChatDmPush(value);
    navigatorKey.currentContext?.read<NativeUserProvider>().registerPushToken().ignore();
  }

  @override
  Future<int> getInt(String key, int defaultValue) => PrefsDatabase.getInt(key, defaultValue);

  @override
  Future<void> setInt(String key, int value) => PrefsDatabase.setInt(key, value);

  @override
  Future<double> getDouble(String key, double defaultValue) => PrefsDatabase.getDouble(key, defaultValue);

  @override
  Future<void> setDouble(String key, double value) => PrefsDatabase.setDouble(key, value);

  @override
  Future<String> getString(String key, String defaultValue) => PrefsDatabase.getString(key, defaultValue);

  @override
  Future<void> setString(String key, String value) => PrefsDatabase.setString(key, switch (key) {
    'pda_nativeChatInbox' => withoutHubInbox(value),
    'pda_nativeChatDrafts' => withoutHubDrafts(value),
    _ => value,
  });

  @override
  Future<List<String>> getStringList(String key, List<String> defaultValue) =>
      PrefsDatabase.getStringList(key, defaultValue);

  @override
  Future<void> setStringList(String key, List<String> value) => PrefsDatabase.setStringList(key, value);
}

/// Hub previews must not outlive the browser session.
String withoutHubInbox(String raw) {
  if (!raw.contains('hub:')) return raw;
  try {
    final data = jsonDecode(raw) as Map;
    (data['rooms'] as List).removeWhere((r) => (r['id'] as String).startsWith('hub:'));
    for (final key in ['last', 'unread']) {
      (data[key] as Map).removeWhere((id, _) => (id as String).startsWith('hub:'));
    }
    return jsonEncode(data);
  } catch (_) {
    return '';
  }
}

String withoutHubDrafts(String raw) {
  if (!raw.contains('hub:')) return raw;
  try {
    final drafts = jsonDecode(raw) as Map;
    drafts.removeWhere((id, _) => (id as String).startsWith('hub:'));
    return jsonEncode(drafts);
  } catch (_) {
    return '{}';
  }
}
