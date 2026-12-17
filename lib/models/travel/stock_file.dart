import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';

const stockFilePath = 'stocks/current.json.gz';
const workerStockFilePath = 'stocks/current.worker.json.gz';
const stockFileMaxAge = Duration(minutes: 10);

// Format 1 R2 file, gzipped
({T body, int generatedAt}) readPublishedFile<T>(Uint8List bytes, String key) {
  final json = jsonDecode(utf8.decode(gzip.decode(bytes)));
  if (json is! Map || json['format'] != 1 || json[key] is! T) throw FormatException('unknown $key file');
  final generatedAt = json['generated_at'];
  if (generatedAt is! int) throw FormatException('$key file without date');
  return (body: json[key] as T, generatedAt: generatedAt);
}

typedef HeldFile<T> = ({T file, String etag, int generatedAt});

// A 304 or older file keeps the held one
HeldFile<T>? heldAfter<T>(
  HeldFile<T>? held,
  ({Uint8List? bytes, String etag}) download,
  ({T file, int generatedAt}) Function(Uint8List bytes) parse,
) {
  final bytes = download.bytes;
  if (bytes == null) return held;
  final read = parse(bytes);
  if (read.generatedAt < (held?.generatedAt ?? 0)) return held;
  return (file: read.file, etag: download.etag, generatedAt: read.generatedAt);
}

bool publishedFileOld(int generatedAt, Duration maxAge, {required DateTime now}) =>
    now.difference(DateTime.fromMillisecondsSinceEpoch(generatedAt * 1000)) > maxAge;

// Broken items left out
({Map<String, ForeignStock> stocks, int generatedAt}) stockFileFromGzip(Uint8List bytes) {
  final file = readPublishedFile<Map>(bytes, 'items');
  return (stocks: _items(file.body), generatedAt: file.generatedAt);
}

// Newer country wins, ties keep Firebase
({Map<String, ForeignStock> stocks, int generatedAt})? newestStockFile({
  Uint8List? firebase,
  Uint8List? worker,
  required DateTime now,
  bool Function(ForeignStock stock)? keep,
  bool workerAnyAge = false,
}) {
  ({Map<String, ForeignStock> stocks, int generatedAt})? read(Uint8List? bytes, {bool anyAge = false}) {
    try {
      final file = bytes == null ? null : stockFileFromGzip(bytes);
      if (file == null || !anyAge && publishedFileOld(file.generatedAt, stockFileMaxAge, now: now)) return null;
      // Filtered before countries compete
      if (keep != null) file.stocks.removeWhere((_, stock) => !keep(stock));
      return file;
    } on FormatException {
      return null;
    }
  }

  final base = read(firebase);
  final own = read(worker, anyAge: workerAnyAge);
  if (base == null || own == null) return base ?? own;
  // Emptied files don't date the result
  if (base.stocks.isEmpty) return own;
  if (own.stocks.isEmpty) return base;

  Map<String, int> countryDates(Iterable<ForeignStock> stocks) {
    final dates = <String, int>{};
    for (final stock in stocks) {
      dates[stock.countryCode!] = max(dates[stock.countryCode!] ?? 0, stock.timestamp!);
    }
    return dates;
  }

  final baseDates = countryDates(base.stocks.values);
  final ownDates = countryDates(own.stocks.values);
  bool ownWins(String country) => (ownDates[country] ?? -1) > (baseDates[country] ?? -1);
  return (
    stocks: {
      for (final MapEntry(:key, :value) in base.stocks.entries)
        if (!ownWins(value.countryCode!)) key: value,
      for (final MapEntry(:key, :value) in own.stocks.entries)
        if (ownWins(value.countryCode!)) key: value,
    },
    generatedAt: max(base.generatedAt, own.generatedAt),
  );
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
        ..timestamp = updated
        ..source = value['source'] is String ? value['source'] as String : null,
};

ForeignStockInModel stockModel(Iterable<ForeignStock> stocks) {
  final countries = <String, CountryDetails>{};
  for (final stock in stocks) {
    final details = countries.putIfAbsent(stock.countryCode!, () => CountryDetails(update: 0, stocks: []));
    details.stocks!.add(stock);
    if (stock.timestamp! > details.update!) details.update = stock.timestamp;
  }
  return ForeignStockInModel(countries: countries);
}
