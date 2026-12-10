import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sembast/sembast.dart';
import 'package:torn_pda/models/faction/faction_model.dart';
import 'package:torn_pda/providers/api/api_caller.dart';
import 'package:torn_pda/providers/player_notes_controller.dart';
import 'package:torn_pda/providers/spies_controller.dart';
import 'package:torn_pda/providers/user_controller.dart';
import 'package:torn_pda/providers/war_controller.dart';
import 'package:torn_pda/utils/sembast_db.dart';
import 'package:torn_pda/utils/shared_prefs.dart';

import '../chat/chat_fakes.dart' show useTempPathProvider;

const _warFactionsKey = 'pda_warFactions';

Map<String, dynamic> _member(int id) => {
  "memberId": id,
  "name": "Player$id",
  "level": 50,
  "days_in_faction": 100,
  "lastUpdated": 1765370000000,
  "last_action": {"status": "Offline", "timestamp": 1765360000, "relative": "3 hours ago"},
  "status": {"description": "Okay", "details": "", "state": "Okay", "color": "green", "until": 0},
  "position": "Member",
};

FactionModel _faction(int members) => FactionModel.fromJson({
  "ID": 1,
  "name": "Enemy",
  "members": {for (var i = 1; i <= members; i++) "$i": _member(i)},
});

/// Torn v2 user profile for any id, with life set to the id so the test can see who was updated.
http.Response _profile(http.Request request) {
  final id = int.parse(request.url.queryParameters['id']!);
  return http.Response(
    jsonEncode({
      "profile": {
        "id": id,
        "name": "Player$id",
        "level": 60,
        "property": {"id": 1, "name": "Shack"},
        "life": {"current": id, "maximum": 7500},
        "status": {"description": "Okay", "details": "", "state": "Okay", "color": "green", "until": 0},
        "last_action": {"status": "Online", "timestamp": 1765370000, "relative": "0 minutes ago"},
      },
      "icons": [],
    }),
    200,
  );
}

/// No war notifications are pending, so WarController.assessPendingNotifications has nothing to do.
class _NoPendingNotifications extends FlutterLocalNotificationsPlatform {
  @override
  Future<List<PendingNotificationRequest>> pendingNotificationRequests() async => [];
}

void main() {
  useTempPathProvider();
  setUpAll(() => FlutterLocalNotificationsPlatform.instance = _NoPendingNotifications());

  late List<int> warWrites;
  void Function(int profileRequest)? onProfileRequest;
  var profileRequests = 0;
  late Database db;
  final store = StoreRef<String, dynamic>('app_preferences');
  void onChanges(Transaction txn, List<RecordChange<dynamic, dynamic>> changes) {
    for (final change in changes) {
      if (change.ref.key == _warFactionsKey) warWrites.add(DateTime.now().millisecondsSinceEpoch);
    }
  }

  setUp(() async {
    await PrefsDatabase.clearAll();
    db = await PrefsDatabase.database;
    warWrites = [];
    profileRequests = 0;
    onProfileRequest = null;
    store.addOnChangesListener(db, onChanges);
    Get.put(UserController()..apiKey = 'testKey');
    Get.put(PlayerNotesController());
    Get.put(SpiesController());
    Get.put(
      ApiCallerController(
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/user')) {
            onProfileRequest?.call(++profileRequests);
            return _profile(request);
          }
          return http.Response('{"error":{"code":2,"error":"Incorrect key"}}', 200);
        }),
      ),
    );
  });

  tearDown(() {
    store.removeOnChangesListener(db, onChanges);
    Get.delete<ApiCallerController>(force: true);
    Get.delete<UserController>(force: true);
    Get.delete<PlayerNotesController>(force: true);
    Get.delete<SpiesController>(force: true);
  });

  Future<void> drainWrites() => PrefsDatabase.getString('drain', '');

  WarController warWith(int members) {
    final war = WarController(initWithIntegrity: false)..factions = [_faction(members)];
    // The war page builds the card list before a full update can start
    war.membersShown(offlineSelector: 0, okayRedFilterActive: 0, countryFilterActive: false, abroadFilterActive: 0);
    return war;
  }

  Future<Map<String, Member?>> savedMembers() async =>
      (await Prefs().getWarFactions()).map(factionModelFromJson).single.members!;

  test('full update persists every member without rewriting the record once per member', () async {
    const members = 20;
    final war = warWith(members);

    final result = await war.updateAllMembersFull();
    await drainWrites();

    expect(result, [members, members]);
    final saved = await savedMembers();
    for (var i = 1; i <= members; i++) {
      expect(saved["$i"]!.lifeCurrent, i, reason: 'member $i');
    }
    // Before batching this was members + 1 writes of the whole faction record.
    // Now: the integrity check save, the final flush and at most one save per 10 s interval.
    expect(warWrites.length, lessThanOrEqualTo(3));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('stopping a full update still persists the members already updated', () async {
    const members = 20;
    final war = warWith(members);
    onProfileRequest = (n) {
      if (n == 10) war.stopUpdate();
    };

    final result = await war.updateAllMembersFull();
    await drainWrites();

    expect(result[1], inInclusiveRange(1, members - 1));
    final saved = await savedMembers();
    for (final entry in war.factions.single.members!.entries) {
      expect(saved[entry.key]!.lifeCurrent, entry.value!.lifeCurrent, reason: 'member ${entry.key}');
    }
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('a single card update still saves right away', () async {
    final war = warWith(3);

    final ok = await war.updateSingleMemberFull(war.factions.single.members!["2"]!);
    await drainWrites();

    expect(ok, isTrue);
    expect(warWrites, hasLength(1));
    expect((await savedMembers())["2"]!.lifeCurrent, 2);
  }, timeout: const Timeout(Duration(minutes: 1)));
}
