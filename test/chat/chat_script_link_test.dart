import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/chat/chat_links.dart';
import 'package:torn_pda/models/chat/chat_script_link.dart';

void main() {
  group('scripts', () {
    ChatScriptLink? script(String url) => ChatScriptLink.of(ChatLink.parse(url)!);

    test('user.js links are trusted only on known hosts', () {
      final github = script('https://raw.githubusercontent.com/someone/repo/main/war-helper.user.js')!;
      expect(github.name, 'war helper');
      expect(github.host, 'raw.githubusercontent.com');
      expect(github.trusted, isTrue);
      final other = script('https://example.org/a/tool.user.js')!;
      expect(other.host, 'example.org');
      expect(other.trusted, isFalse);
      expect(script('https://evilgreasyfork.org/x.user.js')!.trusted, isFalse);
    });

    test('Greasy Fork pages give the install URL', () {
      final s = script('https://greasyfork.org/en/scripts/12345-torn-tools')!;
      expect(s.installUrl, 'https://greasyfork.org/scripts/12345/code/torn-tools.user.js');
      expect(s.name, 'torn tools');
      expect(s.trusted, isTrue);
    });

    test('plain pages and http links are not scripts', () {
      expect(script('https://greasyfork.org/en/scripts'), isNull);
      expect(script('https://example.org/page'), isNull);
      expect(script('http://example.org/a.user.js'), isNull);
      expect(script('https://www.torn.com/index.php'), isNull);
    });

    test('broken escapes are not scripts', () {
      expect(script('https://example.org/%FF'), isNull);
      expect(script('https://example.org/caf%E9/tool.user.js'), isNull);
    });

    test('an installed script matches by URL or Greasy Fork id', () {
      final s = script('https://greasyfork.org/en/scripts/12345-torn-tools')!;
      expect(s.installedIn(['https://greasyfork.org/scripts/12345/code/other.user.js']), isTrue);
      expect(s.installedIn([null, 'https://example.org/a.user.js']), isFalse);
    });
  });
}
