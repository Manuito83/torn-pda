import 'dart:convert';

import 'package:torn_pda/models/territory_map/map_state.dart';

const _fresh = Duration(minutes: 90);

typedef WeatherFile = ({String? metar, DateTime? observedAt, String? taf});

WeatherFile parseWeatherFile(String json) {
  final data = jsonDecode(json) as Map<String, dynamic>;
  final observed = data['observed_at'];
  return (
    metar: data['metar'] as String?,
    observedAt: observed == null ? null : unixTime(observed),
    taf: data['taf'] as String?,
  );
}

String squawkReport(WeatherFile? file, DateTime now) {
  final metar = file?.metar, observed = file?.observedAt;
  if (metar != null && observed != null && now.difference(observed) < _fresh) return metar;
  return tafGroupAt(file?.taf, now) ?? typicalMetar(now.toUtc().month);
}

// TAF times carry no month
DateTime _tafTime(DateTime now, int day, int hour, [int minute = 0]) {
  final at = DateTime.utc(now.year, now.month, day, hour, minute);
  if (at.difference(now).inDays > 15) return DateTime.utc(now.year, now.month - 1, day, hour, minute);
  if (now.difference(at).inDays > 15) return DateTime.utc(now.year, now.month + 1, day, hour, minute);
  return at;
}

int _digits(String s, int from) => int.parse(s.substring(from, from + 2));

String? tafGroupAt(String? taf, DateTime now) {
  if (taf == null) return null;
  final tokens = taf.trim().toUpperCase().split(RegExp(r'\s+'));
  var i = 0;
  while (i < tokens.length && const ['TAF', 'AMD', 'COR'].contains(tokens[i])) {
    i++;
  }
  if (i >= tokens.length) return null;
  final station = tokens[i++];
  if (i < tokens.length && RegExp(r'^\d{6}Z$').hasMatch(tokens[i])) i++;
  if (i >= tokens.length || !RegExp(r'^\d{4}/\d{4}$').hasMatch(tokens[i])) return null;
  final valid = tokens[i++];
  if (!now.isBefore(_tafTime(now, _digits(valid, 5), _digits(valid, 7)))) return null;
  var group = <String>[];
  var current = group;
  for (final token in tokens.skip(i)) {
    final from = RegExp(r'^FM(\d{6})$').firstMatch(token)?.group(1);
    if (from != null) {
      final starts = _tafTime(now, _digits(from, 0), _digits(from, 2), _digits(from, 4));
      current = <String>[];
      if (!starts.isAfter(now)) group = current;
    } else if (token == 'TEMPO' || token == 'BECMG' || token.startsWith('PROB')) {
      current = <String>[];
    } else {
      current.add(token);
    }
  }
  return group.isEmpty ? null : '$station ${group.join(' ')}';
}

String typicalMetar(int month) => const [
  '36010KT 10SM BKN035 16/08 A3022',
  '34010KT 10SM SCT030 BKN060 18/10 A3018',
  '16012KT 10SM SCT025 22/14 A3008',
  '16013KT 10SM SCT030 26/17 A3004',
  '17011KT 10SM SCT035 29/21 A3002',
  '19009KT 8SM FEW040 SCT250 32/23 A3006',
  '21007KT 7SM SCT045 33/24 A3008',
  '20006KT 7SM SCT040 33/24 A3006',
  '09007KT 10SM SCT035 31/22 A3005',
  '07008KT 10SM FEW040 28/17 A3012',
  '03009KT 10SM SCT030 22/13 A3016',
  '35010KT 10SM BKN030 17/09 A3020',
][month - 1];
