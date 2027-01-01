import 'package:torn_pda/utils/user_helper.dart';
import 'package:torn_pda/utils/sembast_db.dart';

import 'hub_client.dart';

/// Only the chosen hostname and server-confirmed workspace ID are persisted.
class HubLink {
  HubLink(this.player, this.faction);
  final int player;
  final int faction;
  String get key => 'hubChat.$player.$faction';
  bool get current => player == UserHelper.playerId && faction == UserHelper.factionId;

  Future<String> host() async => (await PrefsDatabase.getString(key, '')).split('|').first;

  static Future<HubSession?> restore(int player) async {
    final link = HubLink(player, UserHelper.factionId);
    if (!link.current || link.faction <= 0) return null;
    final saved = (await PrefsDatabase.getString(link.key, '')).split('|');
    if (!link.current || saved.length != 2 || !validHubHost(saved.first)) return null;
    return HubSession.web(saved.first, player, link.faction, () => link.current, tenant: saved.last);
  }

  Future<void> connect(String host) async {
    final session = HubSession.web(host, player, faction, () => current);
    await session.sync();
    if (!current) throw StateError('Account changed');
    await PrefsDatabase.setString(key, '$host|${session.tenant}');
  }

  Future<void> disconnect() => PrefsDatabase.setString(key, '');
}
