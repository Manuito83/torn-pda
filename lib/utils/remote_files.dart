import 'dart:developer';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:torn_pda/config/territory_map_config.dart';
import 'package:torn_pda/models/travel/stock_file.dart';
import 'package:torn_pda/models/travel/stock_sources.dart';
import 'package:torn_pda/providers/map_hosts_controller.dart';

const _devBaseUrl = String.fromEnvironment('TERRITORY_MAP_BASE_URL');
const _timeout = Duration(seconds: 10);
const _connectTimeout = Duration(seconds: 5);
const _workerTimeout = Duration(seconds: 3);

// Debug only, e.g. http://10.0.2.2:8787
const _stocksWorkerDevUrl = String.fromEnvironment('STOCKS_WORKER_URL');
const stocksWorkerDevMode = kDebugMode && _stocksWorkerDevUrl != '';
const stocksWorkerUrl = stocksWorkerDevMode ? _stocksWorkerDevUrl : 'https://stocks.tornpda.com';

// Connect timeout covers TCP and TLS
http.Client stockHttpClient([Duration connect = stockConnectTimeout]) =>
    IOClient(HttpClient()..connectionTimeout = connect);

class HttpStatusException extends HttpException {
  const HttpStatusException(this.status) : super('download failed ($status)');

  final int status;
}

// Map, stock and flight files we publish
class RemoteFiles {
  // No header: sample folder only
  RemoteFiles({http.Client? client, bool? workerAllowed, MapHostsController? hosts})
    : _client = client,
      _workerAllowedOverride = workerAllowed,
      hosts = hosts ?? (Get.isRegistered<MapHostsController>() ? Get.find() : MapHostsController()),
      _fixedUrl = hosts != null
          ? null
          : _devBaseUrl.isNotEmpty
          ? _devBaseUrl
          : territoryMapHeader.isEmpty
          ? '$territoryMapUrl/sample'
          : null,
      sample = hosts == null && _devBaseUrl.isEmpty && territoryMapHeader.isEmpty;

  final http.Client? _client;
  final bool? _workerAllowedOverride;
  final MapHostsController hosts;
  // Sample or dev, no fallback
  final String? _fixedUrl;
  final bool sample;
  String get baseUrl => _fixedUrl ?? 'https://${hosts.order.first}';
  bool get _workerAllowed => _workerAllowedOverride ?? (!sample && (stocksWorkerDevMode || !kDebugMode));
  late final headers = {
    if (territoryMapHeader.isNotEmpty && (_fixedUrl == null || '$_fixedUrl/'.startsWith('$territoryMapUrl/')))
      'x-pda-map': territoryMapHeader,
  };

  // Next host only if unreachable
  Future<http.Response> get(String path, {String etag = '', Duration timeout = _timeout}) async {
    final sent = {...headers, if (etag.isNotEmpty) 'If-None-Match': etag};
    if (_fixedUrl != null) {
      return (_client?.get ?? http.get)(Uri.parse('$_fixedUrl/$path'), headers: sent).timeout(timeout);
    }

    (Object, StackTrace)? failure;
    for (final host in hosts.order) {
      final client = _client ?? stockHttpClient(_connectTimeout);
      try {
        final response = await client.get(Uri.parse('https://$host/$path'), headers: sent).timeout(timeout);
        hosts.answered(host);
        return response;
      } catch (e, s) {
        if (!stockSourceUnreachable(e)) rethrow;
        log('$host: $path unreachable: $e');
        failure ??= (e, s);
      } finally {
        if (_client == null) client.close();
      }
    }
    Error.throwWithStackTrace(failure!.$1, failure.$2);
  }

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
    Duration workerTimeout = _workerTimeout,
    bool r2WhenUnreachable = true,
  }) async {
    if (viaWorker && _workerAllowed) {
      try {
        final headers = {
          if (territoryMapHeader.isNotEmpty) 'x-pda-map': territoryMapHeader,
          if (etag.isNotEmpty) 'If-None-Match': etag,
        };
        final response = await (_client?.get ?? http.get)(
          Uri.parse('$stocksWorkerUrl/$path'),
          headers: headers,
        ).timeout(workerTimeout);
        return _downloaded(response, etag);
      } catch (e) {
        log('stocks worker: $path failed: $e');
        if (!r2WhenUnreachable && stockSourceUnreachable(e)) rethrow;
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

// Stock files kept for 304s
class StockFileCache {
  StockFileCache([RemoteFiles? files]) : _files = files ?? RemoteFiles();

  final RemoteFiles _files;
  final _held = <String, HeldFile<Uint8List>>{};

  // Reached: some path answered
  Future<({Uint8List? firebase, Uint8List? worker, bool reached, Object? error})> read({
    required bool viaWorker,
    required bool workerFile,
    Duration timeout = _timeout,
    Duration workerTimeout = _workerTimeout,
    bool r2WhenUnreachable = true,
  }) async {
    final paths = [stockFilePath, if (workerFile) workerStockFilePath];
    _held.removeWhere((path, _) => !paths.contains(path));
    var reached = false;
    final errors = await Future.wait(
      paths.map((path) async {
        try {
          final download = await _files.downloadStockFile(
            path,
            viaWorker: viaWorker,
            etag: _held[path]?.etag ?? '',
            timeout: timeout,
            workerTimeout: workerTimeout,
            r2WhenUnreachable: r2WhenUnreachable,
          );
          reached = true;
          final held = heldAfter(
            _held[path],
            download,
            (bytes) => (file: bytes, generatedAt: stockFileFromGzip(bytes).generatedAt),
          );
          if (held != null) _held[path] = held;
          return null;
        } catch (e) {
          log('stock file $path failed: $e');
          return e;
        }
      }),
    );
    return (
      firebase: _held[stockFilePath]?.file,
      worker: _held[workerStockFilePath]?.file,
      reached: reached,
      error: errors.nonNulls.firstOrNull,
    );
  }

  void clear() => _held.clear();
}
