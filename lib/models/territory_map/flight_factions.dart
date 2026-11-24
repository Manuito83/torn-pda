import 'dart:math' as math;

import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/faction_colors.dart';
import 'package:torn_pda/models/territory_map/map_state.dart';

const emblemMaxSide = 128;

FactionView flightFactions({
  required Map<String, Ownership> ownership,
  required Map<int, int> colors,
  required Iterable<TerritoryWar> wars,
  required int myFactionId,
  FactionEmblem? emblem,
}) {
  final paint = <String, int>{};
  final mine = <String>{};
  for (final MapEntry(key: code, value: owner) in ownership.entries) {
    final color = colors[owner.factionId];
    if (color != null) paint[code] = fillColor(color, lightTheme: false).toARGB32();
    if (myFactionId != 0 && owner.factionId == myFactionId) mine.add(code);
  }
  return FactionView(colors: paint, mine: mine, atWar: {for (final war in wars) war.territory}, emblem: emblem);
}

String? emblemUrl(String? tagImage) {
  if (tagImage == null || tagImage.isEmpty) return null;
  return tagImage.startsWith('http') ? tagImage : 'https://factiontags.torn.com/$tagImage';
}

({int width, int height}) emblemSize(int width, int height) {
  final long = math.max(width, height);
  if (long <= emblemMaxSide) return (width: width, height: height);
  final scale = emblemMaxSide / long;
  return (width: math.max(1, (width * scale).round()), height: math.max(1, (height * scale).round()));
}
