import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/stock_file.dart';

enum StockSource {
  tornPda('Torn PDA'),
  yata('YATA', 'https://yata.yt/api/v1/travel/export/'),
  prometheus('Prometheus', 'https://api.prombot.co.uk/api/travel');

  const StockSource(this.label, [this.url]);

  final String label;
  final String? url;
}

// First is the player's pick
List<StockSource> stockSources({required bool fileOption, required bool filePicked, required String preferred}) {
  final external = preferred == 'yata'
      ? [StockSource.yata, StockSource.prometheus]
      : [StockSource.prometheus, StockSource.yata];
  if (!fileOption) return external;
  return filePicked ? [StockSource.tornPda, ...external] : [external.first, StockSource.tornPda, external.last];
}

// Unknown names have no icon
StockSource? stockSourceOf(String? name) => switch (name) {
  'worker' => StockSource.tornPda,
  'yata' => StockSource.yata,
  'prometheus' => StockSource.prometheus,
  _ => null,
};

const stockOutsideSources = {StockSource.yata, StockSource.prometheus};

// Remote Config list, unknown names ignored
Set<StockSource> stockMixExcluded(String value) => {
  for (final name in value.split(','))
    if (stockSourceOf(name.trim().toLowerCase()) case final source? when stockOutsideSources.contains(source)) source,
};

// The switch needs the worker file
Set<StockSource> stockExcluded({
  required bool switchedOff,
  required bool workerFile,
  required Set<StockSource> remote,
}) => switchedOff && workerFile ? stockOutsideSources : remote;

bool stockPlayersOnly(Set<StockSource> excluded) => excluded.containsAll(stockOutsideSources);

// Without outside sources only players count
bool stockInMix(String? name, Set<StockSource> excluded) {
  final source = stockSourceOf(name?.toLowerCase());
  return stockPlayersOnly(excluded) ? source == StockSource.tornPda : !excluded.contains(source);
}

// Excluded sources are no reserve either
List<StockSource> stockFetchSources(List<StockSource> sources, Set<StockSource> excluded) =>
    sources.first == StockSource.tornPda ? sources.where((source) => !excluded.contains(source)).toList() : sources;

String stockSourceSubtitle(StockSource source, Set<StockSource> excluded) {
  if (source != StockSource.tornPda) return '${source.label} data, other sources only if it fails';
  final outside = [
    for (final other in stockOutsideSources)
      if (!excluded.contains(other)) other.label,
  ];
  if (outside.isEmpty) return 'Only data reported by Torn PDA players';
  final names = [source.label, ...outside];
  final last = names.removeLast();
  return 'Newest data for each country from ${names.join(', ')} and $last';
}

typedef CountryOrigin = ({CountryName country, StockSource? source, int updated});

// Newest record per country
List<CountryOrigin> countryOrigins(Iterable<ForeignStock> stocks) {
  final newest = <CountryName, ForeignStock>{};
  for (final stock in stocks) {
    final country = stock.country;
    final updated = stock.timestamp;
    if (country == null || updated == null) continue;
    final held = newest[country];
    if (held == null || updated > held.timestamp!) newest[country] = stock;
  }
  return [
    for (final MapEntry(:key, :value) in newest.entries)
      (country: key, source: stockSourceOf(value.source), updated: value.timestamp!),
  ];
}

// Most countries first
List<StockSource> sourcesByCountries(Iterable<StockSource?> countrySources) {
  final counts = <StockSource, int>{};
  for (final source in countrySources.nonNulls) {
    counts[source] = (counts[source] ?? 0) + 1;
  }
  return counts.keys.toList()
    ..sort((a, b) => counts[a] != counts[b] ? counts[b]!.compareTo(counts[a]!) : a.index.compareTo(b.index));
}

// Comma separated, non numbers ignored
bool isForeignStockTester(String testerIds, int playerId) {
  if (playerId <= 0) return false;
  return testerIds.split(',').any((id) => int.tryParse(id.trim()) == playerId);
}

ForeignStockInModel? stockSourceModel(
  StockSource source,
  Uint8List? body, {
  Uint8List? workerFile,
  required DateTime now,
  Set<StockSource> excluded = const {},
}) {
  if (source == StockSource.tornPda) {
    final playersOnly = stockPlayersOnly(excluded);
    final file = newestStockFile(
      firebase: body,
      worker: workerFile,
      now: now,
      keep: (stock) => stockInMix(stock.source, excluded),
      // Player records show their own age
      workerAnyAge: playersOnly,
    );
    if (file == null) {
      // Broken throws, old is just null
      for (final bytes in [body, workerFile]) {
        if (bytes != null) stockFileFromGzip(bytes);
      }
      return null;
    }
    final model = stockModel(file.stocks.values);
    // A file may outdate its records
    model.timestamp = playersOnly ? model.countries!.values.map((c) => c.update!).maxOrNull : file.generatedAt;
    // Player data alone may be empty
    return model.countries!.isEmpty && !playersOnly ? null : model;
  }
  final model = foreignStockInModelFromJson(utf8.decode(body!));
  for (final details in model.countries?.values ?? <CountryDetails>[]) {
    for (final stock in details.stocks ?? <ForeignStock>[]) {
      stock.timestamp = details.update;
    }
  }
  return model;
}

const stockConnectTimeout = Duration(seconds: 3);
const stockResponseTimeout = Duration(seconds: 6);

// Silent origins are not unreachable
bool stockSourceUnreachable(Object? error) => error is SocketException || error is TlsException;

enum StockFreshness { fresh, aging, old }

StockFreshness stockFreshness(Duration age) {
  if (age < const Duration(minutes: 30)) return StockFreshness.fresh;
  if (age < const Duration(hours: 2)) return StockFreshness.aging;
  return StockFreshness.old;
}

String stockAgeText(Duration age) {
  if (age.inMinutes < 1) return 'now';
  if (age.inMinutes < 60) return '${age.inMinutes} min';
  if (age.inHours == 1) return '1 hour';
  if (age.inHours < 24) return '${age.inHours} hours';
  if (age.inDays == 1) return '1 day';
  return '${age.inDays} days';
}

// Items without id, cost or date dropped
ForeignStockInModel stockDatabaseModel(Map<String, dynamic> tornPDAData, {Set<StockSource> excluded = const {}}) {
  final stocks = <ForeignStock>[];
  tornPDAData.forEach((key, value) {
    if (value case {'id': final int id, 'cost': final int cost, 'lastUpdated': final int lastUpdated}) {
      if (!stockInMix(value['source']?.toString(), excluded)) return;
      final country = value['country']?.toString() ?? '';
      final name = value['name']?.toString() ?? '';
      if (country.isEmpty || name.isEmpty || name == 'Unknown Item') return;
      final quantity = value['quantity'] is int ? value['quantity'] as int : 0;
      final countryCode = CountryHelper.getCodeFromName(country) ?? country.toLowerCase().replaceAll(' ', '');
      stocks.add(
        ForeignStock(id: id, name: name, quantity: quantity, cost: cost, countryCode: countryCode)
          ..timestamp = lastUpdated,
      );
    }
  });
  return stockModel(stocks)..timestamp = stocks.fold<int>(0, (newest, stock) => max(newest, stock.timestamp!));
}
