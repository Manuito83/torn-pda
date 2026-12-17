import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/items_model.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart';
import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/providers/foreign_stock_basket_controller.dart';
import 'package:torn_pda/providers/foreign_stock_forecast_controller.dart';
import 'package:torn_pda/utils/sembast_db.dart';
import 'package:torn_pda/utils/shared_prefs.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

import '../chat/chat_fakes.dart' show useTempPathProvider;
import '../models/stock_documents.dart';

void main() {
  useTempPathProvider();

  final savedAt = DateTime(2026, 11, 27, 12);
  final reads = <String>[];
  final counted = <String>[];
  final failing = <String>{};
  var network = Future<void>.value();
  var tourismDay = false;

  ForeignStockBasketController controller() => ForeignStockBasketController(
    forecasts: ForeignStockForecastController(
      read: (codeName) async {
        reads.add(codeName);
        await network;
        if (failing.contains(codeName)) throw Exception('offline');
        return document(codeName);
      },
    ),
    tourismDay: () => tourismDay,
    count: counted.add,
  );

  setUp(() async {
    await PrefsDatabase.clearAll();
    await Prefs().setStockCapacity(28);
    counted.clear();
    reads.clear();
    failing.clear();
    network = Future.value();
    tourismDay = false;
  });

  test('shop capacity wins until a manual one', () async {
    await Prefs().setForeignStocksShopCapacity(30);
    final basket = controller();
    await basket.load();
    expect(basket.capacity, 30);
    tourismDay = true;
    expect(basket.capacity, 60);
    tourismDay = false;

    await basket.add("can", 206, quantity: 6, now: savedAt);
    // Stored baskets must not be read again
    await Prefs().setForeignStocksBaskets({});
    await basket.setCapacity(20);
    expect((basket.baseCapacity, basket.capacity), (20, 20));
    expect((await Prefs().getForeignStocksShopCapacity(), await Prefs().getStockCapacity()), (null, 20));
    expect(basket.basket("can")!.items, {206: 6});
  });

  test('quantities change without losing the saved alternative', () async {
    final basket = controller();
    await basket.load();

    await basket.add("can", 206, quantity: 6, alternativeId: 197, now: savedAt);
    await basket.add("can", 367, quantity: 21, now: savedAt);
    await basket.setQuantity("can", 206, 10, now: savedAt);
    expect(basket.basket("can")!.items, {206: 10, 367: 21});
    expect(basket.basket("can")!.alternatives, {206: 197});

    final later = savedAt.add(const Duration(days: 1));
    await basket.repeat("can", now: later);
    await basket.repeat("haw", now: later);
    final reloaded = controller();
    await reloaded.load();
    expect(reloaded.countries, ["can"]);
    expect(reloaded.basket("can")!.items, {206: 10, 367: 21});
    expect(reloaded.basket("can")!.alternatives, {206: 197});
    expect(reloaded.basket("can")!.savedAt, later);

    await reloaded.setQuantity("can", 206, 0);
    expect(reloaded.basket("can")!.items, {367: 21});
    expect(reloaded.basket("can")!.alternatives, isEmpty);
    await reloaded.setQuantity("can", 367, 0);
    expect(reloaded.basket("can"), isNull);
  });

  test('an item counts once when added, a trip only with a basket', () async {
    final basket = controller();
    await basket.load();
    await basket.add("can", 206, quantity: 6, type: ItemType.PLUSHIE, now: savedAt);
    await basket.add("can", 206, quantity: 9, type: ItemType.PLUSHIE, now: savedAt);
    basket.countTrip("haw", profit: 700000);
    expect(counted, ['basket_add_plushie']);

    basket.countTrip("can", profit: 700000);
    expect(counted, ['basket_add_plushie', 'basket_trip', 'basket_profit_500k']);
  });

  test('an item without quantity takes the room left, at least one', () async {
    final basket = controller();
    await basket.load();
    await basket.add("can", 206, quantity: 20, now: savedAt);
    await basket.add("can", 367, now: savedAt);
    await basket.add("can", 197, now: savedAt);
    expect(basket.basket("can")!.items, {206: 20, 367: 8, 197: 1});
  });

  test('basket and leave before use the same ticket', () async {
    final basket = controller();
    await basket.load();
    await basket.add("mex", 1, quantity: 1, now: savedAt);
    final now = DateTime.utc(2026, 11, 27, 12);
    final profile = OwnProfileExtended.fromJson({
      'server_time': now.millisecondsSinceEpoch ~/ 1000,
      'energy': {'fulltime': 5 * 3600},
      'nerve': {'fulltime': 0},
      'cooldowns': {'drug': 0, 'medical': 0, 'booster': 0},
      'status': {'state': 'Abroad'},
      'travel': {'destination': 'Mexico', 'method': 'Airstrip', 'timestamp': now.millisecondsSinceEpoch ~/ 1000 - 600},
    });
    final active = {TravelClock.energy};
    final flight = basketFlight(profile.travel, ticket: TravelTicket.business, reductionPercent: 0);
    final limit = travelLimit(
      readyAt: profileReadyAt(profile, now: now),
      active: active,
      now: now,
    );

    final trip = basket.view("mex", const [], flight: flight, feePercent: 10, limit: limit, now: now)!.trip;
    final leave = leaveBefore(
      profile,
      ocReadyAt: null,
      active: active,
      usualTicket: TravelTicket.business,
      reductionPercent: 0,
      now: now,
    )!;
    expect(trip.lastDeparture, leave.at);
  });

  group('Hawaii', () {
    // Home, private ticket: 89 minutes there
    final now = utc('14:06:33');
    final flight = (
      traveling: CountryName.TORN,
      landsAt: utc('12:00:00'),
      ticket: TravelTicket.private,
      flightTicket: TravelTicket.private,
      reductionPercent: 0.0,
    );
    BasketStock stock(int itemId, String codeName, int quantity) => (
      itemId: itemId,
      codeName: codeName,
      cost: 1000,
      marketValue: 2000,
      quantity: quantity,
      quantityAt: epoch('14:05:00'),
    );
    final stocks = [
      stock(10, 'haw-basalt-point', 485),
      stock(11, 'haw-pele-charm', 0),
      stock(12, 'haw-large-suitcase', 0),
    ];

    Future<ForeignStockBasketController> hawaiiBasket() async {
      await Prefs().setStockCapacity(400);
      final basket = controller();
      await basket.load();
      await basket.add("haw", 10, quantity: 1, now: now);
      await basket.add("haw", 11, quantity: 5, now: now);
      return basket;
    }

    test('Fill reads only basket items, and only when asked', () async {
      final basket = await hawaiiBasket();

      final before = basket.view("haw", stocks, flight: flight, feePercent: 10, now: now)!.trip;
      expect(before.units, 6);
      expect(reads, isEmpty);

      await basket.fill("haw", stocks, flight: flight, feePercent: 10, profile: null, now: now);
      expect(reads, ['haw-basalt-point', 'haw-pele-charm']);
      // Pele arrives empty and stays out
      expect(basket.basket("haw")!.items, {10: 377});

      final after = basket.view("haw", stocks, flight: flight, feePercent: 10, now: now)!.trip;
      expect(after.units, 377);
      expect(after.profit, 377 * 800);
    });

    test('a failed read leaves the basket as it was', () async {
      final basket = await hawaiiBasket();
      failing.add('haw-pele-charm');

      final ok = await basket.fill("haw", stocks, flight: flight, feePercent: 10, profile: null, now: now);
      expect(ok, isFalse);
      expect(basket.basket("haw")!.items, {10: 1, 11: 5});

      failing.clear();
      final retry = await basket.fill("haw", stocks, flight: flight, feePercent: 10, profile: null, now: now);
      expect(retry, isTrue);
      expect(basket.basket("haw")!.items, {10: 377});
    });

    test('two Fills share one read', () async {
      final basket = await hawaiiBasket();
      final pending = Completer<void>();
      network = pending.future;

      final first = basket.fill("haw", stocks, flight: flight, feePercent: 10, profile: null, now: now);
      final second = basket.fill("haw", stocks, flight: flight, feePercent: 10, profile: null, now: now);
      pending.complete();

      expect([await first, await second], [true, true]);
      expect(reads, ['haw-basalt-point', 'haw-pele-charm']);
      expect(basket.basket("haw")!.items, {10: 377});
      expect((await Prefs().getForeignStocksBaskets())["haw"]!.items, {10: 377});
    });

    test('items no longer on sale stay and take their room', () async {
      final basket = await hawaiiBasket();
      await basket.add("haw", 99, quantity: 50, now: now);

      await basket.fill("haw", stocks, flight: flight, feePercent: 10, profile: null, now: now);
      expect(basket.basket("haw")!.items, {99: 50, 10: 350});
      final view = basket.view("haw", stocks, flight: flight, feePercent: 10, now: now)!;
      expect((view.trip.units, view.trip.notOnSale, view.trip.profit), (400, 50, 350 * 800));
      expect(view.notOnSale, {99: 50});
      expect(view.lines.map((line) => (line.stock.itemId, line.quantity, line.profit)), [(10, 350, 350 * 800)]);

      await basket.add("haw", 99, quantity: 300, now: now);
      await basket.fill("haw", stocks, flight: flight, feePercent: 10, profile: null, now: now);
      expect(basket.basket("haw")!.items, {99: 300, 10: 100});
    });

    test('already there, buys now', () async {
      final basket = await hawaiiBasket();
      final there = (
        traveling: CountryName.HAWAII,
        landsAt: utc('12:00:00').subtract(const Duration(days: 4)),
        ticket: TravelTicket.private,
        flightTicket: TravelTicket.private,
        reductionPercent: 0.0,
      );

      final view = basket.view("haw", stocks, flight: there, feePercent: 10, now: now)!;
      expect(view.trip.back.from, now.add(const Duration(minutes: 89)));
    });

    test('view without a flight', () async {
      final basket = await hawaiiBasket();

      final view = basket.view("haw", stocks, flight: null, feePercent: 10, now: now)!;
      expect(view.timed, isFalse);
      expect(view.lines.map((line) => (line.stock.itemId, line.quantity, line.forecast)), [
        (10, 1, null),
        (11, 5, null),
      ]);
      expect(view.trip.units, 6);
      expect(reads, isEmpty);
    });
  });
}
