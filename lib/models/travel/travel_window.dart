import 'package:torn_pda/models/profile/own_profile_model.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/utils/country_check.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

enum TravelClock { energy, nerve, drug, medical, booster, oc }

const travelClockNames = {
  TravelClock.energy: 'Energy full',
  TravelClock.nerve: 'Nerve full',
  TravelClock.drug: 'Drug cooldown',
  TravelClock.medical: 'Medical cooldown',
  TravelClock.booster: 'Booster cooldown',
  TravelClock.oc: 'OC ready',
};

typedef TravelLimit = ({DateTime at, TravelClock reason});

/// Earliest active clock still to come
TravelLimit? travelLimit({
  required Map<TravelClock, DateTime?> readyAt,
  required Set<TravelClock> active,
  required DateTime now,
}) {
  TravelLimit? limit;
  for (final clock in TravelClock.values) {
    final at = readyAt[clock];
    if (!active.contains(clock) || at == null || !at.isAfter(now)) continue;
    if (limit == null || at.isBefore(limit.at)) limit = (at: at, reason: clock);
  }
  return limit;
}

/// Bar and cooldown ready times
Map<TravelClock, DateTime?> profileReadyAt(OwnProfileExtended profile, {required DateTime now}) {
  final base = profile.serverTime == null ? now : DateTime.fromMillisecondsSinceEpoch(profile.serverTime! * 1000);
  DateTime? after(int? seconds) => seconds == null || seconds <= 0 ? null : base.add(Duration(seconds: seconds));
  return {
    TravelClock.energy: after(profile.energy?.fulltime),
    TravelClock.nerve: after(profile.nerve?.fulltime),
    TravelClock.drug: after(profile.cooldowns?.drug),
    TravelClock.medical: after(profile.cooldowns?.medical),
    TravelClock.booster: after(profile.cooldowns?.booster),
  };
}

/// Ticket worth offering as the usual one
TravelTicket? flightTicketToAsk({
  required String? state,
  required String? method,
  required TravelTicket? usual,
  required bool dismissed,
}) {
  if (dismissed || !isTraveling(state: state)) return null;
  final flight = TravelTimes.ticketFromApiMethod(method);
  return flight != null && flight != usual ? flight : null;
}

/// Round trips back by [limit], shortest first
List<CountryName> tripsThatFit({
  required DateTime now,
  required DateTime? limit,
  required TravelTicket ticket,
  double reductionPercent = 0,
}) {
  final roundTrips = <CountryName, int>{
    for (final country in CountryName.values)
      if (country != CountryName.TORN)
        country:
            2 *
            TravelTimes.travelTimeMinutesOneWay(
              countryCode: country,
              ticket: ticket,
              reductionPercent: reductionPercent,
            ),
  };
  return roundTrips.keys
      .where((c) => limit == null || !now.add(Duration(minutes: roundTrips[c]!)).isAfter(limit))
      .toList()
    ..sort((a, b) => roundTrips[a]!.compareTo(roundTrips[b]!));
}

DateTime lastDepartureFrom({
  required CountryName country,
  required DateTime limit,
  required TravelTicket ticket,
  double reductionPercent = 0,
}) {
  final flightBack = TravelTimes.travelTimeMinutesOneWay(
    countryCode: country,
    ticket: ticket,
    reductionPercent: reductionPercent,
  );
  return limit.subtract(Duration(minutes: flightBack));
}

const _savedTripMargin = Duration(hours: 1);

// Standard ticket gives the longest flight
bool savedForThisTrip({
  required String countryCode,
  required DateTime savedAt,
  required String shopCountryCode,
  required DateTime now,
  double reductionPercent = 0,
}) {
  final country = CountryHelper.fromCode(countryCode);
  if (country == null || shopCountryCode.toLowerCase() != countryCode.toLowerCase()) return false;
  final oneWay = Duration(
    minutes: TravelTimes.travelTimeMinutesOneWay(
      countryCode: country,
      ticket: TravelTicket.standard,
      reductionPercent: reductionPercent,
    ),
  );
  final age = now.difference(savedAt);
  return !age.isNegative && age < oneWay + _savedTripMargin;
}

enum TripLeg { home, toTorn, toThisCountry, elsewhere }

typedef CountryArrival = ({
  TripLeg leg,
  DateTime arrival,
  DateTime back,
  DateTime backInTorn,
  DateTime leavesTorn,
  bool landed,
});

