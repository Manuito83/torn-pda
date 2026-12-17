import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/utils/remote_files.dart';

import '../models/stock_documents.dart';

class _Files extends RemoteFiles {
  final answers = <({Uint8List? bytes, String etag})>[];
  final etagsAsked = <String>[];

  @override
  Future<({Uint8List? bytes, String etag})> downloadStockFile(
    String path, {
    required bool viaWorker,
    String etag = '',
    Duration timeout = const Duration(seconds: 10),
    Duration workerTimeout = const Duration(seconds: 3),
    bool r2WhenUnreachable = true,
  }) async {
    etagsAsked.add(etag);
    return answers.removeAt(0);
  }
}

void main() {
  final good = gzipped(stockFile({'jap-Xanax': xanax}));
  final broken = gzipped('[]');

  Future<({Uint8List? firebase, Uint8List? worker, bool reached, Object? error})> read(StockFileCache cache) =>
      cache.read(viaWorker: false, workerFile: false);

  test('a 304 gives back the file it kept and asks with its etag', () async {
    final files = _Files()..answers.addAll([(bytes: good, etag: 'a'), (bytes: null, etag: 'a')]);
    final cache = StockFileCache(files);

    await read(cache);
    final second = await read(cache);

    expect(second.firebase, good);
    expect(files.etagsAsked, ['', 'a']);
  });

  test('a new broken file keeps the good one', () async {
    final files = _Files()..answers.addAll([(bytes: good, etag: 'a'), (bytes: broken, etag: 'b')]);
    final cache = StockFileCache(files);

    await read(cache);
    final second = await read(cache);

    expect(second.firebase, good);
    expect(second.reached, isTrue);
    expect(second.error, isA<FormatException>());
    expect(files.etagsAsked, ['', 'a']);
  });
}
