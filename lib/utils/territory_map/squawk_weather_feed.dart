import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/territory_map/squawk_weather.dart';
import 'package:torn_pda/utils/territory_map/territory_map_files.dart';

const _checkEvery = Duration(minutes: 10);

class SquawkWeatherFeed {
  final _files = TerritoryMapFiles();
  WeatherFile? _file;
  String _etag = '';
  DateTime? _checked;

  Future<String> report() async {
    final now = DateTime.now();
    final checked = _checked;
    if (checked == null || now.difference(checked) >= _checkEvery) {
      _checked = now;
      try {
        final download = await _files.fetchWeather(_etag);
        final bytes = download?.bytes;
        if (bytes != null) {
          _file = _files.decodeWeather(bytes);
          _etag = download!.etag;
        }
      } catch (e) {
        debugPrint('squawk: weather skipped: $e');
      }
    }
    return squawkReport(_file, DateTime.now());
  }
}
