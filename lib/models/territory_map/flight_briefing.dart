import 'dart:math' as math;
import 'dart:ui';

import 'package:torn_flight/torn_flight.dart';

const _calmKnots = 3.0;
const _nightFrom = 0.5;

String? runwayInUse(List<RunwayEnd> ends, Weather weather, Offset near) {
  RunwayEnd? best;
  var bestHead = double.negativeInfinity, bestGap = double.infinity;
  for (final e in ends) {
    final head = weather.windKnots < _calmKnots
        ? 0.0
        : weather.windKnots * math.cos(weather.windFrom * degree - headingOfXZ(e.dx, e.dz));
    final gap = (Offset(e.x, e.z) - near).distance;
    if (head > bestHead + 0.5 || (head > bestHead - 0.5 && gap < bestGap)) {
      best = e;
      bestHead = head;
      bestGap = gap;
    }
  }
  return best?.name;
}

String dayOrNight(double dark) => dark >= _nightFrom ? 'Night' : 'Day';

String windCapsule(Weather weather) {
  if (weather.windKnots < 1) return 'Calm';
  final from = weather.windVariable ? 'variable' : '${weather.windFrom.round().toString().padLeft(3, '0')}°';
  return 'Wind $from ${weather.windKnots.round()} kt';
}
