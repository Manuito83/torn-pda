import 'dart:math';

const boardingLineEvery = Duration(milliseconds: 1800);

const boardingLines = [
  'Unfolding the city chart',
  'Building Torn, block by block',
  'Painting faction turf on the map',
  'Asking the tower for the weather',
  'Warming up the engine',
  'Tower is finishing its coffee',
  'TSA is checking your pockets',
  'Racer cannot find the keys',
  'Siphoning fuel from a parked car',
  'Kicking the tyres',
  'Bribing the ground crew',
];

String boardingLine(Duration waited, int seed) {
  final order = [...boardingLines]..shuffle(Random(seed));
  return order[waited.inMilliseconds ~/ boardingLineEvery.inMilliseconds % order.length];
}
