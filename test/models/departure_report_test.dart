import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/chaining/bars_model.dart';
import 'package:torn_pda/models/travel/departure_report.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

void main() {
  const now = 1764337000;
  const departed = now - 600;
  const arrival = now + 1500;

  Travel travel({
    String? destination = 'Canada',
    int? departed = departed,
    int? arrival = arrival,
    String? method = 'Airstrip',
  }) => Travel(destination: destination, departed: departed, timestamp: arrival, method: method);

  Map<String, Object>? report(Travel? travel, {int lastSent = 0}) =>
      departureReport(travel, lastSentDeparted: lastSent, now: now, version: '4.1.0');

  test('new trip abroad is reported once', () {
    expect(report(travel()), {
      'format': 2,
      'origin': 'Torn',
      'destination': 'Canada',
      'departed': departed,
      'arrival': arrival,
      'method': 'airstrip',
      'version': '4.1.0',
    });
    expect(report(travel(), lastSent: departed), isNull);
  });

  test('flight home names the country left behind', () {
    final minutes = TravelTimes.travelTimeMinutesOneWay(countryCode: CountryName.JAPAN, ticket: TravelTicket.private);
    final home = travel(destination: 'Torn', arrival: departed + minutes * 60);
    expect(report(home)?['origin'], 'Japan');
    expect(report(travel(destination: 'Torn', arrival: now + 1))?.containsKey('origin'), isFalse);
  });

  test('landed trips are not reported', () {
    expect(report(travel(destination: 'Torn', departed: now - 3000, arrival: now - 60)), isNull);
    expect(report(travel(arrival: now)), isNull);
  });

  test('incomplete or odd status is skipped', () {
    expect(report(null), isNull);
    expect(report(travel(destination: null)), isNull);
    expect(report(travel(destination: '')), isNull);
    expect(report(travel(departed: 0)), isNull);
    expect(report(travel(arrival: departed)), isNull);
    expect(report(travel(method: 'Rocket')), isNull);
    expect(report(travel(method: null)), isNull);
  });
}
