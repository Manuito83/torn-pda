import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/webview/webview_notification_payload.dart';

void main() {
  const delimiter = '##-88-##';
  const prefix = 88;
  const twice = '$delimiter$delimiter';

  group('payload encoding', () {
    test('without a tag the payload is the legacy two-segment string', () {
      expect(
        encodeWebviewNotificationPayload(timestampMillis: 1700000000000, url: 'https://www.torn.com/gym.php'),
        '1700000000000##-88-##https://www.torn.com/gym.php',
      );
      expect(encodeWebviewNotificationPayload(timestampMillis: 1700000000000), '1700000000000##-88-##');
    });

    test('with a tag the payload gets a third segment', () {
      expect(
        encodeWebviewNotificationPayload(timestampMillis: 1700000000000, url: 'https://www.torn.com', tag: 'my-script'),
        '1700000000000##-88-##https://www.torn.com##-88-##my-script',
      );
      expect(
        encodeWebviewNotificationPayload(timestampMillis: 1700000000000, tag: 'my-script'),
        '1700000000000##-88-####-88-##my-script',
      );
    });
  });

  group('payload parsing', () {
    test('legacy payload round trip', () {
      final encoded = encodeWebviewNotificationPayload(timestampMillis: 42, url: 'https://www.torn.com');
      final parsed = parseWebviewNotificationPayload(encoded)!;
      expect(parsed.timestampMillis, 42);
      expect(parsed.url, 'https://www.torn.com');
      expect(parsed.tag, isNull);
      expect(encodeWebviewNotificationPayload(timestampMillis: parsed.timestampMillis, url: parsed.url), encoded);

      expect(parseWebviewNotificationPayload('42$delimiter')!.url, '');
    });

    test('tagged payload round trip', () {
      final encoded = encodeWebviewNotificationPayload(
        timestampMillis: 42,
        url: 'https://www.torn.com',
        tag: 'a.b_c-1',
      );
      final parsed = parseWebviewNotificationPayload(encoded)!;
      expect(parsed.timestampMillis, 42);
      expect(parsed.url, 'https://www.torn.com');
      expect(parsed.tag, 'a.b_c-1');
      expect(
        encodeWebviewNotificationPayload(timestampMillis: parsed.timestampMillis, url: parsed.url, tag: parsed.tag),
        encoded,
      );
    });

    test('empty URL with a tag', () {
      final parsed = parseWebviewNotificationPayload('42${twice}abc')!;
      expect(parsed.url, '');
      expect(parsed.tag, 'abc');
    });

    test('null, empty and foreign payloads are not JS notifications', () {
      expect(parseWebviewNotificationPayload(null), isNull);
      expect(parseWebviewNotificationPayload(''), isNull);
      expect(parseWebviewNotificationPayload('some other payload'), isNull);
      expect(parseWebviewNotificationPayload('{"json": true}'), isNull);
    });

    test('garbage around the delimiter does not throw', () {
      final noTimestamp = parseWebviewNotificationPayload('abc${delimiter}https://x.y')!;
      expect(noTimestamp.timestampMillis, 0);
      expect(noTimestamp.url, 'https://x.y');

      expect(parseWebviewNotificationPayload('1${twice}bad tag!')!.tag, isNull);

      final extraSegments = parseWebviewNotificationPayload('1${delimiter}u${delimiter}ok${delimiter}more')!;
      expect(extraSegments.url, 'u');
      expect(extraSegments.tag, 'ok');

      expect(parseWebviewNotificationPayload(delimiter)!.timestampMillis, 0);
    });
  });

  group('tag validation', () {
    test('accepts 1 to 32 characters of [A-Za-z0-9_.-]', () {
      for (final tag in ['a', 'A', '0', 'my-script', 'my_script', 'my.script', 'Script-1.2_x', 'a' * 32]) {
        expect(isValidWebviewNotificationTag(tag), isTrue);
      }
    });

    test('rejects everything else', () {
      expect(isValidWebviewNotificationTag(''), isFalse);
      expect(isValidWebviewNotificationTag('a' * 33), isFalse);
      expect(isValidWebviewNotificationTag('has space'), isFalse);
      expect(isValidWebviewNotificationTag('has#hash'), isFalse);
      expect(isValidWebviewNotificationTag(delimiter), isFalse);
      expect(isValidWebviewNotificationTag('new\nline'), isFalse);
      expect(isValidWebviewNotificationTag('abc\n'), isFalse);
      expect(isValidWebviewNotificationTag('zażółć'), isFalse);
      expect(isValidWebviewNotificationTag(null), isFalse);
      expect(isValidWebviewNotificationTag(123), isFalse);
    });
  });

  group('script id', () {
    test('strips the prefix', () {
      expect(webviewScriptIdFromPluginId(880, prefix: prefix), 0);
      expect(webviewScriptIdFromPluginId(88123, prefix: prefix), 123);
      expect(webviewScriptIdFromPluginId(889999, prefix: prefix), 9999);
      expect(webviewScriptIdFromPluginId(8885, prefix: prefix), 85);
    });

    test('rejects ids that are not prefixed or out of range', () {
      expect(webviewScriptIdFromPluginId(88, prefix: prefix), isNull);
      expect(webviewScriptIdFromPluginId(123, prefix: prefix), isNull);
      expect(webviewScriptIdFromPluginId(1088, prefix: prefix), isNull);
      expect(webviewScriptIdFromPluginId(8810000, prefix: prefix), isNull);
    });
  });

  group('filterPendingWebviewNotifications', () {
    ({int pluginId, String? title, String? body, String? payload}) pending(
      int scriptId,
      int timestamp, {
      String? tag,
      String url = '',
    }) => (
      pluginId: int.parse('$prefix$scriptId'),
      title: 'title $scriptId',
      body: 'body $scriptId',
      payload: encodeWebviewNotificationPayload(timestampMillis: timestamp, url: url, tag: tag),
    );

    final all = [
      pending(3, 300, tag: 'alpha'),
      pending(1, 100),
      pending(2, 200, tag: 'beta', url: 'https://www.torn.com'),
      pending(4, 100, tag: 'alpha'),
      (pluginId: 5, title: 'native', body: null, payload: null),
      (pluginId: 6, title: 'native with payload', body: null, payload: 'other payload'),
      (pluginId: 7777, title: 'delimiter but no prefix', body: null, payload: '1$delimiter'),
      (pluginId: 88123, title: 'prefix', body: null, payload: 'no delimiter'),
    ];

    test('lists only JS notifications, sorted by timestamp then id', () {
      final result = filterPendingWebviewNotifications(all, prefix: prefix);
      expect(result.map((n) => n.id), [1, 4, 2, 3]);
      expect(result.map((n) => n.timestamp), [100, 100, 200, 300]);
    });

    test('filters by tag', () {
      final alpha = filterPendingWebviewNotifications(all, prefix: prefix, tag: 'alpha');
      expect(alpha.map((n) => n.id), [4, 3]);
      expect(alpha.every((n) => n.tag == 'alpha'), isTrue);
      expect(filterPendingWebviewNotifications(all, prefix: prefix, tag: 'nobody'), isEmpty);
    });
  });
}
