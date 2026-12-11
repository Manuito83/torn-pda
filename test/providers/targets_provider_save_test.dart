import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sembast/sembast.dart';
import 'package:torn_pda/models/chaining/target_model.dart';
import 'package:torn_pda/providers/api/api_caller.dart';
import 'package:torn_pda/providers/targets_provider.dart';
import 'package:torn_pda/providers/user_controller.dart';
import 'package:torn_pda/utils/sembast_db.dart';
import 'package:torn_pda/utils/shared_prefs.dart';

import '../chat/chat_fakes.dart' show useTempPathProvider;

const _targetsKey = 'pda_targetsList';

/// Torn v1 user profile, with the level set from the id so the test can see who was updated.
Map<String, dynamic> _profile(int id, {int level = 1}) => {
      "player_id": id,
      "name": "Player$id",
      "level": level,
      "signup": "2015-03-01 10:00:00",
      "life": {"current": 100, "maximum": 100},
      "job": {"position": "None", "company_id": 0, "company_name": "", "company_type": 0},
      "faction": {"position": "None", "faction_id": 0, "days_in_faction": 0, "faction_name": "None", "faction_tag": ""},
      "married": {"spouse_id": 0, "spouse_name": "", "duration": 0},
      "states": {"hospital_timestamp": 0, "jail_timestamp": 0},
      "status": {"description": "Okay", "details": "", "state": "Okay", "color": "green", "until": 0},
      "last_action": {"status": "Offline", "timestamp": 1765360000, "relative": "3 hours ago"},
    };

void main() {
  useTempPathProvider();

  late List<int> targetWrites;
  late Database db;
  final store = StoreRef<String, dynamic>('app_preferences');
  void onChanges(Transaction txn, List<RecordChange<dynamic, dynamic>> changes) {
    for (final change in changes) {
      if (change.ref.key == _targetsKey) targetWrites.add(DateTime.now().millisecondsSinceEpoch);
    }
  }

  final api = MockClient((request) async {
    final match = RegExp(r'/user/(\d+)$').firstMatch(request.url.path);
    if (match != null && request.url.queryParameters['selections'] == 'profile,discord') {
      final id = int.parse(match.group(1)!);
      return http.Response(jsonEncode(_profile(id, level: id)), 200);
    }
    if (request.url.queryParameters['selections'] == 'attacks') return http.Response('{"attacks":{}}', 200);
    return http.Response('{"error":{"code":2,"error":"Incorrect key"}}', 200);
  });

  setUp(() async {
    await PrefsDatabase.clearAll();
    db = await PrefsDatabase.database;
    Get.put(UserController()..apiKey = 'testKey');
    Get.put(ApiCallerController());
  });

  tearDown(() {
    store.removeOnChangesListener(db, onChanges);
    Get.delete<ApiCallerController>(force: true);
    Get.delete<UserController>(force: true);
  });

  /// A provider restored from [count] saved targets, all at level 1.
  Future<TargetsProvider> providerWith(int count) async {
    await Prefs().setTargetsList([for (var i = 1; i <= count; i++) targetModelToJson(TargetModel.fromJson(_profile(i)))]);
    final provider = TargetsProvider();
    while (provider.allTargets.length < count) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    targetWrites = [];
    store.addOnChangesListener(db, onChanges);
    return provider;
  }

  Future<Map<int, int?>> savedLevels() async => {
        for (final t in (await Prefs().getTargetsList()).map(targetModelFromJson)) t.playerId!: t.level,
      };

  test('updating all targets persists every target without rewriting the list once per target', () async {
    const count = 20;
    await http.runWithClient(() async {
      final provider = await providerWith(count);

      final result = await provider.updateAllTargets();

      expect(result.numberSuccessful, count);
    }, () => api);

    expect(await savedLevels(), {for (var i = 1; i <= count; i++) i: i});
    // Before batching this was one write of the whole list per target.
    // Now: the final save and at most one save per 10 s interval.
    expect(targetWrites.length, lessThanOrEqualTo(2));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('a single target update still saves right away', () async {
    await http.runWithClient(() async {
      final provider = await providerWith(3);

      final ok = await provider.updateTarget(
        targetToUpdate: provider.allTargets[1],
        attacks: await provider.getAttacks(),
      );

      expect(ok, isTrue);
    }, () => api);

    expect(targetWrites, hasLength(1));
    expect((await savedLevels())[2], 2);
  }, timeout: const Timeout(Duration(minutes: 1)));
}
