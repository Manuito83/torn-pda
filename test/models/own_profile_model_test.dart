import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/profile/own_profile_misc.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart';
import 'package:torn_pda/providers/api/api_v2_calls.dart';

Map<String, dynamic> bar(int current, int maximum) => {
  'current': current,
  'maximum': maximum,
  'increment': 5,
  'interval': 600,
  'ticktime': 120,
  'fulltime': 3000,
};

Map<String, dynamic> goodProfile() => {
  'rank': 'Champion',
  'level': 80,
  'age': 4000,
  'player_id': 1,
  'name': 'Someone',
  'server_time': 1766390000,
  'money_onhand': 5000,
  'life': bar(100, 5000),
  'energy': bar(50, 150),
  'nerve': bar(20, 60),
  'happy': bar(4000, 5000),
  'status': {'description': 'Okay', 'details': '', 'state': 'Okay', 'color': 'green', 'until': 0},
  'job': {'job': 'Director', 'position': 'Director', 'company_id': 3, 'company_name': 'Oil', 'company_type': 28},
  'faction': {
    'position': 'Leader',
    'faction_id': 9,
    'days_in_faction': 10,
    'faction_name': 'Fact',
    'faction_tag': 'FCT',
  },
  'cooldowns': {'drug': 100, 'medical': 0, 'booster': 200},
  'networth': {'wallet': 5000, 'total': 120000, 'parsetime': 0.05, 'timestamp': 1766380000},
  'travel': {
    'destination': 'Torn',
    'timestamp': 1766300000,
    'departed': 1766290000,
    'time_left': 0,
    'method': 'Airstrip',
  },
  'events': {
    'a': {'timestamp': 1766380001, 'event': 'First'},
    'b': {'timestamp': 1766380002, 'event': 'Second'},
  },
  'icons': {'icon6': 'Male', 'icon3': 'Donator'},
};

void main() {
  late List<String> reported;
  late Map<String, dynamic> json;
  OwnProfileExtended parse(Map<String, dynamic> json) =>
      OwnProfileExtended.fromJson(json, onBadField: (field, type) => reported.add('$field $type'));

  setUp(() {
    reported = [];
    json = jsonDecode(jsonEncode(goodProfile()));
  });

  test('good data stays as it came', () {
    final source = goodProfile();
    final profile = parse(source);
    final result = jsonDecode(jsonEncode(profile.toJson())) as Map<String, dynamic>;

    for (final key in source.keys.toSet().difference({'events', 'icons'})) {
      expect(result[key], source[key], reason: key);
    }
    expect(profile.events!.map((event) => event.event), ['First', 'Second']);
    expect(profile.icons.icon3, 'Donator');
    expect(profile.hasSharedFields, true);
    expect(reported, isEmpty);
  });

  test('a bad field only loses itself', () {
    json['energy']['current'] = '50';
    json['nerve']['maximum'] = 'lots';
    json['networth']['wallet'] = <String, dynamic>{};
    final profile = parse(json);

    expect(profile.energy!.current, 50);
    expect(profile.nerve!.maximum, null);
    expect(profile.nerve!.current, 20);
    expect(profile.nerve!.isComplete, false);
    expect(profile.networth!['wallet'], null);
    expect(profile.networth!['total'], 120000);
    expect(reported, ['energy.current String', 'nerve.maximum String', 'networth.wallet Map']);
  });

  test('a bad block only loses itself', () {
    json['travel'] = [];
    json['cooldowns'] = 'none';
    json['icons'] = 5;
    final profile = parse(json);

    expect(profile.travel, null);
    expect(profile.cooldowns, null);
    expect(profile.icons, null);
    expect(profile.energy!.current, 50);
    expect(profile.hasSharedFields, false);
  });

  test('idle players get icons as a list', () {
    final profile = parse(json..['icons'] = []);
    expect(profile.icons.icon3, null);
    expect(reported, isEmpty);
  });

  test('bad events are left out', () {
    json['events']['a']['timestamp'] = null;
    json['events']['c'] = 'broken';
    final profile = parse(json);

    expect(profile.events!.single.event, 'Second');
  });

  group('messages inside misc', () {
    List<TornMessage>? messages(dynamic node) => ApiCallsV2.parseProfileMisc({'messages': node})!.messages;

    test('bad ones are left out and the order stays', () {
      final result = messages([
        {
          'id': 79,
          'sender': {'id': 4, 'name': 'Friend'},
          'timestamp': 1766380004,
          'topic': 'Hi',
          'type': 'User message',
          'seen': true,
          'read': false,
        },
        {'id': 78, 'topic': 'No date'},
        {'timestamp': 1766380002, 'topic': 'No id'},
        {'id': '77', 'sender': null, 'timestamp': '1766380001', 'topic': 12},
      ])!;

      expect(result.map((message) => message.id), ['79', '77']);
      expect(result.first.name, 'Friend');
      expect(result.first.title, 'Hi');
      expect(result.first.seen, true);
      expect(result.first.read, false);
      expect(result.last.name, null);
      expect(result.last.timestamp, 1766380001);
    });

    test('an error is not an empty inbox', () {
      expect(messages([]), isEmpty);
      expect(messages({'code': 16, 'error': 'Access level'}), isNull);
      expect(messages(null), isNull);
    });
  });

  test('misc keeps the blocks that are fine', () {
    final misc = OwnProfileMisc.fromJson({
      'education': {
        'complete': [1, '2', null],
        'current': 'maths',
      },
      'battlestats': {
        'strength': {'value': '1000', 'modifiers': []},
        'defense': null,
        'speed': [],
        'dexterity': {'value': 500, 'modifiers': []},
        'total': 1500,
      },
      'money': 'rich',
      'workstats': {'manual_labor': 10, 'intelligence': 'x', 'endurance': 30.0},
      'skills': [
        {'slug': 'racing', 'level': 5.5},
        'broken',
      ],
    });

    // Not the same as having no course
    expect(misc.education, null);
    expect(misc.battleStats!.strength!.value, 1000);
    expect(misc.battleStats!.speed, null);
    expect(misc.battleStats!.dexterity!.value, 500);
    expect(misc.money, null);
    expect(misc.workStats!.manualLabor, 10);
    expect(misc.workStats!.intelligence, null);
    expect(misc.workStats!.endurance, 30);
    expect(misc.skills!.skillList!.single.slug, 'racing');
  });
}
