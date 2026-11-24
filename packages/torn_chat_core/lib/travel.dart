/// Direction of a player's travel based on the status description
enum TravelDirection { outbound, returning, none }

final _outbound = RegExp(r'^Traveling (?:from Torn )?to (.+)$');
final _returning = RegExp(r'^(?:Returning to Torn from (.+)|Traveling from (.+) to Torn)$');

/// Trip country, null if none
(String, TravelDirection)? parseTrip(String description) {
  final text = description.trim();
  final back = _returning.firstMatch(text);
  if (back != null) return (back[1] ?? back[2]!, TravelDirection.returning);
  final out = _outbound.firstMatch(text);
  return out == null ? null : (out[1]!, TravelDirection.outbound);
}
