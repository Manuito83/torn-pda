import 'package:torn_pda/models/items_model.dart';

const basketUsagePrefix = 'basket_';

const basketTripFeature = '${basketUsagePrefix}trip';

// Lowest profit of each band, highest first
const _profitBands = [(10000000, '10m'), (5000000, '5m'), (2000000, '2m'), (1000000, '1m'), (500000, '500k'), (0, '0')];

const _lossBand = 'loss';

String basketAddFeature(ItemType? type) => '${basketUsagePrefix}add_${(type ?? ItemType.OTHER).name.toLowerCase()}';

String basketProfitFeature(int profit) {
  final band = _profitBands.where((band) => profit >= band.$1).firstOrNull?.$2 ?? _lossBand;
  return '${basketUsagePrefix}profit_$band';
}

Set<String> basketFeatures() => {
  basketTripFeature,
  for (final type in ItemType.values) basketAddFeature(type),
  for (final (_, band) in _profitBands) '${basketUsagePrefix}profit_$band',
  '${basketUsagePrefix}profit_$_lossBand',
};
