import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/basket_ready.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

import 'stock_documents.dart';

void main() {
  final now = utc('14:06:33');
  DateTime after(int minutes) => now.add(Duration(minutes: minutes));

  BasketFlight flight(CountryName traveling, int landsIn, {TravelTicket flightTicket = TravelTicket.private}) => (
    traveling: traveling,
    landsAt: after(landsIn),
    ticket: TravelTicket.private,
    flightTicket: flightTicket,
    reductionPercent: 0,
  );

  BasketItem arriving(int itemId, int units, {int margin = 0}) => (
    itemId: itemId,
    cost: 1000,
    marketValue: 2000,
    forecast: (
      stock: units,
      history: StockHistory(points: [(at: 0, quantity: 500)]),
      restock: (state: RestockState.unknown, at: null, delay: Duration.zero, margin: Duration.zero, confidence: 0),
      perSecond: null,
      arrival: (units: units, margin: margin, top: units + margin),
    ),
  );

  Basket basket(String countryCode, Map<int, int> items) =>
      Basket(countryCode: countryCode, items: items, savedAt: utc('13:00:00'));

  test('in Torn, one basket ready and one empty', () {
    final torn = flight(CountryName.TORN, -180);
    final hawaii = basket('haw', {1: 20});
    final argentina = basket('arg', {2: 10});
    BasketItem real(int itemId, String name, int quantity, CountryName country) => forecastItem(
      itemId,
      name,
      quantity: quantity,
      listedAt: utc('14:05:00'),
      now: now,
      arrival: nextBasketTrip(country, torn, now: now).arrival,
    );

    final ready = basketReady(
      hawaii,
      {1: real(1, 'haw-basalt-point', 485, CountryName.HAWAII)},
      flight: torn,
      feePercent: 10,
      now: now,
    )!;
    final empty = basketReady(
      argentina,
      {2: real(2, 'arg-chalcedony-point', 0, CountryName.ARGENTINA)},
      flight: torn,
      feePercent: 10,
      now: now,
    )!;

    expect((ready.readiness, ready.leaveAt, ready.arrival), (BasketReadiness.ready, now, utc('15:35:33')));
    expect((ready.trip.cost, ready.trip.profit), (20000, 20 * 800));
    expect(empty.readiness, BasketReadiness.notReady);
    expect(readySummary([ready, empty]), (ready: 1, partial: 0));
  });

  test('the next trip counts, not this one', () {
    final japan = basketReady(
      basket('jap', {1: 30, 2: 10}),
      {1: arriving(1, 40), 2: arriving(2, 6)},
      flight: flight(CountryName.JAPAN, 60),
      feePercent: 10,
      now: now,
    )!;
    expect((japan.readiness, japan.leaveAt, japan.arrival), (BasketReadiness.partial, after(209), after(358)));
    expect(japan.trip.back, (from: after(507), to: after(507)));
    expect(readySummary([japan]), (ready: 0, partial: 1));

    final mexico = basketReady(
      basket('mex', {1: 5}),
      {1: arriving(1, 20)},
      flight: flight(CountryName.MEXICO, -5, flightTicket: TravelTicket.standard),
      feePercent: 10,
      now: now,
    )!;
    expect((mexico.readiness, mexico.leaveAt, mexico.arrival), (BasketReadiness.ready, after(24), after(41)));
  });

  test('ready counts the forecast, not the low end', () {
    final mexico = basketReady(
      basket('mex', {1: 20}),
      {1: arriving(1, 20, margin: 8)},
      flight: flight(CountryName.MEXICO, -5, flightTicket: TravelTicket.standard),
      feePercent: 10,
      now: now,
    )!;
    expect(mexico.readiness, BasketReadiness.ready);
  });

  test('flying back to Torn leaves on landing', () {
    final hawaii = basketReady(
      basket('haw', {1: 10, 2: 5}),
      {1: arriving(1, 0), 2: arriving(2, 30)},
      flight: flight(CountryName.TORN, 30),
      feePercent: 10,
      now: now,
    )!;
    expect((hawaii.leaveAt, hawaii.arrival), (after(30), after(119)));
    expect(hawaii.readiness, BasketReadiness.partial);

    final soldOut = basketReady(
      basket('haw', {1: 10, 3: 5}),
      {1: arriving(1, 0)},
      flight: flight(CountryName.TORN, 30),
      feePercent: 10,
      now: now,
    )!;
    expect((soldOut.readiness, soldOut.trip.notOnSale), (BasketReadiness.notReady, 5));
    expect(readySummary([]), (ready: 0, partial: 0));
  });
}
