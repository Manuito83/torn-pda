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
