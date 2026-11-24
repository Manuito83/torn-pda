import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/basket_trip.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

import 'stock_documents.dart';

void main() {
  // Hawaii, private ticket: 89 minutes back
  final now = utc('14:06:33');
  final arrival = utc('15:35:00');
  final basalt = forecastItem(
    10,
    'haw-basalt-point',
    quantity: 485,
    listedAt: utc('14:05:00'),
    now: now,
    arrival: arrival,
  );
  final pele = forecastItem(11, 'haw-pele-charm', quantity: 0, listedAt: utc('14:05:00'), now: now, arrival: arrival);

  BasketTrip hawaii(List<({BasketItem item, int quantity})> lines, {TravelLimit? limit}) => basketTrip(
    lines,
    feePercent: 10,
    now: now,
    arrival: arrival,
    country: CountryName.HAWAII,
    ticket: TravelTicket.private,
    limit: limit,
  );

  test('totals use the profit after the fee', () {
    final trip = hawaii([(item: basalt, quantity: 20), (item: pele, quantity: 5)]);
    expect(trip.units, 25);
    expect(trip.cost, 25000);
    expect(trip.profit, 25 * 800);

    const unknown = (itemId: 1, cost: 1000, marketValue: 2000, forecast: null);
    expect(hawaii([(item: basalt, quantity: 20), (item: unknown, quantity: 3)]).units, 23);
  });

  test('nothing empty means leaving on landing', () {
    final trip = hawaii([(item: basalt, quantity: 20)]);
    expect(trip.wait, isNull);
    expect(trip.back, (from: utc('17:04:00'), to: utc('17:04:00')));
  });

  test('already landed leaves from now, not from landing', () {
    final landed = utc('12:00:00');
    final here = forecastItem(
      10,
      'haw-basalt-point',
      quantity: 485,
      listedAt: utc('14:05:00'),
      now: now,
      arrival: landed,
    );
    final trip = basketTrip(
      [(item: here, quantity: 20)],
      feePercent: 10,
      now: now,
      arrival: landed,
      country: CountryName.HAWAII,
      ticket: TravelTicket.private,
    );
    expect(trip.back, (from: utc('15:35:33'), to: utc('15:35:33')));
  });

  test('empty item waits for its restock window', () {
    final trip = hawaii([(item: basalt, quantity: 20), (item: pele, quantity: 5)]);
    expect(trip.wait!.from.toUtc(), utc('15:54:45'));
    expect(trip.wait!.to.toUtc(), utc('16:14:41'));
    expect(trip.wait!.confidence, 73);
    expect(trip.back.from.toUtc(), utc('17:23:45'));
    expect(trip.back.to.toUtc(), utc('17:43:41'));
    expect(trip.waitUnknown, isFalse);
  });

  test('two empty items wait for the later one', () {
    final suitcase = forecastItem(
      12,
      'haw-large-suitcase',
      quantity: 0,
      listedAt: utc('14:05:00'),
      now: now,
      arrival: arrival,
    );
    final trip = hawaii([(item: pele, quantity: 5), (item: suitcase, quantity: 5)]);
    expect(trip.wait!.from.toUtc(), utc('17:29:03'));
    expect(trip.wait!.to.toUtc(), utc('18:41:23'));
    expect(trip.wait!.confidence, 73);
  });

  test('late when the wait passes the last departure', () {
    final energy = (at: utc('17:30:00'), reason: TravelClock.energy);
    final trip = hawaii([(item: pele, quantity: 5)], limit: energy);
    expect(trip.lastDeparture!.toUtc(), utc('16:01:00'));
    expect(trip.late, isTrue);
    expect(hawaii([(item: basalt, quantity: 5)], limit: energy).late, isFalse);
    expect(hawaii([(item: pele, quantity: 5)], limit: (at: utc('17:43:41'), reason: TravelClock.energy)).late, isFalse);
    expect(hawaii([(item: pele, quantity: 5)], limit: (at: utc('17:43:40'), reason: TravelClock.energy)).late, isTrue);
  });

  test('Ketamine no longer restocked has no wait', () {
    final ketamineNow = utc('14:52:00');
    final landing = ketamineNow.add(const Duration(minutes: 110));
    final ketamine = forecastItem(
      13,
      'arg-ketamine',
      quantity: 0,
      listedAt: ketamineNow,
      now: ketamineNow,
      arrival: landing,
    );
    final trip = basketTrip(
      [(item: ketamine, quantity: 10)],
      feePercent: 10,
      now: ketamineNow,
      arrival: landing,
      country: CountryName.ARGENTINA,
      ticket: TravelTicket.private,
    );
    expect(trip.wait, isNull);
    expect(trip.waitUnknown, isTrue);
  });

  test('Chalcedony restock too uncertain gives no wait', () {
    final chalcedonyNow = utc('14:02:05');
    final landing = utc('15:52:00');
    final chalcedony = forecastItem(
      14,
      'arg-chalcedony-point',
      quantity: 0,
      listedAt: chalcedonyNow,
      now: chalcedonyNow,
      arrival: landing,
    );
    final trip = basketTrip(
      [(item: chalcedony, quantity: 10)],
      feePercent: 10,
      now: chalcedonyNow,
      arrival: landing,
      country: CountryName.ARGENTINA,
      ticket: TravelTicket.private,
      limit: (at: utc('18:00:00'), reason: TravelClock.energy),
    );
    expect(trip.wait, isNull);
    expect(trip.waitUnknown, isTrue);
    expect(trip.late, isFalse);
  });
}
