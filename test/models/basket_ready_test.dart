import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/basket_line_text.dart';
import 'package:torn_pda/models/travel/basket_ready.dart';
import 'package:torn_pda/models/travel/basket_trip.dart';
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
    expect(readySummary([ready, empty]), (ready: 1, partial: 0, buyNow: 0));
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
    expect(readySummary([japan]), (ready: 0, partial: 1, buyNow: 0));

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

  test('lines keep quantity and profit per item', () {
    final hawaii = basketReady(
      basket('haw', {1: 10, 2: 5, 3: 1}),
      {1: arriving(1, 30), 2: arriving(2, 0)},
      flight: flight(CountryName.TORN, -10),
      feePercent: 10,
      now: now,
    )!;
    expect(
      [for (final line in hawaii.lines) (line.itemId, line.quantity, line.profit)],
      [(1, 10, 10 * 800), (2, 5, 5 * 800)],
    );
  });

  test('units short per item and per basket', () {
    final hawaii = basketReady(
      basket('haw', {1: 10, 2: 8, 3: 5, 4: 3}),
      {1: arriving(1, 4), 2: arriving(2, 20), 3: arriving(3, 0)},
      flight: flight(CountryName.TORN, -10),
      feePercent: 10,
      now: now,
    )!;
    expect([for (final line in hawaii.lines) unitsShort(line.quantity, line.forecast)], [6, 0, 5]);
    expect(basketUnitsShort(hawaii.lines), 11);
    expect(unitsShort(5, null), 0);

    final covered = basketReady(
      basket('haw', {1: 10}),
      {1: arriving(1, 10)},
      flight: flight(CountryName.TORN, -10),
      feePercent: 10,
      now: now,
    )!;
    expect(basketUnitsShort(covered.lines), 0);
    expect(basketUnitsShort(const []), isNull);

    final unknown = basketReady(
      basket('haw', {1: 10, 2: 5}),
      {1: arriving(1, 10), 2: (itemId: 2, cost: 1000, marketValue: 2000, forecast: null)},
      flight: flight(CountryName.TORN, -10),
      feePercent: 10,
      now: now,
    )!;
    expect(basketUnitsShort(unknown.lines), isNull);
  });

  test('money short only when cost is above money', () {
    expect(moneyShort(50000, 20000), 30000);
    expect(moneyShort(50000, 50000), 0);
    expect(moneyShort(50000, 80000), 0);
    expect(moneyShort(50000, null), isNull);
  });

  test('leave countdown', () {
    expect(leaveInText(now, now), 'Leave now');
    expect(leaveInText(now.add(const Duration(seconds: 59)), now), 'Leave now');
    expect(leaveInText(after(45), now), 'Leave in 45m');
    expect(leaveInText(after(60), now), 'Leave in 1h 0m');
    expect(leaveInText(after(135), now), 'Leave in 2h 15m');
    expect(leaveInText(after(-5), now), 'Leave now');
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
    expect(readySummary([]), (ready: 0, partial: 0, buyNow: 0));
  });

  group('landed in the country', () {
    BasketTrip emptyTrip(DateTime at, {int notOnSale = 0}) => basketTrip(
      const [],
      feePercent: 10,
      now: at,
      arrival: at,
      country: CountryName.CANADA,
      ticket: TravelTicket.private,
      notOnSale: notOnSale,
    );

    test('only after landing in that country', () {
      expect(isHere(CountryName.CANADA, flight(CountryName.CANADA, -3), now), isTrue);
      expect(isHere(CountryName.CANADA, flight(CountryName.CANADA, 3), now), isFalse);
      expect(isHere(CountryName.CANADA, flight(CountryName.MEXICO, -3), now), isFalse);
      expect(isHere(CountryName.CANADA, flight(CountryName.TORN, -3), now), isFalse);
    });

    test('stock now covers the basket, short counts what is missing', () {
      final trip = emptyTrip(now);
      ReadyLine line(int itemId, int quantity, int? stock) => (
        itemId: itemId,
        quantity: quantity,
        profit: 0,
        forecast: stock == null ? null : (arriving(itemId, stock).forecast),
      );

      final all = basketHere(basket('can', {1: 10, 2: 5}), [line(1, 10, 12), line(2, 5, 5)], trip);
      expect((all.readiness, all.short), (BasketReadiness.ready, 0));

      final some = basketHere(basket('can', {1: 10, 2: 5}), [line(1, 10, 4), line(2, 5, 0)], trip);
      expect((some.readiness, some.short), (BasketReadiness.partial, 11));

      final none = basketHere(basket('can', {1: 10}), [line(1, 10, 0)], trip);
      expect((none.readiness, none.short), (BasketReadiness.notReady, 10));

      final unknown = basketHere(basket('can', {1: 10}), [line(1, 10, null)], trip);
      expect((unknown.readiness, unknown.short), (BasketReadiness.notReady, null));
    });

    test('an item no longer on sale leaves the basket short', () {
      final trip = emptyTrip(now, notOnSale: 3);
      final here = basketHere(basket('can', {1: 10, 2: 3}), [
        (itemId: 1, quantity: 10, profit: 0, forecast: arriving(1, 10).forecast),
      ], trip);
      expect((here.readiness, here.short), (BasketReadiness.partial, 3));
    });

    test('grey next trip, green right now', () {
      final landed = DateTime.utc(2026, 12, 5, 12, 54, 30);
      final BasketFlight canada = (
        traveling: CountryName.CANADA,
        landsAt: landed.subtract(const Duration(minutes: 3)),
        ticket: TravelTicket.private,
        flightTicket: TravelTicket.private,
        reductionPercent: 0,
      );
      final nextArrival = nextBasketTrip(CountryName.CANADA, canada, now: landed).arrival;
      final stockNow = itemForecast(
        read('can-crocus'),
        quantity: 1027,
        quantityAt: landed.millisecondsSinceEpoch ~/ 1000,
        now: landed,
        arrival: nextArrival,
      );
      final item = (itemId: 1, cost: 1000, marketValue: 2000, forecast: stockNow);
      final here = basketHere(basket('can', {1: 1027}), [
        (itemId: 1, quantity: 1027, profit: 0, forecast: stockNow),
      ], emptyTrip(landed));
      final card = basketReady(
        basket('can', {1: 1027}),
        {1: item},
        flight: canada,
        feePercent: 10,
        now: landed,
        here: here,
      )!;

      expect(stockNow.arrival!.units, 0);
      expect(card.readiness, BasketReadiness.notReady);
      expect(isHere(CountryName.CANADA, canada, landed), isTrue);
      expect((here.readiness, here.short), (BasketReadiness.ready, 0));
      expect(effectiveReadiness(card), BasketReadiness.ready);
      expect(readySummary([card]), (ready: 1, partial: 0, buyNow: 1));
    });
  });
}
