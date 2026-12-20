import 'package:torn_pda/models/chat/chat_html_text.dart';
import 'package:torn_pda/models/json_values.dart';

const String logsAccessLevelError = 'access_level';
const int appWidgetListLimit = 25;

/// Ids of v1 unread events
Set<String> appWidgetNewIds(dynamic node) => node is Map ? node.keys.map((id) => '$id').toSet() : {};

/// Null if not a list
List<Map<String, Object>>? appWidgetEvents(dynamic events, {required Set<String> newIds}) {
  if (events is! List) return null;
  return [
    for (final event in events.whereType<Map>().take(appWidgetListLimit))
      {
        'id': '${event['id']}',
        'timestamp': event['timestamp'] ?? 0,
        'text': chatHtmlText('${event['event'] ?? ''}'),
        'unread': newIds.contains('${event['id']}'),
      },
  ];
}

bool _isUnseen(Map message) => asBool(message['seen']) == false;

/// Null if not a list
int? appWidgetUnseenCount(dynamic messages) =>
    messages is List ? messages.whereType<Map>().where(_isUnseen).length : null;

List<Map<String, Object>>? appWidgetMessages(dynamic messages) {
  if (messages is! List) return null;
  return [
    for (final message in messages.whereType<Map>().take(appWidgetListLimit))
      {
        'id': '${message['id']}',
        'timestamp': message['timestamp'] ?? 0,
        'sender': message['sender'] is Map ? '${message['sender']['name'] ?? ''}' : '',
        'title': chatHtmlText('${message['topic'] ?? ''}'),
        'unread': _isUnseen(message),
      },
  ];
}

List<Map<String, Object>>? appWidgetLogs(dynamic log) {
  if (log is! List) return null;
  return [
    for (final entry in log.whereType<Map>())
      {
        'id': '${entry['id']}',
        'timestamp': entry['timestamp'] ?? 0,
        'title': entry['details'] is Map ? chatHtmlText('${entry['details']['title'] ?? ''}') : '',
      },
  ];
}
