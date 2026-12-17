import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/trip_profit.dart';
import 'package:torn_pda/utils/travel/profit_formatter.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

void main() {
  test('profit of a UAE flower with fee and private ticket', () {
    final unit = unitProfit(marketValue: 60845, cost: 4500, feePercent: 3);

    expect(unit, 54520);
    expect(hourlyProfit(unit, country: CountryName.UAE, ticket: TravelTicket.private, reductionPercent: 0), 9087);
    expect(unitProfit(marketValue: 1000, cost: 950, feePercent: 10), -50);
  });

  test('signed money keeps the sign of a loss', () {
    expect(signedMoney(477100), '+\$477K');
    expect(signedMoney(-1500), '-\$1.5K');
    expect(signedMoney(500), '+\$500');
  });
}
