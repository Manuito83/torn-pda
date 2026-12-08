import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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
}
