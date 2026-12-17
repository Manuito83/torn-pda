import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:torn_pda/models/map_hosts.dart';
import 'package:torn_pda/providers/map_hosts_controller.dart';
import 'package:torn_pda/utils/remote_files.dart';

void main() {
  late int r2Calls;
  late RemoteFiles files;

  setUp(() {
    r2Calls = 0;
    final client = MockClient((request) async {
      if (request.url.host == Uri.parse(stocksWorkerUrl).host) throw const SocketException('blocked');
      r2Calls++;
      return http.Response.bytes(Uint8List.fromList([1, 2, 3]), 200);
    });
    files = RemoteFiles(client: client, workerAllowed: true);
  });

  test('a worker that cannot connect sends the read to R2 by default', () async {
    final download = await files.downloadStockFile('stocks.gz', viaWorker: true);

    expect(download.bytes, [1, 2, 3]);
    expect(r2Calls, 1);
  });

  test('a worker that cannot connect stops the read when R2 is off', () async {
    await expectLater(
      files.downloadStockFile('stocks.gz', viaWorker: true, r2WhenUnreachable: false),
      throwsA(isA<SocketException>()),
    );
    expect(r2Calls, 0);
  });

  group('second host', () {
    final first = defaultMapHosts[0];
    final second = defaultMapHosts[1];
    late DateTime now;
    late List<String> asked;
    late Set<String> blocked;
    late int status;
    late RemoteFiles published;

    setUp(() {
      now = DateTime(2026, 12, 12);
      asked = [];
      blocked = {first};
      status = 200;
      final client = MockClient((request) async {
        asked.add(request.url.host);
        if (blocked.contains(request.url.host)) throw SocketException('cut ${request.url.host}');
        return http.Response('', status);
      });
      published = RemoteFiles(
        client: client,
        hosts: MapHostsController(now: () => now),
      );
    });

    test('takes over when the first cannot connect', () async {
      expect((await published.get('a')).statusCode, 200);
      expect(asked, [first, second]);
    });

    test('is not asked when the first answers with an error', () async {
      blocked = {};
      for (status in [403, 404]) {
        expect((await published.get('a')).statusCode, status);
      }
      expect(asked, [first, first]);
    });

    test('is remembered until the first is due again', () async {
      await published.get('a');
      asked.clear();

      now = now.add(mapHostRetryFirst - const Duration(seconds: 1));
      await published.get('a');
      expect(asked, [second]);

      asked.clear();
      now = now.add(const Duration(seconds: 1));
      await published.get('a');
      expect(asked, [first, second]);
    });

    test('is dropped once it stops connecting', () async {
      await published.get('a');
      asked.clear();
      blocked = {second};

      await published.get('a');
      await published.get('a');

      expect(asked, [second, first, first]);
    });

    test('is not asked when the first is slow', () async {
      final slow = MockClient((request) {
        asked.add(request.url.host);
        return Completer<http.Response>().future;
      });
      published = RemoteFiles(client: slow, hosts: MapHostsController());

      await expectLater(
        published.get('a', timeout: const Duration(milliseconds: 10)),
        throwsA(isA<TimeoutException>()),
      );
      expect(asked, [first]);
    });

    test('down too gives the error of the first', () async {
      blocked = {first, second};

      await expectLater(
        published.get('a'),
        throwsA(isA<SocketException>().having((e) => e.message, 'message', 'cut $first')),
      );
      expect(asked, [first, second]);
    });
  });

  test('a real refused connection moves to the second host', () async {
    final closed = await ServerSocket.bind('127.0.0.1', 0);
    final closedPort = closed.port;
    await closed.close();
    final server = await HttpServer.bind('127.0.0.1', 0);
    server.listen((request) => request.response.close());
    final real = stockHttpClient();
    addTearDown(() async {
      real.close();
      await server.close(force: true);
    });
    final client = MockClient((request) async {
      final port = request.url.host == defaultMapHosts.first ? closedPort : server.port;
      return real.get(Uri.parse('http://127.0.0.1:$port/'));
    });

    final response = await RemoteFiles(client: client, hosts: MapHostsController()).get('a');

    expect(response.statusCode, 200);
  });

  test('a broken host list falls back to the default', () {
    for (final raw in ['', ' , ,', 'https://map.example.com', 'map.example.com/a, user@host.com, host.com:80']) {
      expect(parseMapHosts(raw), defaultMapHosts, reason: raw);
    }
    expect(parseMapHosts(' Map.Example.com ,,bad host,map.example.com,b.example.org'), [
      'map.example.com',
      'b.example.org',
    ]);
  });
}