/// Earliest arrival to [country]
CountryArrival countryArrival({
  required CountryName country,
  required CountryName traveling,
  required DateTime landsAt,
  required TravelTicket? ticket,
  // Flight back from where the player is
  TravelTicket? flightTicket,
  required double reductionPercent,
  required DateTime now,
}) {
  Duration oneWay(CountryName to, TravelTicket? ticket) => Duration(
    minutes: TravelTimes.travelTimeMinutesOneWay(countryCode: to, ticket: ticket, reductionPercent: reductionPercent),
  );
  final there = oneWay(country, ticket);
  if (traveling == CountryName.TORN && !landsAt.isAfter(now)) {
    final back = now.add(there * 2);
    return (leg: TripLeg.home, arrival: now.add(there), back: back, backInTorn: back, leavesTorn: now, landed: false);
  }

  final secondsLeft = landsAt.difference(now).inSeconds;
  final landed = secondsLeft <= 0;
  final start = now.add(Duration(seconds: landed ? 0 : secondsLeft));
  if (traveling == CountryName.TORN) {
    final back = start.add(there * 2);
    return (
      leg: TripLeg.toTorn,
      arrival: start.add(there),
      back: back,
      backInTorn: back,
      leavesTorn: start,
      landed: landed,
    );
  }
  if (traveling == country) {
    final thereNow = oneWay(country, flightTicket ?? ticket);
    final backInTorn = start.add(thereNow);
    // Already there: next round trip
    final nextTrip = backInTorn.add(there);
    return (
      leg: TripLeg.toThisCountry,
      arrival: landed ? nextTrip : landsAt,
      back: landed ? nextTrip : start.add(thereNow * 2),
      backInTorn: backInTorn,
      leavesTorn: start,
      landed: landed,
    );
  }
  final leavesTorn = start.add(oneWay(traveling, flightTicket ?? ticket));
  final arrival = leavesTorn.add(there);
  final back = arrival.add(there);
  return (
    leg: TripLeg.elsewhere,
    arrival: arrival,
    back: back,
    backInTorn: back,
    leavesTorn: leavesTorn,
    landed: landed,
  );
}

/// Flight ticket, else the usual one
TravelTicket returnTicket(Travel? travel, TravelTicket? usual) =>
    TravelTimes.ticketFromApiMethod(travel?.method) ?? usual ?? TravelTicket.private;

typedef LeaveBefore = ({DateTime at, TravelClock reason, CountryName country, bool late});

/// Abroad, last departure to be back
LeaveBefore? leaveBefore(
  OwnProfileExtended profile, {
  required DateTime? ocReadyAt,
  required Set<TravelClock> active,
  required TravelTicket? usualTicket,
  required double reductionPercent,
  required DateTime now,
}) {
  final country = CountryHelper.fromName(profile.travel?.destination);
  if (profile.status?.state != 'Abroad' || country == CountryName.TORN) return null;

  final limit = travelLimit(
    readyAt: profileReadyAt(profile, now: now)..[TravelClock.oc] = ocReadyAt,
    active: active,
    now: now,
  );
  if (limit == null) return null;

  final at = lastDepartureFrom(
    country: country,
    limit: limit.at,
    ticket: returnTicket(profile.travel, usualTicket),
    reductionPercent: reductionPercent,
  );
  return (at: at, reason: limit.reason, country: country, late: at.isBefore(now));
}

/// Player's OC ready time, from v2
({DateTime at, bool incomplete})? ocReadyAt({required Object? crime, required int playerId}) {
  if (crime is! Map) return null;
  final readyAt = crime['ready_at'];
  if (readyAt is! int) return null;
  if (crime['status'] != 'Recruiting' && crime['status'] != 'Planning') return null;

  final slots = crime['slots'] is List ? crime['slots'] as List : const [];
  final playerIn = slots.any((s) => s is Map && s['user'] is Map && s['user']['id'] == playerId);
  if (!playerIn) return null;

  // Same estimate as the profile: a day per empty slot
  final emptySlots = slots.where((s) => s is Map && s['user'] == null).length;
  return (
    at: DateTime.fromMillisecondsSinceEpoch(readyAt * 1000).add(Duration(hours: 24 * emptySlots)),
    incomplete: emptySlots > 0,
  );
}
