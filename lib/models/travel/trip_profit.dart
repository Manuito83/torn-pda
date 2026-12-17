import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

// Per unit, after the selling fee
int unitProfit({required int? marketValue, required int? cost, required int feePercent}) {
  final sellPrice = (marketValue ?? 1).toDouble();
  final fee = sellPrice * (feePercent / 100.0);
  return (sellPrice - fee - (cost ?? 1).toDouble()).round();
}

// Per unit and hour of round trip
int hourlyProfit(
  int unitProfit, {
  required CountryName? country,
  required TravelTicket? ticket,
  required double reductionPercent,
}) {
  final oneWay = TravelTimes.travelTimeMinutesOneWay(
    ticket: ticket,
    countryCode: country,
    reductionPercent: reductionPercent,
  );
  return (unitProfit / (oneWay * 2 / 60)).round();
}
