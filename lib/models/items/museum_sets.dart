const List<String> flowerSetItems = [
  'Dahlia',
  'Orchid',
  'African Violet',
  'Cherry Blossom',
  'Peony',
  'Ceibo Flower',
  'Edelweiss',
  'Crocus',
  'Heather',
  'Tribulus Omanense',
  'Banana Orchid',
];

const List<String> plushieSetItems = [
  'Jaguar Plushie',
  'Lion Plushie',
  'Panda Plushie',
  'Monkey Plushie',
  'Chamois Plushie',
  'Wolverine Plushie',
  'Nessie Plushie',
  'Red Fox Plushie',
  'Camel Plushie',
  'Kitten Plushie',
  'Teddy Bear Plushie',
  'Sheep Plushie',
  'Stingray Plushie',
];

typedef MuseumSetCount = ({int sets, int extraWithDisplay, List<String> limiting});

/// Keyed by item name, missing means zero
MuseumSetCount countMuseumSets(
  List<String> setItems, {
  required Map<String, int> inventory,
  Map<String, int> display = const {},
}) {
  int sets = -1;
  int setsWithDisplay = -1;
  for (final name in setItems) {
    final int owned = inventory[name] ?? 0;
    final int withDisplay = owned + (display[name] ?? 0);
    if (sets == -1 || owned < sets) sets = owned;
    if (setsWithDisplay == -1 || withDisplay < setsWithDisplay) setsWithDisplay = withDisplay;
  }

  final List<String> lowest = setItems.where((name) => (inventory[name] ?? 0) == sets).toList();
  // All tie: nothing holds back
  final List<String> limiting = lowest.length == setItems.length ? const [] : lowest.take(3).toList();
  return (sets: sets, extraWithDisplay: setsWithDisplay - sets, limiting: limiting);
}

String museumSetsText(MuseumSetCount count) => [
  '${count.sets} sets${count.extraWithDisplay > 0 ? ' (+${count.extraWithDisplay} with display)' : ''}',
  if (count.limiting.isNotEmpty) 'Short: ${count.limiting.join(', ')}',
].join(' - ');

/// Unknown ids are left out
Map<String, int> amountsByName(Map<int, int> byId, String? Function(int id) nameOf) {
  final Map<String, int> byName = {};
  byId.forEach((id, amount) {
    final String? name = nameOf(id);
    if (name != null) byName[name] = (byName[name] ?? 0) + amount;
  });
  return byName;
}
