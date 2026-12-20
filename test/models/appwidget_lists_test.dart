import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/appwidget/appwidget_lists.dart';

void main() {
  test('events unread when in v1 newevents', () {
    final newIds = appWidgetNewIds({
      '9001': {'timestamp': 1795782288, 'event': 'You were hospitalized', 'seen': 0},
    });
    final events = appWidgetEvents([
      {'id': '9001', 'timestamp': 1795782288, 'event': 'You were hospitalized'},
      {'id': '9000', 'timestamp': 1795780000, 'event': 'Player1 &amp; Player2 <a href="x">traded</a>'},
    ], newIds: newIds);

    expect(events!.map((e) => e['unread']), [true, false]);
    expect(events[1]['text'], 'Player1 & Player2 traded');
  });

  test('empty v1 newevents comes as a list', () {
    expect(appWidgetNewIds([]), isEmpty);
  });

  test('messages are unread until seen', () {
    final messages = appWidgetMessages([
      {
        'id': 12,
        'sender': {'id': 4, 'name': 'Player1'},
        'timestamp': 1795782000,
        'topic': 'Loan',
        'type': 'User message',
        'seen': false,
        'read': false,
      },
      {'id': 11, 'sender': null, 'timestamp': 1795781000, 'topic': 'News', 'seen': true, 'read': false},
    ]);

    expect(messages![0], {'id': '12', 'timestamp': 1795782000, 'sender': 'Player1', 'title': 'Loan', 'unread': true});
    expect(messages[1]['sender'], '');
    expect(messages[1]['unread'], false);
  });

  test('the counter sees messages that do not fit in the list', () {
    final messages = [
      for (var id = 60; id > 0; id--) {'id': id, 'timestamp': id, 'topic': 'Hi', 'seen': id <= 20},
    ];

    expect(appWidgetUnseenCount(messages), 40);
    expect(appWidgetMessages(messages)!.length, 25);
  });

  test('selection error keeps the last list', () {
    expect(appWidgetEvents({'code': 16, 'error': 'Access level'}, newIds: {}), isNull);
    expect(appWidgetMessages(null), isNull);
    expect(appWidgetUnseenCount({'code': 16, 'error': 'Access level'}), isNull);
  });

  test('log rows from the swagger shape', () {
    final logs = appWidgetLogs([
      {
        'id': 'aZ09',
        'timestamp': 1795782288,
        'details': {'id': 5410, 'title': 'Item market buy', 'category': 'Item market'},
        'data': {'items': []},
        'params': {},
      },
    ]);

    expect(logs, [
      {'id': 'aZ09', 'timestamp': 1795782288, 'title': 'Item market buy'},
    ]);
  });
}
