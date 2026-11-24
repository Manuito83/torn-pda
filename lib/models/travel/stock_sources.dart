import 'dart:convert';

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
List<StockSource> stockSources({required bool fileFirst, required bool filePicked, required String preferred}) {
  final external = preferred == 'yata'
      ? [StockSource.yata, StockSource.prometheus]
      : [StockSource.prometheus, StockSource.yata];
  if (!fileFirst) return external;
  return filePicked ? [StockSource.tornPda, ...external] : [external.first, StockSource.tornPda, external.last];
}

// Null if old or empty
ForeignStockInModel? stockSourceModel(
  StockSource source,
  Uint8List? body, {
  Uint8List? workerFile,
  required DateTime now,
}) {
  if (source == StockSource.tornPda) {
    final file = newestStockFile(firebase: body, worker: workerFile, now: now);
    if (file == null) {
      // Broken throws, old is just null
      for (final bytes in [body, workerFile]) {
        if (bytes != null) stockFileFromGzip(bytes);
      }
      return null;
    }
    final model = stockModel(file.stocks.values)..timestamp = file.generatedAt;
    return model.countries!.isEmpty ? null : model;
  }
  final model = foreignStockInModelFromJson(utf8.decode(body!));
  for (final details in model.countries?.values ?? <CountryDetails>[]) {
    for (final stock in details.stocks ?? <ForeignStock>[]) {
      stock.timestamp = details.update;
    }
  }
  return model;
}

// Items without id, cost or date dropped
ForeignStockInModel stockDatabaseModel(Map<String, dynamic> tornPDAData, {required DateTime now}) {
  final nowSeconds = now.millisecondsSinceEpoch ~/ 1000;
  final stocks = <ForeignStock>[];
  tornPDAData.forEach((key, value) {
    if (value case {'id': final int id, 'cost': final int cost, 'lastUpdated': final int lastUpdated}) {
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
  final countries = stockModel(stocks).countries!;
  for (final details in countries.values) {
    details.update = nowSeconds;
  }
  return ForeignStockInModel(countries: countries, timestamp: nowSeconds);
}
