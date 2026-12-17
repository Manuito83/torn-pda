import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/items_model.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart';
import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

void main() {
  test('stocks skip unpriced rows', () {
    final model = ForeignStockInModel(
      countries: {
        'can': CountryDetails(
          stocks: [
            ForeignStock(id: 206, name: 'Xanax', quantity: 54, cost: 776146, countryCode: 'can')..timestamp = 1700,
            ForeignStock(id: 1, name: 'Unpriced', countryCode: 'can'),
          ],
        ),
      },
    );
    final items = ItemsModel(items: {'206': Item(marketValue: 830000)});

    expect(basketStocks(model, items, 'can'), [
      (itemId: 206, codeName: 'can-Xanax', cost: 776146, marketValue: 830000, quantity: 54, quantityAt: 1700),
    ]);
    expect(basketStocks(model, items, 'haw'), isEmpty);
  });

  test('flight needs a landing time, private when no ticket is set', () {
    expect(basketFlight(Travel(destination: 'Canada'), ticket: null, reductionPercent: 0), isNull);
    expect(basketFlight(null, ticket: TravelTicket.business, reductionPercent: 0), isNull);
    expect(basketFlight(Travel(destination: 'Canada', timestamp: 1764280000), ticket: null, reductionPercent: 30), (
      traveling: CountryName.CANADA,
      landsAt: DateTime.fromMillisecondsSinceEpoch(1764280000000),
      ticket: TravelTicket.private,
      flightTicket: TravelTicket.private,
      reductionPercent: 30.0,
    ));

    final home = basketFlight(
      Travel(destination: 'Torn', method: 'Airstrip', timestamp: 1764280000),
      ticket: TravelTicket.business,
      reductionPercent: 0,
    )!;
    expect((home.ticket, home.flightTicket), (TravelTicket.business, TravelTicket.business));
  });

  test('survives a round trip through JSON without empty items', () {
    final savedAt = DateTime(2026, 11, 27, 12);
    final basket = Basket(
      countryCode: "jap",
      items: {206: 6, 367: 21, 197: 0},
      alternatives: {206: 198, 197: 199},
      savedAt: savedAt,
    );
    final copy = Basket.fromJson(basket.toJson());
    expect(copy.countryCode, "jap");
    expect(copy.items, {206: 6, 367: 21});
    expect(copy.alternatives, {206: 198});
    expect(copy.units, 27);
    expect(copy.savedAt, savedAt);
  });
}
