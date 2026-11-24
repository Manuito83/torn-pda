import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

void main() {
  final now = DateTime(2026, 11, 26, 12);

  List<CountryName> fitBy(Duration window, {TravelTicket ticket = TravelTicket.standard}) =>
      tripsThatFit(now: now, limit: now.add(window), ticket: ticket);

  test('no limit without an active clock that has a time', () {
    final readyAt = {TravelClock.energy: now.add(const Duration(hours: 1)), TravelClock.drug: null};
    expect(travelLimit(readyAt: readyAt, active: {}, now: now), isNull);
    expect(travelLimit(readyAt: readyAt, active: {TravelClock.drug, TravelClock.nerve}, now: now), isNull);
    expect(tripsThatFit(now: now, limit: null, ticket: TravelTicket.standard).length, CountryName.values.length - 1);
  });

  test('the earliest active clock sets the limit', () {
    final readyAt = {
      TravelClock.energy: now.add(const Duration(minutes: 30)),
      TravelClock.nerve: now.add(const Duration(hours: 3)),
      TravelClock.booster: now.add(const Duration(hours: 2)),
    };
    final limit = travelLimit(readyAt: readyAt, active: {TravelClock.nerve, TravelClock.booster}, now: now)!;
    expect(limit.reason, TravelClock.booster);
    expect(limit.at, now.add(const Duration(hours: 2)));
  });

  test('only clocks still to come limit the trip', () {
    TravelLimit? limitWithEnergyAt(Duration fromNow) => travelLimit(
      readyAt: {TravelClock.energy: now.add(fromNow), TravelClock.drug: now.add(const Duration(hours: 2))},
      active: TravelClock.values.toSet(),
      now: now,
    );

    expect(limitWithEnergyAt(const Duration(minutes: -5))!.reason, TravelClock.drug);
    expect(limitWithEnergyAt(const Duration(seconds: -1))!.reason, TravelClock.drug);
    expect(limitWithEnergyAt(Duration.zero)!.reason, TravelClock.drug);
    expect(limitWithEnergyAt(const Duration(seconds: 1))!.reason, TravelClock.energy);

    final allReady = travelLimit(
      readyAt: {TravelClock.energy: now, TravelClock.oc: now.subtract(const Duration(hours: 1))},
      active: TravelClock.values.toSet(),
      now: now,
    );
    expect(allReady, isNull);
  });

  test('a round trip fits only if it ends by the limit', () {
    const canadaRoundTrip = Duration(minutes: 78);
    expect(fitBy(canadaRoundTrip - const Duration(seconds: 1)), [CountryName.MEXICO, CountryName.CAYMAN_ISLANDS]);
    expect(fitBy(canadaRoundTrip), [CountryName.MEXICO, CountryName.CAYMAN_ISLANDS, CountryName.CANADA]);
    expect(fitBy(canadaRoundTrip + const Duration(seconds: 1)), [
      CountryName.MEXICO,
      CountryName.CAYMAN_ISLANDS,
      CountryName.CANADA,
    ]);
  });

  test('profile clocks count from the server time', () {
    final profile = OwnProfileExtended.fromJson({
      'server_time': now.subtract(const Duration(minutes: 10)).millisecondsSinceEpoch ~/ 1000,
      'energy': {'fulltime': 300},
      'nerve': {'fulltime': 900},
      'cooldowns': {'drug': 0, 'medical': 0, 'booster': 0},
    });
    final readyAt = profileReadyAt(profile, now: now);

    expect(travelLimit(readyAt: readyAt, active: {TravelClock.energy, TravelClock.drug}, now: now), isNull);
    final limit = travelLimit(readyAt: readyAt, active: TravelClock.values.toSet(), now: now)!;
    expect(limit.reason, TravelClock.nerve);
    expect(limit.at, now.add(const Duration(minutes: 5)));
  });

  test('full bars do not limit when the server clock runs ahead', () {
    final profile = OwnProfileExtended.fromJson({
      'server_time': now.add(const Duration(seconds: 4)).millisecondsSinceEpoch ~/ 1000,
      'energy': {'fulltime': 0},
      'nerve': {'fulltime': 0},
      'cooldowns': {'drug': 0, 'medical': 0, 'booster': 0},
    });
    final readyAt = profileReadyAt(profile, now: now);

    expect(travelLimit(readyAt: readyAt, active: TravelClock.values.toSet(), now: now), isNull);
  });

  group('leave before', () {
    const flightBack = Duration(minutes: 149);

    OwnProfileExtended abroad({
      String state = 'Abroad',
      int drugSeconds = 0,
      String destination = 'Japan',
      String? method = 'Standard',
    }) => OwnProfileExtended.fromJson({
      'server_time': now.millisecondsSinceEpoch ~/ 1000,
      'energy': {'fulltime': 0},
      'nerve': {'fulltime': 0},
      'cooldowns': {'drug': drugSeconds, 'medical': 0, 'booster': 0},
      'status': {'state': state},
      'travel': {'destination': destination, 'method': method},
    });

    LeaveBefore? leave(
      OwnProfileExtended profile, {
      DateTime? oc,
      Set<TravelClock>? active,
      TravelTicket? usual = TravelTicket.wlt,
    }) => leaveBefore(
      profile,
      ocReadyAt: oc,
      active: active ?? TravelClock.values.toSet(),
      usualTicket: usual,
      reductionPercent: 30,
      now: now,
    );

    test('flight back uses the ticket the player flew with', () {
      final result = leave(abroad(drugSeconds: 5 * 3600))!;
      expect(result.at, now.add(const Duration(hours: 5)).subtract(flightBack));
      expect(result.reason, TravelClock.drug);
      expect(result.country, CountryName.JAPAN);
      expect(result.late, isFalse);
    });

    test('late only once the last departure has passed', () {
      expect(leave(abroad(drugSeconds: flightBack.inSeconds))!.late, isFalse);
      expect(leave(abroad(drugSeconds: flightBack.inSeconds - 1))!.late, isTrue);
      expect(leave(abroad(drugSeconds: 1))!.late, isTrue);
    });

    test('nothing without a clock still to come or when not abroad', () {
      expect(leave(abroad()), isNull);
      expect(leave(abroad(), oc: now), isNull);
      expect(leave(abroad(drugSeconds: 3600), active: {TravelClock.energy}), isNull);
      expect(leave(abroad(state: 'Traveling', drugSeconds: 3600)), isNull);
      expect(leave(abroad(destination: 'Atlantis', drugSeconds: 3600)), isNull);
    });

    test('an OC still to come limits the stay', () {
      expect(leave(abroad(), oc: now.add(const Duration(hours: 6)))!.reason, TravelClock.oc);
    });

    test('without the flight method the usual ticket counts, then Airstrip', () {
      final limit = now.add(const Duration(hours: 5));
      final noMethod = abroad(drugSeconds: 5 * 3600, method: null);
      expect(leave(noMethod)!.at, limit.subtract(const Duration(minutes: 75)));
      expect(
        leave(noMethod, usual: null)!.at,
        lastDepartureFrom(country: CountryName.JAPAN, limit: limit, ticket: TravelTicket.private, reductionPercent: 30),
      );
    });
  });

  test('flight ticket to ask', () {
    TravelTicket? ask({
      String state = 'Traveling',
      TravelTicket usual = TravelTicket.standard,
      bool dismissed = false,
    }) => flightTicketToAsk(state: state, method: 'Airstrip', usual: usual, dismissed: dismissed);

    expect(ask(), TravelTicket.private);
    expect(ask(usual: TravelTicket.private), isNull);
    expect(ask(dismissed: true), isNull);
    expect(ask(state: 'Abroad'), isNull);
  });

  test('saved basket expires after the standard flight plus one hour', () {
    final savedAt = DateTime(2026, 11, 27, 12);
    bool valid(Duration elapsed, {double reductionPercent = 0}) => savedForThisTrip(
      countryCode: "jap",
      savedAt: savedAt,
      shopCountryCode: "jap",
      now: savedAt.add(elapsed),
      reductionPercent: reductionPercent,
    );
    expect(valid(const Duration(minutes: 213 + 59, seconds: 59)), isTrue);
    expect(valid(const Duration(minutes: 213 + 60)), isFalse);
    expect(valid(const Duration(minutes: 192 + 59), reductionPercent: 10), isTrue);
    expect(valid(const Duration(minutes: 192 + 60), reductionPercent: 10), isFalse);
  });

  test('saved basket valid only for its shop and after saving', () {
    final savedAt = DateTime(2026, 11, 27, 12);
    bool valid(String countryCode, String shop, Duration elapsed) =>
        savedForThisTrip(countryCode: countryCode, savedAt: savedAt, shopCountryCode: shop, now: savedAt.add(elapsed));
    const fiveMinutes = Duration(minutes: 5);
    expect(valid("jap", "JAP", fiveMinutes), isTrue);
    expect(valid("jap", "chi", fiveMinutes), isFalse);
    expect(valid("jap", "jap", const Duration(seconds: -1)), isFalse);
    expect(valid("xyz", "xyz", fiveMinutes), isFalse);
  });

  group('arrival to Canada, standard ticket', () {
    // Canada 39 minutes, Mexico 24
    CountryArrival from(CountryName traveling, Duration landsIn, {TravelTicket? flightTicket}) => countryArrival(
      country: CountryName.CANADA,
      traveling: traveling,
      landsAt: now.add(landsIn),
      ticket: TravelTicket.standard,
      flightTicket: flightTicket,
      reductionPercent: 0,
      now: now,
    );
    DateTime after(int minutes) => now.add(Duration(minutes: minutes));

    test('from Torn, leaving now', () {
      final trip = from(CountryName.TORN, const Duration(hours: -3));
      expect((trip.leg, trip.arrival, trip.back, trip.leavesTorn), (TripLeg.home, after(39), after(78), now));
    });

    test('flying back to Torn adds what is left of the flight', () {
      final trip = from(CountryName.TORN, const Duration(minutes: 10, seconds: 30));
      const lands = Duration(seconds: 30);
      expect(
        (trip.leg, trip.arrival, trip.back, trip.leavesTorn),
        (TripLeg.toTorn, after(49).add(lands), after(88).add(lands), after(10).add(lands)),
      );
    });

    test('flying there', () {
      final flying = from(CountryName.CANADA, const Duration(minutes: 10));
      expect(
        (flying.leg, flying.arrival, flying.back, flying.backInTorn, flying.landed),
        (TripLeg.toThisCountry, after(10), after(88), after(49), false),
      );
    });

    test('already there', () {
      final landed = from(CountryName.CANADA, const Duration(days: -4));
      expect(
        (landed.leg, landed.arrival, landed.back, landed.backInTorn, landed.leavesTorn, landed.landed),
        (TripLeg.toThisCountry, after(78), after(78), after(39), now, true),
      );

      // Back by private, 27 minutes, then out by standard
      final private = from(CountryName.CANADA, const Duration(days: -4), flightTicket: TravelTicket.private);
      expect((private.arrival, private.back, private.backInTorn), (after(66), after(66), after(27)));
    });

    test('from elsewhere', () {
      final visiting = from(CountryName.MEXICO, const Duration(minutes: -5));
      expect(
        (visiting.leg, visiting.arrival, visiting.back, visiting.leavesTorn, visiting.landed),
        (TripLeg.elsewhere, after(63), after(102), after(24), true),
      );

      final flying = from(CountryName.MEXICO, const Duration(minutes: 10));
      expect(
        (flying.arrival, flying.back, flying.leavesTorn, flying.landed),
        (after(73), after(112), after(34), false),
      );

      // Back from Mexico by private, 17 minutes
      final private = from(CountryName.MEXICO, const Duration(minutes: -5), flightTicket: TravelTicket.private);
      expect((private.arrival, private.back), (after(56), after(95)));
    });
  });
}
