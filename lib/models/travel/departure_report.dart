import 'package:torn_pda/models/chaining/bars_model.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

// Null when not flying or already sent
Map<String, Object>? departureReport(
  Travel? travel, {
  required int lastSentDeparted,
  required int now,
  required String version,
}) {
  final destination = travel?.destination ?? '';
  final departed = travel?.departed ?? 0;
  final arrival = travel?.timestamp ?? 0;
  final method = travel?.method;

  if (destination.isEmpty || departed <= 0 || departed == lastSentDeparted) return null;
  if (arrival <= departed || arrival <= now) return null;
  if (TravelTimes.ticketFromApiMethod(method) == null) return null;

  return {
    'destination': destination,
    'departed': departed,
    'arrival': arrival,
    'method': method!.toLowerCase(),
    'version': version,
  };
}
