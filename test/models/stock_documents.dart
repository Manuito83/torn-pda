import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';

// Real stocks-main documents, 2026-11-27
Map<String, dynamic> document(String name) =>
    jsonDecode(File('test/models/stock_forecast_fixtures/$name.json').readAsStringSync());

StockHistory read(String name) => StockHistory.fromJson(document(name));

DateTime utc(String hour) => DateTime.parse('2026-11-27T${hour}Z');

int epoch(String hour) => utc(hour).millisecondsSinceEpoch ~/ 1000;

// Costs 1000, worth 2000
BasketItem forecastItem(
  int itemId,
  String name, {
  required int quantity,
  required DateTime listedAt,
  required DateTime now,
  required DateTime arrival,
}) => (
  itemId: itemId,
  cost: 1000,
  marketValue: 2000,
  forecast: itemForecast(
    read(name),
    quantity: quantity,
    quantityAt: listedAt.millisecondsSinceEpoch ~/ 1000,
    now: now,
    arrival: arrival,
  ),
);

int at(int hour, int minute, [int second = 0]) =>
    DateTime.utc(2026, 11, 26, hour, minute, second).millisecondsSinceEpoch ~/ 1000;

DateTime time(int hour, int minute, [int second = 0]) =>
    DateTime.fromMillisecondsSinceEpoch(at(hour, minute, second) * 1000);

// Real stocks-main intervals, 2026-11-26
const ukXanaxRestocks = [6574, 6592, 7208, 7211, 7778, 7203, 7195, 7182, 7202, 6650, 7186, 7808, 7159, 7235, 7175];

const stockFileDate = 1795854400;

// From fillRestocks
const xanax = {
  'id': 206,
  'country': 'jap',
  'name': 'Xanax',
  'cost': 707852,
  'quantity': 0,
  'updated': 1795854363,
  'restock': 1795854363,
  'sellout': 0,
  'source': 'prometheus',
};

String stockFile(Map<String, Object> items, {int format = 1, Object? generatedAt = stockFileDate}) =>
    jsonEncode({'format': format, 'generated_at': generatedAt, 'writer': 'fill_restocks', 'items': items});

Uint8List gzipped(String source) => Uint8List.fromList(gzip.encode(utf8.encode(source)));

// Worker history item from a document
Map<String, Object?> historyItem(Map<String, dynamic> document) {
  final points = [
    for (final MapEntry(:key, :value) in (document['periodicMap'] as Map).entries) [int.parse(key), value],
  ]..sort((a, b) => (a[0] as int).compareTo(b[0] as int));
  return {
    'id': 1,
    'points': points,
    'last_empty': document['lastEmpty'],
    'last_restock': document['lastRestock'],
    'restock_elapsed': document['restockElapsed'],
    'sellout_elapsed': document['selloutElapsed'],
    'coverage': 0,
    'next_restock': null,
    'restock_spread': null,
    'reliability': null,
  };
}

String historyFile(Map<String, Object> items, {required int generatedAt, String country = 'arg'}) =>
    jsonEncode({'format': 1, 'generated_at': generatedAt, 'country': country, 'items': items});
