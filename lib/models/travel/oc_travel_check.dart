import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';

class OcTravelCheck {
  final String name;
  final Duration untilReady;
  final bool incomplete;
  final List<CountryName> fits;

  const OcTravelCheck({required this.name, required this.untilReady, required this.incomplete, required this.fits});
}

/// Player's OC ready time, from v2
({DateTime at, bool incomplete})? ocReadyAt({required Object? crime, required int playerId, bool onlyOpen = true}) {
  if (crime is! Map) return null;
  final readyAt = crime['ready_at'];
  if (readyAt is! int) return null;
  if (onlyOpen && crime['status'] != 'Recruiting' && crime['status'] != 'Planning') return null;

  final slots = crime['slots'] is List ? crime['slots'] as List : const [];
  final playerIn = slots.any((s) => s is Map && s['user'] is Map && s['user']['id'] == playerId);
  if (!playerIn) return null;

  // Same estimate as the profile: a day per empty slot
  final emptySlots = slots.where((s) => s is Map && s['user'] == null).length;
  return (
    at: DateTime.fromMillisecondsSinceEpoch(readyAt * 1000).add(Duration(hours: 24 * emptySlots)),
    incomplete: emptySlots > 0,
  );
}

OcTravelCheck? checkOcBeforeTravel({
  required Object? crime,
  required int playerId,
  required DateTime now,
  required TravelTicket ticket,
  double reductionPercent = 0,
}) {
  final oc = ocReadyAt(crime: crime, playerId: playerId);
  if (oc == null) return null;

  var untilReady = oc.at.difference(now);
  if (untilReady.inMinutes <= 0) untilReady = Duration.zero;

  final fits = tripsThatFit(now: now, limit: now.add(untilReady), ticket: ticket, reductionPercent: reductionPercent);
  if (fits.length == CountryName.values.length - 1) return null;

  return OcTravelCheck(
    name: (crime as Map)['name'] as String? ?? 'OC',
    untilReady: untilReady,
    incomplete: oc.incomplete,
    fits: fits,
  );
}
