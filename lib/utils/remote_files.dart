import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:torn_pda/config/territory_map_config.dart';

const _devBaseUrl = String.fromEnvironment('TERRITORY_MAP_BASE_URL');
const _timeout = Duration(seconds: 10);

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

  Future<http.Response> get(String path, {String etag = ''}) => http
      .get(Uri.parse('$baseUrl/$path'), headers: {..._headers, if (etag.isNotEmpty) 'If-None-Match': etag})
      .timeout(_timeout);

  // Null bytes means 304
  Future<({Uint8List? bytes, String etag})> download(String path, {String etag = ''}) async {
    final response = await get(path, etag: etag);
    if (response.statusCode == 304) return (bytes: null, etag: etag);
    if (response.statusCode != 200) throw HttpStatusException(response.statusCode);
    return (bytes: response.bodyBytes, etag: response.headers['etag'] ?? '');
  }
}
