import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/utils/webview/webview_live_update_request.dart';

void main() {
  const now = 1700000000000;
  const inFourMinutes = now + 240000;

  Map<String, dynamic> params([Map<String, dynamic> overrides = const {}]) {
    return {'title': 'Chain 250', 'targetTimestamp': inFourMinutes, ...overrides};
  }

  WebviewLiveUpdateRequest parse(Object? raw) => WebviewLiveUpdateRequest.parse(raw, nowMillis: now);

  void expectError(Object? raw, String messagePart) {
    expect(
      () => parse(raw),
      throwsA(isA<FormatException>().having((e) => e.message, 'message', contains(messagePart))),
    );
  }

  group('required parameters', () {
    test('accepts the minimal request and leaves optional fields to native', () {
      final request = parse(params());
      expect(request.title, 'Chain 250');
      expect(request.body, isNull);
      expect(request.chipText, isNull);
      expect(request.urlCallback, isNull);

      final args = request.toNativeArguments();
      expect(args.containsKey('bodyText'), isFalse);
      expect(args.containsKey('chipText'), isFalse);
      expect(args.containsKey('urlCallback'), isFalse);
    });

    test('rejects missing arguments', () {
      expectError(null, 'No arguments');
      expectError('title', 'No arguments');
    });

    test('names every missing parameter', () {
      expectError({}, 'title, targetTimestamp');
      expectError({'targetTimestamp': inFourMinutes}, 'title');
      expectError({'title': 'x'}, 'targetTimestamp');
    });
  });

  group('text limits', () {
    test('title: 1 to 40 characters', () {
      expect(parse(params({'title': 'a' * 40})).title, 'a' * 40);
      expectError(params({'title': 'a' * 41}), '"title"');
      expectError(params({'title': ''}), '"title"');
      expectError(params({'title': '   '}), '"title"');
      expectError(params({'title': 5}), '"title"');
    });

    test('body: at most 80 characters, blank means none', () {
      expect(parse(params({'body': 'b' * 80})).body, 'b' * 80);
      expect(parse(params({'body': ''})).body, isNull);
      expectError(params({'body': 'b' * 81}), '"body"');
      expectError(params({'body': 1}), '"body"');
    });

    test('chipText: at most 7 characters, blank means default', () {
      expect(parse(params({'chipText': 'CHAIN'})).chipText, 'CHAIN');
      expect(parse(params({'chipText': 'ABCDEFG'})).chipText, 'ABCDEFG');
      expect(parse(params({'chipText': ''})).chipText, isNull);
      expectError(params({'chipText': 'ABCDEFGH'}), '"chipText"');
      expectError(params({'chipText': true}), '"chipText"');
    });
  });

  group('targetTimestamp', () {
    test('must be an integer', () {
      expectError(params({'targetTimestamp': 'soon'}), '"targetTimestamp"');
      expectError(params({'targetTimestamp': inFourMinutes + 0.5}), '"targetTimestamp"');
    });

    test('must be in the future', () {
      expectError(params({'targetTimestamp': now}), '"targetTimestamp"');
      expectError(params({'targetTimestamp': now - 1000}), '"targetTimestamp"');
      expect(parse(params({'targetTimestamp': now + 1})).targetTimestampMillis, now + 1);
    });

    test('is at most 24 hours ahead', () {
      const limit = now + 24 * 60 * 60 * 1000;
      expect(parse(params({'targetTimestamp': limit})).targetTimestampMillis, limit);
      expectError(params({'targetTimestamp': limit + 1}), '24 hours');
    });

    test('goes to native in Unix seconds, rounded up', () {
      expect(parse(params({'targetTimestamp': 1700000240000})).toNativeArguments()['targetTimeTimestamp'], 1700000240);
      expect(parse(params({'targetTimestamp': 1700000240001})).toNativeArguments()['targetTimeTimestamp'], 1700000241);
    });
  });

  group('urlCallback', () {
    test('keeps https untouched', () {
      const url = 'https://www.torn.com/page.php?sid=racing#top';
      expect(parse(params({'urlCallback': url})).urlCallback, url);
    });

    test('upgrades http to https', () {
      expect(
        parse(params({'urlCallback': 'http://www.torn.com/gym.php?x=1'})).urlCallback,
        'https://www.torn.com/gym.php?x=1',
      );
    });

    test('empty means no link', () {
      expect(parse(params({'urlCallback': ''})).urlCallback, isNull);
    });

    test('rejects anything but http(s) with a host', () {
      for (final bad in [
        'javascript:alert(1)',
        'tornpda://www.torn.com',
        'ftp://torn.com',
        'www.torn.com',
        'https://',
      ]) {
        expectError(params({'urlCallback': bad}), '"urlCallback"');
      }
      expectError(params({'urlCallback': 42}), '"urlCallback"');
    });

    test('rejects links the deep link handler would not treat as a web page', () {
      for (final bad in [
        'https://travel/live',
        'https://settings/browser?highlight=x',
        'https://map/view',
        'https://torn.com@example.com/x',
        'https://www.torn.com/a\nb',
        'https://www.torn.com/a b',
        'https://www.torn.com/?x=content://foo',
        'https://www.torn.com/?x=file:///sdcard/a',
        'https://www.torn.com/${'a' * WebviewLiveUpdateRequest.maxUrlLength}',
      ]) {
        expectError(params({'urlCallback': bad}), '"urlCallback"');
      }
    });
  });

  group('stateIdentifier', () {
    test('is deterministic for identical content', () {
      final a = parse(params({'body': 'Timeout', 'chipText': 'CHAIN', 'urlCallback': 'https://www.torn.com'}));
      final b = parse(params({'body': 'Timeout', 'chipText': 'CHAIN', 'urlCallback': 'https://www.torn.com'}));
      expect(a.stateIdentifier, b.stateIdentifier);
      expect(a.toNativeArguments()['stateIdentifier'], a.stateIdentifier);
    });

    test('changes with every field', () {
      final base = parse(params({'body': 'Timeout', 'chipText': 'CHAIN', 'urlCallback': 'https://www.torn.com'}));
      final variants = [
        params({'title': 'Chain 251', 'body': 'Timeout', 'chipText': 'CHAIN', 'urlCallback': 'https://www.torn.com'}),
        params({'body': 'Other', 'chipText': 'CHAIN', 'urlCallback': 'https://www.torn.com'}),
        params({
          'targetTimestamp': inFourMinutes + 1,
          'body': 'Timeout',
          'chipText': 'CHAIN',
          'urlCallback': 'https://www.torn.com',
        }),
        params({'body': 'Timeout', 'chipText': 'CHAIN2', 'urlCallback': 'https://www.torn.com'}),
        params({'body': 'Timeout', 'chipText': 'CHAIN', 'urlCallback': 'https://www.torn.com/gym.php'}),
      ];
      for (final variant in variants) {
        expect(parse(variant).stateIdentifier, isNot(base.stateIdentifier));
      }
    });

    test('does not mix up fields that concatenate to the same text', () {
      expect(
        parse(params({'title': 'ab', 'body': 'c'})).stateIdentifier,
        isNot(parse(params({'title': 'a', 'body': 'bc'})).stateIdentifier),
      );
    });

    test('treats http and its https upgrade as the same content', () {
      expect(
        parse(params({'urlCallback': 'http://www.torn.com'})).stateIdentifier,
        parse(params({'urlCallback': 'https://www.torn.com'})).stateIdentifier,
      );
    });
  });
}
