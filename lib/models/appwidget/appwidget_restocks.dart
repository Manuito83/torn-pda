import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/stock_file.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/models/travel/stock_history_file.dart';
import 'package:torn_pda/utils/remote_files.dart';

/// Watched items found, by country and name
List<Map<String, Object>> appWidgetRestockRows(Map<String, ForeignStock> stocks, Iterable<String> watched) {
  final rows = [
    for (final codeName in watched.toSet())
      if (stocks[codeName] case final stock?)
        {
          'code_name': codeName,
          'country': CountryHelper.getFullName(CountryHelper.fromCode(stock.countryCode)),
          'name': stock.name ?? '',
          'quantity': stock.quantity ?? 0,
          'updated': stock.timestamp ?? 0,
          'stale_at': (stock.timestamp ?? 0) + stockFileMaxAge.inSeconds,
        },
  ];
  rows.sort((a, b) {
    final country = (a['country'] as String).compareTo(b['country'] as String);
    return country != 0 ? country : (a['name'] as String).compareTo(b['name'] as String);
  });
  return rows;
}

// YATA and Prometheus group by country
Map<String, ForeignStock> stocksByCodeName(ForeignStockInModel model) => {
  for (final MapEntry(key: country, value: details) in (model.countries ?? {}).entries)
    for (final stock in details.stocks ?? <ForeignStock>[])
      if (stock.name != null) '$country-${stock.name}': stock..countryCode = country,
};

// Our file is down, not refusing us
bool restockBackupDue(Object error) => switch (error) {
  HttpStatusException(:final status) => status >= 500,
  SocketException() || TlsException() || TimeoutException() || HttpException() || http.ClientException() => true,
  _ => false,
};

// Only empty items show a restock time
Set<String> restockHistoryCountries(Iterable<Map<String, dynamic>> rows) => {
  for (final row in rows)
    if (row case {'quantity': 0, 'code_name': final String codeName}) codeName.split('-').first,
};

// Items with next_restock, as [at, spread, reliability]
Map<String, Object> restockHistoryFromGzip(Uint8List bytes) {
  final file = readPublishedFile<Map>(bytes, 'items');
  return {
    'generated_at': file.generatedAt,
    'times': {
      for (final MapEntry(:key, :value) in file.body.entries)
        if (value case {
          'next_restock': final int at,
          'restock_spread': final int spread,
          'reliability': final int reliability,
        })
          '$key': [at, spread, reliability],
    },
  };
}

// Histories by country, old files ignored
List<Map<String, Object>> withRestockTimes(
  Iterable<Map<String, dynamic>> rows,
  Map<String, dynamic> histories, {
  required DateTime now,
}) => [
  for (final row in rows)
    {
      for (final MapEntry(:key, :value) in row.entries)
        if (!const {'restock_at', 'restock_from', 'restock_spread', 'reliability'}.contains(key)) key: value as Object,
      if (row case {'quantity': 0, 'code_name': final String codeName})
        if (histories[codeName.split('-').first] case {
          'generated_at': final int generatedAt,
          'times': final Map times,
        } when !publishedFileOld(generatedAt, stockHistoryMaxAge, now: now))
          if (times[codeName] case [final int at, final int spread, final int reliability]) ...{
            'restock_at': at,
            if (spread > wideRestockMargin.inSeconds) 'restock_from': at - spread,
            'restock_spread': spread,
            'reliability': reliability,
          },
    },
];

// The server builds the same name
String restockWidgetTopic(String codeName) =>
    'restock.widget.${codeName.replaceAll(RegExp(r'[^A-Za-z0-9_.~%-]'), '_')}';

bool isRestockWidgetMessage(Map<String, dynamic> data) => data['type'] == 'restock_widget';

typedef RestockNotice = ({String codeName, int ts});

RestockNotice? restockNoticeFromData(Map<String, dynamic> data) {
  final ts = int.tryParse('${data['ts']}');
  final codeName = data['code_name'];
  return codeName is String && ts != null ? (codeName: codeName, ts: ts) : null;
}

// File older than the notice
bool restockNoticeAhead(Map<String, ForeignStock> stocks, RestockNotice notice) {
  final country = notice.codeName.split('-').first;
  final dates = [
    for (final stock in stocks.values)
      if (stock.countryCode == country) stock.timestamp ?? 0,
  ];
  return dates.isEmpty || dates.reduce(max) < notice.ts;
}

// Topics to join and to leave
({List<String> join, List<String> leave}) restockTopicChanges(Iterable<String> current, Iterable<String> wanted) {
  final have = current.toSet();
  final want = wanted.toSet();
  return (join: want.difference(have).toList(), leave: have.difference(want).toList());
}
