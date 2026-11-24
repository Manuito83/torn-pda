import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/menu_header/celebrations.dart';

void main() {
  test('easter starts on the Thursday before and lasts seven days', () {
    expect(easterSunday(2026), DateTime.utc(2026, 4, 5));
    expect(easterSunday(2027), DateTime.utc(2027, 3, 28));
    expect(celebrationOn(DateTime.utc(2026, 4, 1, 23, 59)), isNull);
    expect(celebrationOn(DateTime.utc(2026, 4, 2)), TornCelebration.easter);
    expect(celebrationOn(DateTime.utc(2026, 4, 8, 23, 59)), TornCelebration.easter);
    expect(celebrationOn(DateTime.utc(2026, 4, 9)), isNull);
    expect(celebrationOn(DateTime.utc(2027, 3, 25)), TornCelebration.easter);
    expect(celebrationOn(DateTime.utc(2027, 3, 31)), TornCelebration.easter);
    expect(celebrationOn(DateTime.utc(2027, 4, 1)), isNull);
  });

  test('first Friday of March and August, Thursday to Saturday', () {
    expect(celebrationOn(DateTime.utc(2026, 3, 4)), isNull);
    expect(celebrationOn(DateTime.utc(2026, 3, 5)), TornCelebration.employee);
    expect(celebrationOn(DateTime.utc(2026, 3, 7)), TornCelebration.employee);
    expect(celebrationOn(DateTime.utc(2026, 3, 8)), isNull);
    expect(celebrationOn(DateTime.utc(2027, 3, 4)), TornCelebration.employee);
    expect(celebrationOn(DateTime.utc(2027, 3, 7)), isNull);
    expect(celebrationOn(DateTime.utc(2026, 8, 5)), isNull);
    expect(celebrationOn(DateTime.utc(2026, 8, 6)), TornCelebration.beer);
    expect(celebrationOn(DateTime.utc(2026, 8, 8)), TornCelebration.beer);
    expect(celebrationOn(DateTime.utc(2026, 8, 9)), isNull);
  });

  test('black friday is the day after the fourth Thursday of November', () {
    expect(celebrationOn(DateTime.utc(2026, 11, 26)), isNull);
    expect(celebrationOn(DateTime.utc(2026, 11, 27)), TornCelebration.blackFriday);
    expect(celebrationOn(DateTime.utc(2026, 11, 28)), isNull);
    expect(celebrationOn(DateTime.utc(2027, 11, 26)), TornCelebration.blackFriday);
    expect(celebrationOn(DateTime.utc(2029, 11, 23)), TornCelebration.blackFriday);
    expect(celebrationOn(DateTime.utc(2029, 11, 30)), isNull);
  });

  test('the shortest celebration wins an overlap', () {
    expect(celebrationOn(DateTime.utc(2026, 11, 14)), TornCelebration.diabetes);
    expect(celebrationOn(DateTime.utc(2026, 11, 15)), TornCelebration.anniversary);
    expect(celebrationOn(DateTime.utc(2028, 4, 18)), TornCelebration.easter);
    expect(celebrationOn(DateTime.utc(2028, 4, 19)), TornCelebration.fourTwenty);
    expect(celebrationOn(DateTime.utc(2028, 4, 21)), TornCelebration.fourTwenty);
  });

  test('a day lists every celebration running', () {
    expect(celebrationsOn(DateTime.utc(2028, 4, 18, 23, 59)), [TornCelebration.easter]);
    expect(celebrationsOn(DateTime.utc(2028, 4, 19)), [TornCelebration.easter, TornCelebration.fourTwenty]);
    expect(celebrationsOn(DateTime.utc(2026, 11, 15)), [TornCelebration.diabetes, TornCelebration.anniversary]);
    expect(celebrationsOn(DateTime.utc(2026, 2, 3)), isEmpty);
  });

  test('days start and end at midnight UTC', () {
    expect(celebrationOn(DateTime.utc(2026, 12, 18, 23, 59, 59)), isNull);
    expect(celebrationOn(DateTime.utc(2026, 12, 19)), TornCelebration.christmasTown);
    expect(celebrationOn(DateTime.utc(2026, 12, 31, 23, 59, 59)), TornCelebration.christmasTown);
    expect(celebrationOn(DateTime.utc(2027, 1, 1)), isNull);
    expect(celebrationOn(DateTime.utc(2026, 12, 18, 23, 59).toLocal()), isNull);
    expect(celebrationOn(DateTime.utc(2026, 12, 19).toLocal()), TornCelebration.christmasTown);
    expect(celebrationOn(DateTime.utc(2026, 1, 31)), TornCelebration.roadTrip);
    expect(celebrationOn(DateTime.utc(2026, 2, 2, 23, 59)), TornCelebration.roadTrip);
    expect(celebrationOn(DateTime.utc(2026, 11, 1, 23, 59)), TornCelebration.halloween);
    expect(celebrationOn(DateTime.utc(2026, 11, 2)), isNull);
  });

  test('the header only follows celebrations that are drawn', () {
    const drawn = [TornCelebration.christmasTown];
    final christmas = DateTime.utc(2026, 12, 25);
    final halloween = DateTime.utc(2026, 10, 31);
    expect(menuHeaderCelebration(menuHeaderAuto, christmas, drawn), TornCelebration.christmasTown);
    expect(menuHeaderCelebration(menuHeaderAuto, halloween, drawn), isNull);
    expect(menuHeaderCelebration(menuHeaderCity, christmas, drawn), isNull);
    expect(menuHeaderCelebration('christmasTown', halloween, drawn), TornCelebration.christmasTown);
    expect(menuHeaderCelebration('halloween', halloween, drawn), isNull);
    expect(menuHeaderCelebration('carnival', christmas, drawn), isNull);
  });
}
