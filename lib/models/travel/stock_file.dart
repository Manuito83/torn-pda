import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';

const stockFilePath = 'stocks/current.json.gz';

// Format 1 R2 file, gzipped
({T body, int generatedAt}) readPublishedFile<T>(Uint8List bytes, String key) {
  final json = jsonDecode(utf8.decode(gzip.decode(bytes)));
  if (json is! Map || json['format'] != 1 || json[key] is! T) throw FormatException('unknown $key file');
  final generatedAt = json['generated_at'];
  if (generatedAt is! int) throw FormatException('$key file without date');
  return (body: json[key] as T, generatedAt: generatedAt);
}

bool publishedFileOld(int generatedAt, Duration maxAge, {required DateTime now}) =>
    now.difference(DateTime.fromMillisecondsSinceEpoch(generatedAt * 1000)) > maxAge;

// Broken items left out
({Map<String, ForeignStock> stocks, int generatedAt}) stockFileFromGzip(Uint8List bytes) {
  final file = readPublishedFile<Map>(bytes, 'items');
  return (stocks: _items(file.body), generatedAt: file.generatedAt);
}

Map<String, ForeignStock> _items(Map<dynamic, dynamic> items) => {
  for (final MapEntry(:key, :value) in items.entries)
    if (value case {
      'id': final int id,
      'country': final String country,
      'name': final String name,
      'cost': final int cost,
      'quantity': final int quantity,
      'updated': final int updated,
    } when name.isNotEmpty && CountryHelper.fromCode(country) != null)
      '$key': ForeignStock(id: id, name: name, quantity: quantity, cost: cost, countryCode: country)
        ..timestamp = updated,
};

// Timestamp is generated_at
ForeignStockInModel stockFileModel(Uint8List bytes) {
  final file = stockFileFromGzip(bytes);
  return stockModel(file.stocks.values)..timestamp = file.generatedAt;
}

ForeignStockInModel stockModel(Iterable<ForeignStock> stocks) {
  final countries = <String, CountryDetails>{};
  for (final stock in stocks) {
    final details = countries.putIfAbsent(stock.countryCode!, () => CountryDetails(update: 0, stocks: []));
    details.stocks!.add(stock);
    if (stock.timestamp! > details.update!) details.update = stock.timestamp;
  }
  return ForeignStockInModel(countries: countries);
}
