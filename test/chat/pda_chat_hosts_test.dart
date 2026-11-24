import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:torn_pda/models/chat/chat_links.dart';
import 'package:torn_pda/providers/api/api_caller.dart';
import 'package:torn_pda/providers/chat/pda_chat_hosts.dart';
import 'package:torn_pda/widgets/chat/chat_scope.dart';

import 'chat_fakes.dart';

final _now = DateTime.utc(2026, 10, 14, 12);

Map<String, dynamic> _member(int id, String action, int ago, String state) => {
  'id': id,
  'name': 'Member$id',
  'position': 'Member',
  'level': 50,
  'days_in_faction': 100,
  'is_revivable': true,
  'is_on_wall': false,
  'is_in_oc': false,
  'has_early_discharge': false,
  'last_action': {'status': action, 'timestamp': _now.millisecondsSinceEpoch ~/ 1000 - ago, 'relative': 'x'},
  'status': {'description': state, 'details': null, 'state': state, 'color': 'green', 'until': null},
  'revive_setting': 'Everyone',
};

void main() {
  test('own faction members come from /v2/faction/members', () async {
    final api = FakeApiCaller(
      (url) => {
        'members': [_member(2, 'Online', 10, 'Okay'), _member(3, 'Idle', 60, 'Hospital')],
      },
    );
    Get.put<ApiCallerController>(api);
    addTearDown(resetTestChat);
    final members = (await const PdaChatApiHost().fetchFactionMembers(ChatLink.ownFaction))!;
    expect(api.urls.single.path, '/v2/faction/members');
    expect(members.map((m) => (m.id, m.name, m.lastAction.status, m.status.state, m.status.details, m.status.until)), [
      (2, 'Member2', 'Online', 'Okay', '', 0),
      (3, 'Member3', 'Idle', 'Hospital', '', 0),
    ]);
  });

  test('company rows carry the employee status', () async {
    Get.put<ApiCallerController>(
      FakeApiCaller(
        (_) => {
          'company_employees': {
            '11': {
              'name': 'Ann',
              'position': 'Director',
              'days_in_company': 3,
              'wage': 100,
              'manual_labor': 1,
              'intelligence': 1,
              'endurance': 1,
              'effectiveness': <String, dynamic>{},
              'last_action': {'status': 'Online', 'timestamp': 1760000000, 'relative': 'x'},
              'status': {
                'description': 'In hospital for 2 mins',
                'details': '',
                'state': 'Hospital',
                'color': 'red',
                'until': 1760000120,
              },
            },
            '12': {
              'name': 'Ben',
              'position': 'Clerk',
              'days_in_company': 3,
              'wage': 100,
              'manual_labor': 1,
              'intelligence': 1,
              'endurance': 1,
              'effectiveness': <String, dynamic>{},
              'last_action': {'status': 'Offline', 'timestamp': 1760000000, 'relative': 'x'},
              'status': {'description': 'Okay', 'details': '', 'state': 'Okay', 'color': 'green', 'until': 0},
            },
          },
        },
      ),
    );
    addTearDown(resetTestChat);
    final rows = (await chatRuntime().api.roster('company'))!;
    expect(rows.map((r) => (r.$1.id, r.$1.playerStatus?.state, r.$1.playerStatus?.until?.millisecondsSinceEpoch)), [
      (11, 'Hospital', 1760000120000),
      (12, 'Okay', null),
    ]);
  });
}
