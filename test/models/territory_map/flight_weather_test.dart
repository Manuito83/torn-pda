import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/flight_weather.dart';

const _taf =
    'TAF KBPT 250522Z 2506/2606 35012KT P6SM BKN035 OVC100 TEMPO 2508/2510 3SM BR '
    'FM251400 34012G20KT P6SM SCT250 FM251800 33014G22KT P6SM SKC';

void main() {
  final observed = DateTime.utc(2026, 11, 25, 8, 53);

  WeatherFile file({String? taf = _taf}) => parseWeatherFile(
    '{"station":"KBPT","metar":"METAR KBPT 250853Z 32009KT 10SM CLR 07/04 A3022",'
    '"observed_at":${observed.millisecondsSinceEpoch ~/ 1000},"taf":${taf == null ? 'null' : '"$taf"'},'
    '"published_at":0}',
  );

  test('a report under 90 minutes is flown as it is', () {
    expect(flightReport(file(), observed.add(const Duration(minutes: 89))), contains('32009KT'));
  });

  test('an old report falls back to the forecast', () {
    expect(flightReport(file(), DateTime.utc(2026, 11, 25, 10, 30)), 'KBPT 35012KT P6SM BKN035 OVC100');
    expect(flightReport(file(), DateTime.utc(2026, 11, 25, 15)), 'KBPT 34012G20KT P6SM SCT250');
    expect(flightReport(file(), DateTime.utc(2026, 11, 26, 2)), 'KBPT 33014G22KT P6SM SKC');
  });

  test('without report or valid forecast, the month typical', () {
    expect(flightReport(file(), DateTime.utc(2026, 11, 26, 6)), typicalMetar(11));
    expect(flightReport(file(taf: null), DateTime.utc(2026, 11, 25, 12)), typicalMetar(11));
    expect(flightReport(null, DateTime.utc(2027, 7, 1)), typicalMetar(7));
  });

  test('forecast validity across a month end', () {
    const taf = 'TAF KBPT 301720Z 3018/0118 18008KT P6SM FEW040';
    expect(tafGroupAt(taf, DateTime.utc(2026, 12, 1, 6)), 'KBPT 18008KT P6SM FEW040');
    expect(tafGroupAt(taf, DateTime.utc(2026, 12, 1, 19)), isNull);
  });
}
