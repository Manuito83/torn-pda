import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/utils/webview/webview_notification_payload.dart';

void main() {
  const delimiter = '##-88-##';
  const prefix = 88;
  const twice = '$delimiter$delimiter';

  group('payload encoding', () {
    test('without a tag the payload is the legacy two-segment string', () {
      expect(
        WebviewNotificationPayload.encode(timestampMillis: 1700000000000, url: 'https://www.torn.com/gym.php'),
        '1700000000000##-88-##https://www.torn.com/gym.php',
      );
      expect(WebviewNotificationPayload.encode(timestampMillis: 1700000000000), '1700000000000##-88-##');
    });

    test('with a tag the payload gets a third segment', () {
      expect(
        WebviewNotificationPayload.encode(
          timestampMillis: 1700000000000,
          url: 'https://www.torn.com',
          tag: 'my-script',
        ),
        '1700000000000##-88-##https://www.torn.com##-88-##my-script',
      );
      expect(
        WebviewNotificationPayload.encode(timestampMillis: 1700000000000, tag: 'my-script'),
        '1700000000000##-88-####-88-##my-script',
      );
    });

    test('the URL stays at index 1 for both formats', () {
      const url = 'https://www.torn.com/gym.php';
      final legacy = WebviewNotificationPayload.encode(timestampMillis: 1, url: url);
      final tagged = WebviewNotificationPayload.encode(timestampMillis: 1, url: url, tag: 'abc');
      expect(legacy.split(delimiter)[1], url);
      expect(tagged.split(delimiter)[1], url);

      final taggedNoUrl = WebviewNotificationPayload.encode(timestampMillis: 1, tag: 'abc');
      expect(taggedNoUrl.split(delimiter)[1], '');
    });
  });

  group('payload parsing', () {
    test('legacy payload round trip', () {
      final encoded = WebviewNotificationPayload.encode(timestampMillis: 42, url: 'https://www.torn.com');
      final parsed = WebviewNotificationPayload.parse(encoded)!;
      expect(parsed.timestampMillis, 42);
      expect(parsed.url, 'https://www.torn.com');
      expect(parsed.tag, isNull);
      expect(WebviewNotificationPayload.encode(timestampMillis: parsed.timestampMillis, url: parsed.url), encoded);
    });

    test('tagged payload round trip', () {
      final encoded = WebviewNotificationPayload.encode(
        timestampMillis: 42,
        url: 'https://www.torn.com',
        tag: 'a.b_c-1',
      );
      final parsed = WebviewNotificationPayload.parse(encoded)!;
      expect(parsed.timestampMillis, 42);
      expect(parsed.url, 'https://www.torn.com');
      expect(parsed.tag, 'a.b_c-1');
      expect(
        WebviewNotificationPayload.encode(timestampMillis: parsed.timestampMillis, url: parsed.url, tag: parsed.tag),
        encoded,
      );
    });

    test('empty URL with a tag', () {
      final parsed = WebviewNotificationPayload.parse(
        '42$twice'
        'abc',
      )!;
      expect(parsed.url, '');
      expect(parsed.tag, 'abc');
    });

    test('null, empty and foreign payloads are not JS notifications', () {
      expect(WebviewNotificationPayload.parse(null), isNull);
      expect(WebviewNotificationPayload.parse(''), isNull);
      expect(WebviewNotificationPayload.parse('some other payload'), isNull);
      expect(WebviewNotificationPayload.parse('{"json": true}'), isNull);
    });

    test('garbage around the delimiter does not throw', () {
      final noTimestamp = WebviewNotificationPayload.parse('abc${delimiter}https://x.y')!;
      expect(noTimestamp.timestampMillis, 0);
      expect(noTimestamp.url, 'https://x.y');

      final badTag = WebviewNotificationPayload.parse(
        '1$twice'
        'bad tag!',
      )!;
      expect(badTag.tag, isNull);

      final extraSegments = WebviewNotificationPayload.parse('1${delimiter}u${delimiter}ok${delimiter}more')!;
      expect(extraSegments.url, 'u');
      expect(extraSegments.tag, 'ok');

      expect(WebviewNotificationPayload.parse(delimiter)!.timestampMillis, 0);
    });
  });

  group('tag validation', () {
    test('accepts 1 to 32 characters of [A-Za-z0-9_.-]', () {
      for (final tag in ['a', 'A', '0', 'my-script', 'my_script', 'my.script', 'Script-1.2_x', 'a' * 32]) {
        expect(WebviewNotificationPayload.isValidTag(tag), isTrue, reason: tag);
      }
    });

    test('rejects everything else', () {
      expect(WebviewNotificationPayload.isValidTag(''), isFalse);
      expect(WebviewNotificationPayload.isValidTag('a' * 33), isFalse);
      expect(WebviewNotificationPayload.isValidTag('has space'), isFalse);
      expect(WebviewNotificationPayload.isValidTag('has#hash'), isFalse);
      expect(WebviewNotificationPayload.isValidTag(delimiter), isFalse);
      expect(WebviewNotificationPayload.isValidTag('new\nline'), isFalse);
      expect(WebviewNotificationPayload.isValidTag('abc\n'), isFalse);
      expect(WebviewNotificationPayload.isValidTag('zażółć'), isFalse);
      expect(WebviewNotificationPayload.isValidTag(null), isFalse);
      expect(WebviewNotificationPayload.isValidTag(123), isFalse);
    });
  });

  group('script id', () {
    test('strips the prefix', () {
      expect(WebviewNotificationPayload.scriptIdFromPluginId(880, prefix: prefix), 0);
      expect(WebviewNotificationPayload.scriptIdFromPluginId(88123, prefix: prefix), 123);
      expect(WebviewNotificationPayload.scriptIdFromPluginId(889999, prefix: prefix), 9999);
      expect(WebviewNotificationPayload.scriptIdFromPluginId(8885, prefix: prefix), 85);
    });

    test('is the inverse of the prefix concatenation for every valid id', () {
      for (var id = 0; id <= 9999; id++) {
        final pluginId = int.parse('$prefix$id');
        expect(WebviewNotificationPayload.scriptIdFromPluginId(pluginId, prefix: prefix), id);
      }
    });

    test('rejects ids that are not prefixed or out of range', () {
      expect(WebviewNotificationPayload.scriptIdFromPluginId(88, prefix: prefix), isNull);
      expect(WebviewNotificationPayload.scriptIdFromPluginId(123, prefix: prefix), isNull);
      expect(WebviewNotificationPayload.scriptIdFromPluginId(1088, prefix: prefix), isNull);
      expect(WebviewNotificationPayload.scriptIdFromPluginId(8810000, prefix: prefix), isNull);
    });
  });

  group('filterPending', () {
    ({int pluginId, String? title, String? body, String? payload}) pending(
      int scriptId,
      int timestamp, {
      String? tag,
      String url = '',
    }) => (
      pluginId: int.parse('$prefix$scriptId'),
      title: 'title $scriptId',
      body: 'body $scriptId',
      payload: WebviewNotificationPayload.encode(timestampMillis: timestamp, url: url, tag: tag),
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
      final result = WebviewNotificationPayload.filterPending(all, prefix: prefix);
      expect(result.map((n) => n.id), [1, 4, 2, 3]);
      expect(result.map((n) => n.timestamp), [100, 100, 200, 300]);
    });

    test('filters by tag', () {
      final alpha = WebviewNotificationPayload.filterPending(all, prefix: prefix, tag: 'alpha');
      expect(alpha.map((n) => n.id), [4, 3]);
      expect(alpha.every((n) => n.tag == 'alpha'), isTrue);
      expect(WebviewNotificationPayload.filterPending(all, prefix: prefix, tag: 'nobody'), isEmpty);
    });

    test('untagged notifications never match a tag filter', () {
      final beta = WebviewNotificationPayload.filterPending(all, prefix: prefix, tag: 'beta');
      expect(beta.map((n) => n.id), [2]);
    });

    test('empty input gives an empty list', () {
      expect(WebviewNotificationPayload.filterPending(const [], prefix: prefix), isEmpty);
    });

    test('exposes script ids, plugin ids and JSON fields', () {
      final entry = WebviewNotificationPayload.filterPending(all, prefix: prefix, tag: 'beta').single;
      expect(entry.pluginId, 882);
      expect(entry.toJson(), {
        'id': 2,
        'timestamp': 200,
        'title': 'title 2',
        'body': 'body 2',
        'tag': 'beta',
        'urlCallback': 'https://www.torn.com',
      });

      final untagged = WebviewNotificationPayload.filterPending(all, prefix: prefix).firstWhere((n) => n.id == 1);
      expect(untagged.toJson()['tag'], isNull);
      expect(untagged.toJson()['urlCallback'], isNull);
    });
  });
}
