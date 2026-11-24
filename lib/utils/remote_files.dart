import 'dart:developer';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:torn_pda/config/territory_map_config.dart';

const _devBaseUrl = String.fromEnvironment('TERRITORY_MAP_BASE_URL');
const _timeout = Duration(seconds: 10);
const _workerTimeout = Duration(seconds: 3);

// Debug only, e.g. http://10.0.2.2:8787
const _stocksWorkerDevUrl = String.fromEnvironment('STOCKS_WORKER_URL');
const stocksWorkerDevMode = kDebugMode && _stocksWorkerDevUrl != '';
const stocksWorkerUrl = stocksWorkerDevMode ? _stocksWorkerDevUrl : 'https://stocks.tornpda.com';

class HttpStatusException extends HttpException {
  const HttpStatusException(this.status) : super('download failed ($status)');

  final int status;
}

// Map, stock and flight files we publish
class RemoteFiles {
  // No header: sample folder only
  RemoteFiles()
    : baseUrl = _devBaseUrl.isNotEmpty
          ? _devBaseUrl
          : territoryMapHeader.isEmpty
          ? '$territoryMapUrl/sample'
          : territoryMapUrl,
      sample = _devBaseUrl.isEmpty && territoryMapHeader.isEmpty;

  final String baseUrl;
  final bool sample;
  late final _headers = {
    if (territoryMapHeader.isNotEmpty && '$baseUrl/'.startsWith('$territoryMapUrl/')) 'x-pda-map': territoryMapHeader,
  };

  Future<http.Response> get(String path, {String etag = '', Duration timeout = _timeout}) => http
      .get(Uri.parse('$baseUrl/$path'), headers: {..._headers, if (etag.isNotEmpty) 'If-None-Match': etag})
      .timeout(timeout);

  // Null bytes means 304
  Future<({Uint8List? bytes, String etag})> download(
    String path, {
    String etag = '',
    Duration timeout = _timeout,
  }) async => _downloaded(await get(path, etag: etag, timeout: timeout), etag);

  // Stocks worker first, then R2
  Future<({Uint8List? bytes, String etag})> downloadStockFile(
    String path, {
    required bool viaWorker,
    String etag = '',
    Duration timeout = _timeout,
  }) async {
    if (viaWorker && !sample && (stocksWorkerDevMode || !kDebugMode)) {
      try {
        final headers = {
          if (territoryMapHeader.isNotEmpty) 'x-pda-map': territoryMapHeader,
          if (etag.isNotEmpty) 'If-None-Match': etag,
        };
        final response = await http.get(Uri.parse('$stocksWorkerUrl/$path'), headers: headers).timeout(_workerTimeout);
        return _downloaded(response, etag);
      } catch (e) {
        log('stocks worker: $path failed: $e');
      }
    }
    return download(path, etag: etag, timeout: timeout);
  }

  ({Uint8List? bytes, String etag}) _downloaded(http.Response response, String etag) {
    if (response.statusCode == 304) return (bytes: null, etag: etag);
    if (response.statusCode != 200) throw HttpStatusException(response.statusCode);
    return (bytes: response.bodyBytes, etag: response.headers['etag'] ?? '');
  }
}
