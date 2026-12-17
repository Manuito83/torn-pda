enum TornCelebration {
  awareness('Awareness Awareness Week'),
  roadTrip('Weekend Road Trip'),
  valentine("Valentine's Day"),
  employee('Employee Appreciation Day'),
  stPatrick("St Patrick's Day"),
  easter('Easter Egg Hunt'),
  fourTwenty('420 Day'),
  museum('Museum Day'),
  bloodDonor('World Blood Donor Day'),
  population('World Population Day'),
  tiger('World Tiger Day'),
  beer('International Beer Day'),
  elimination('Elimination'),
  tourism('Tourism Day'),
  caffeineCon('CaffeineCon'),
  halloween('Halloween'),
  diabetes('World Diabetes Day'),
  anniversary('Torn Anniversary'),
  blackFriday('Black Friday'),
  slashWednesday('Slash Wednesday'),
  christmasTown('Christmas Town');

  final String title;

  const TornCelebration(this.title);
}

// Header theme setting, or a celebration name
const menuHeaderAuto = 'auto';
const menuHeaderCity = 'city';

DateTime easterSunday(int year) {
  final a = year % 19, b = year ~/ 100, c = year % 100;
  final d = b ~/ 4, e = b % 4;
  final f = (b + 8) ~/ 25, g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final l = (32 + 2 * e + 2 * (c ~/ 4) - h - c % 4) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final n = h + l - 7 * m + 114;
  return DateTime.utc(year, n ~/ 31, n % 31 + 1);
}

DateTime _nthWeekday(int year, int month, int weekday, int n) {
  final first = DateTime.utc(year, month).weekday;
  return DateTime.utc(year, month, 1 + (weekday - first + 7) % 7 + 7 * (n - 1));
}

// First and last UTC day, both included
(DateTime, DateTime) celebrationDays(TornCelebration celebration, int year) {
  (DateTime, DateTime) fixed(int month, int from, int to) =>
      (DateTime.utc(year, month, from), DateTime.utc(year, month, to));
  (DateTime, DateTime) aroundFirstFriday(int month) {
    final friday = _nthWeekday(year, month, DateTime.friday, 1);
    return (friday.subtract(const Duration(days: 1)), friday.add(const Duration(days: 1)));
  }

  switch (celebration) {
    case TornCelebration.awareness:
      return fixed(1, 15, 21);
    case TornCelebration.roadTrip:
      return (DateTime.utc(year, 1, 31), DateTime.utc(year, 2, 2));
    case TornCelebration.valentine:
      return fixed(2, 13, 15);
    case TornCelebration.employee:
      return aroundFirstFriday(3);
    case TornCelebration.stPatrick:
      return fixed(3, 16, 18);
    case TornCelebration.easter:
      final thursday = easterSunday(year).subtract(const Duration(days: 3));
      return (thursday, thursday.add(const Duration(days: 6)));
    case TornCelebration.fourTwenty:
      return fixed(4, 19, 21);
    case TornCelebration.museum:
      return fixed(5, 17, 19);
    case TornCelebration.bloodDonor:
      return fixed(6, 13, 15);
    case TornCelebration.population:
      return fixed(7, 10, 12);
    case TornCelebration.tiger:
      return fixed(7, 28, 30);
    case TornCelebration.beer:
      return aroundFirstFriday(8);
    case TornCelebration.elimination:
      return fixed(9, 5, 18);
    case TornCelebration.tourism:
      return fixed(9, 26, 28);
    case TornCelebration.caffeineCon:
      return fixed(10, 14, 16);
    case TornCelebration.halloween:
      return (DateTime.utc(year, 10, 25), DateTime.utc(year, 11, 1));
    case TornCelebration.diabetes:
      return fixed(11, 13, 15);
    case TornCelebration.anniversary:
      return fixed(11, 15, 15);
    case TornCelebration.blackFriday:
      final friday = _nthWeekday(year, 11, DateTime.thursday, 4).add(const Duration(days: 1));
      return (friday, friday);
    case TornCelebration.slashWednesday:
      return fixed(12, 10, 12);
    case TornCelebration.christmasTown:
      return fixed(12, 19, 31);
  }
}

// When two overlap, the shortest wins
TornCelebration? celebrationOn(DateTime moment) {
  final year = moment.toUtc().year;
  TornCelebration? active;
  Duration? shortest;
  for (final celebration in celebrationsOn(moment)) {
    final (first, last) = celebrationDays(celebration, year);
    final length = last.difference(first);
    if (shortest == null || length < shortest) {
      active = celebration;
      shortest = length;
    }
  }
  return active;
}

// Every one running that day
List<TornCelebration> celebrationsOn(DateTime moment) {
  final utc = moment.toUtc();
  final today = DateTime.utc(utc.year, utc.month, utc.day);
  bool running(TornCelebration celebration) {
    final (first, last) = celebrationDays(celebration, utc.year);
    return !today.isBefore(first) && !today.isAfter(last);
  }

  return TornCelebration.values.where(running).toList();
}

// Null shows the city
TornCelebration? menuHeaderCelebration(String setting, DateTime now, Iterable<TornCelebration> drawn) {
  if (setting == menuHeaderCity) return null;
  final wanted = setting == menuHeaderAuto ? celebrationOn(now) : TornCelebration.values.asNameMap()[setting];
  return drawn.contains(wanted) ? wanted : null;
}
