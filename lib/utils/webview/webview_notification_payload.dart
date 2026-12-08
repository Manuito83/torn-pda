/// Payload format and bookkeeping for notifications scheduled from JavaScript.
///
/// Payload: `<timestampMs>##-88-##<url>` or, when the script provided a tag,
/// `<timestampMs>##-88-##<url>##-88-##<tag>`. Index 1 is always the URL, which is what the tap handler reads.
class WebviewNotificationPayload {
  static const delimiter = '##-88-##';
  static const tagFormatDescription = 'must be a string of 1 to 32 characters (A-Z, a-z, 0-9, "_", "." or "-")';

  static final RegExp _tagRegExp = RegExp(r'^[A-Za-z0-9_.-]{1,32}$');
  static final RegExp _scriptIdRegExp = RegExp(r'^(0|[1-9][0-9]{0,3})$');

  final int timestampMillis;
  final String url;
  final String? tag;

  const WebviewNotificationPayload({required this.timestampMillis, this.url = '', this.tag});

  static bool isValidTag(Object? tag) => tag is String && _tagRegExp.hasMatch(tag);

  /// Without a tag the result is identical to the two-segment payload used before tags existed.
  static String encode({required int timestampMillis, String url = '', String? tag}) {
    final base = '$timestampMillis$delimiter$url';
    return tag == null ? base : '$base$delimiter$tag';
  }

  /// Returns null when the payload does not come from a JS notification. An invalid tag segment is ignored.
  static WebviewNotificationPayload? parse(String? payload) {
    if (payload == null || !payload.contains(delimiter)) return null;
    final parts = payload.split(delimiter);
    return WebviewNotificationPayload(
      timestampMillis: int.tryParse(parts[0]) ?? 0,
      url: parts[1],
      tag: parts.length > 2 && isValidTag(parts[2]) ? parts[2] : null,
    );
  }

  /// Script-facing id (0-9999) for a plugin id built as `<prefix><id>`, or null if it is not one.
  static int? scriptIdFromPluginId(int pluginId, {required int prefix}) {
    final text = pluginId.toString();
    final prefixText = prefix.toString();
    if (!text.startsWith(prefixText)) return null;
    final rest = text.substring(prefixText.length);
    return _scriptIdRegExp.hasMatch(rest) ? int.parse(rest) : null;
  }

  /// Pending JS notifications (optionally of one tag), sorted by timestamp and then by id.
  static List<WebviewPendingNotification> filterPending(
    Iterable<({int pluginId, String? title, String? body, String? payload})> pending, {
    required int prefix,
    String? tag,
  }) {
    final result = <WebviewPendingNotification>[];
    for (final notif in pending) {
      final scriptId = scriptIdFromPluginId(notif.pluginId, prefix: prefix);
      final parsed = parse(notif.payload);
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
