import 'dart:typed_data';

import 'package:torn_pda/models/travel/stock_file.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';

const stockHistoryMaxAge = Duration(minutes: 30);

typedef StockHistoryFile = ({Map<String, StockHistory> items, int generatedAt});

String stockHistoryPath(String country) => 'stocks/history/$country.json.gz';

// Broken items left out
StockHistoryFile stockHistoryFromGzip(Uint8List bytes) {
  final file = readPublishedFile<Map>(bytes, 'items');
  return (
    items: {
      for (final MapEntry(:key, :value) in file.body.entries)
        if (value case {
          'points': final List points,
          'last_empty': final int lastEmpty,
          'last_restock': final int lastRestock,
          'restock_elapsed': final List restockElapsed,
          'sellout_elapsed': final List selloutElapsed,
        })
          '$key': StockHistory(
            points: [
              for (final point in points)
                if (point case [final int at, final int quantity]) (at: at, quantity: quantity),
            ],
            lastEmpty: lastEmpty,
            lastRestock: lastRestock,
            restockElapsed: restockElapsed.whereType<int>().toList(),
            selloutElapsed: selloutElapsed.whereType<int>().toList(),
          ),
    },
    generatedAt: file.generatedAt,
  );
}

// Null sends the item to Firestore
StockHistory? fileHistory(StockHistoryFile? file, String codeName, {required DateTime now}) =>
    file == null || publishedFileOld(file.generatedAt, stockHistoryMaxAge, now: now) ? null : file.items[codeName];
