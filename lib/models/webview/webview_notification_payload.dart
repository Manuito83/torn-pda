/// `ts##-88-##url`, plus `##-88-##tag` if tagged
const webviewNotificationDelimiter = '##-88-##';
const webviewNotificationTagFormat = 'must be a string of 1 to 32 characters (A-Z, a-z, 0-9, "_", "." or "-")';

final _tagRegExp = RegExp(r'^[A-Za-z0-9_.-]{1,32}$');
final _scriptIdRegExp = RegExp(r'^(0|[1-9][0-9]{0,3})$');

class WebviewNotificationPayload {
  final int timestampMillis;
  final String url;
  final String? tag;

  const WebviewNotificationPayload({required this.timestampMillis, this.url = '', this.tag});
}

class WebviewPendingNotification {
  final int pluginId;
  final int id;
  final int timestamp;
  final String? title;
  final String? body;
  final String? tag;
  final String? urlCallback;

  const WebviewPendingNotification({
    required this.pluginId,
    required this.id,
    required this.timestamp,
    this.title,
    this.body,
    this.tag,
    this.urlCallback,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'timestamp': timestamp,
    'title': title,
    'body': body,
    'tag': tag,
    'urlCallback': urlCallback,
  };
}

bool isValidWebviewNotificationTag(Object? tag) => tag is String && _tagRegExp.hasMatch(tag);

String encodeWebviewNotificationPayload({required int timestampMillis, String url = '', String? tag}) {
  final base = '$timestampMillis$webviewNotificationDelimiter$url';
  return tag == null ? base : '$base$webviewNotificationDelimiter$tag';
}

/// Null if not from a JS notification
WebviewNotificationPayload? parseWebviewNotificationPayload(String? payload) {
  if (payload == null || !payload.contains(webviewNotificationDelimiter)) return null;
  final parts = payload.split(webviewNotificationDelimiter);
  return WebviewNotificationPayload(
    timestampMillis: int.tryParse(parts[0]) ?? 0,
    url: parts[1],
    tag: parts.length > 2 && isValidWebviewNotificationTag(parts[2]) ? parts[2] : null,
  );
}

/// Script id (0-9999) from `<prefix><id>`
int? webviewScriptIdFromPluginId(int pluginId, {required int prefix}) {
  final text = pluginId.toString();
  final prefixText = prefix.toString();
  if (!text.startsWith(prefixText)) return null;
  final rest = text.substring(prefixText.length);
  return _scriptIdRegExp.hasMatch(rest) ? int.parse(rest) : null;
}

/// Sorted by timestamp, then id
List<WebviewPendingNotification> filterPendingWebviewNotifications(
  Iterable<({int pluginId, String? title, String? body, String? payload})> pending, {
  required int prefix,
  String? tag,
}) {
  final result = <WebviewPendingNotification>[];
  for (final notif in pending) {
    final scriptId = webviewScriptIdFromPluginId(notif.pluginId, prefix: prefix);
    final parsed = parseWebviewNotificationPayload(notif.payload);
    if (scriptId == null || parsed == null) continue;
    if (tag != null && parsed.tag != tag) continue;
    result.add(
      WebviewPendingNotification(
        pluginId: notif.pluginId,
        id: scriptId,
        timestamp: parsed.timestampMillis,
        title: notif.title,
        body: notif.body,
        tag: parsed.tag,
        urlCallback: parsed.url.isEmpty ? null : parsed.url,
      ),
    );
  }
  result.sort((a, b) {
    final byTime = a.timestamp.compareTo(b.timestamp);
    return byTime != 0 ? byTime : a.id.compareTo(b.id);
  });
  return result;
}
