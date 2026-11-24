import 'dart:async';

import 'package:torn_pda/providers/chat/chat_prefs.dart';
import 'package:torn_pda/providers/chat/chat_prefs_store.dart';
import 'package:torn_pda/utils/background_prefs.dart';
import 'package:torn_pda/utils/sembast_db.dart';

class PdaChatPrefsStore extends ChatPrefsStore {
  const PdaChatPrefsStore();

  @override
  Future<bool> getBool(String key, bool defaultValue) => PrefsDatabase.getBool(key, defaultValue);

  @override
  Future<void> setBool(String key, bool value) async {
    await PrefsDatabase.setBool(key, value);
    // Background isolates read it from SharedPreferences
    if (key == ChatPrefs.dmPushKey) await BackgroundPrefs().setTornChatDmPush(value);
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
  Future<void> setString(String key, String value) => PrefsDatabase.setString(key, value);

  @override
  Future<List<String>> getStringList(String key, List<String> defaultValue) =>
      PrefsDatabase.getStringList(key, defaultValue);

  @override
  Future<void> setStringList(String key, List<String> value) => PrefsDatabase.setStringList(key, value);
}
