import 'dart:convert';
import 'dart:io';
import 'dart:math';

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

// Comma separated, non numbers ignored
bool isForeignStockTester(String testerIds, int playerId) {
  if (playerId <= 0) return false;
  return testerIds.split(',').any((id) => int.tryParse(id.trim()) == playerId);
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
ForeignStockInModel stockDatabaseModel(Map<String, dynamic> tornPDAData) {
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
  return stockModel(stocks)..timestamp = stocks.fold<int>(0, (newest, stock) => max(newest, stock.timestamp!));
}
