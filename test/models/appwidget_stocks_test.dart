import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/appwidget/appwidget_stocks.dart';
import 'package:torn_pda/models/stockmarket/stockmarket_model.dart';
import 'package:torn_pda/models/stockmarket/stockmarket_user_model.dart';

StockMarketUserModel owned(Object stocks) => StockMarketUserModel.fromJson({'stocks': stocks});

void main() {
  final prices = appWidgetStockPrices(
    StockMarketModel.fromJson({
      'stocks': {
        '2': {'stock_id': 2, 'acronym': 'SYS', 'current_price': 900.0},
        '15': {'stock_id': 15, 'acronym': 'FHG', 'current_price': 100.5},
        '24': {'stock_id': 24, 'acronym': 'MSG', 'current_price': 10.0},
      },
    }),
  );

  test('profit against weighted buy price', () {
    final portfolio = appWidgetStockPortfolio(
      owned({
        '15': {
          'stock_id': 15,
          'total_shares': 300,
          'transactions': {
            '1': {'shares': 100, 'bought_price': 90.0, 'time_bought': 1},
            '2': {'shares': 200, 'bought_price': 105.0, 'time_bought': 2},
          },
        },
      }),
      prices,
    )!;

    expect(portfolio['value'], 30150);
    expect(portfolio['profit'], 150);
  });

  test('dividend and benefit read the same', () {
    final portfolio = appWidgetStockPortfolio(
      owned({
        '2': {
          'stock_id': 2,
          'total_shares': 10,
          'transactions': {
            '1': {'shares': 10, 'bought_price': 950.0, 'time_bought': 1},
          },
          'benefit': {'ready': 1, 'increment': 1, 'progress': 7, 'frequency': 7},
        },
        '15': {
          'stock_id': 15,
          'total_shares': 10,
          'transactions': {
            '1': {'shares': 10, 'bought_price': 100.5, 'time_bought': 1},
          },
          'dividend': {'ready': 0, 'increment': 2, 'progress': 3, 'frequency': 7},
        },
        '24': {
          'stock_id': 24,
          'total_shares': 10,
          'transactions': {
            '1': {'shares': 10, 'bought_price': 10.0, 'time_bought': 1},
          },
        },
      }),
      prices,
    )!;

    expect(portfolio['value'], 9000 + 1005 + 100);
    expect(portfolio['profit'], -500);
    expect(portfolio['companies'], [
      {
        'acronym': 'SYS',
        'shares': 10,
        'value': 9000,
        'profit': -500,
        'bonusReady': true,
        'bonusProgress': 7,
        'bonusFrequency': 7,
      },
      {
        'acronym': 'FHG',
        'shares': 10,
        'value': 1005,
        'profit': 0,
        'bonusReady': false,
        'bonusProgress': 3,
        'bonusFrequency': 7,
      },
      {
        'acronym': 'MSG',
        'shares': 10,
        'value': 100,
        'profit': 0,
        'bonusReady': false,
        'bonusProgress': 0,
        'bonusFrequency': 0,
      },
    ]);
  });

  test('no shares comes as an empty list', () {
    expect(appWidgetStockPortfolio(owned([]), prices), {'value': 0, 'profit': 0, 'companies': []});
  });

  test('stock without a cached price waits', () {
    final portfolio = appWidgetStockPortfolio(
      owned({
        '30': {'stock_id': 30, 'total_shares': 1, 'transactions': {}},
      }),
      prices,
    );

    expect(portfolio, isNull);
  });

  group('24 hour gain', () {
    const now = 1000000;
    Map<String, Transaction> bought(Map<String, List<num>> entries) => {
      for (final e in entries.entries)
        e.key: Transaction(
          shares: e.value[0].toInt(),
          boughtPrice: e.value[1].toDouble(),
          timeBought: e.value[2].toInt(),
        ),
    };

    test('no recent buys counts all shares from the price a day ago', () {
      final transactions = bought({
        '1': [100, 90, now - 90000],
      });
      expect(stockDayProfit(transactions, 100, 105, 100, now), 500);
    });

    test('a buy from today counts from its buy price', () {
      final transactions = bought({
        '1': [100, 90, now - 90000],
        '2': [50, 103, now - 3600],
      });
      expect(stockDayProfit(transactions, 150, 105, 100, now), 600);
    });

    test('more recent shares than owned leave nothing from the day start', () {
      final transactions = bought({
        '1': [80, 103, now - 3600],
        '2': [40, 104, now - 7200],
      });
      expect(stockDayProfit(transactions, 100, 105, 100, now), 80 * 2 + 40 * 1);
    });

    test('without the price a day ago there is no figure', () {
      final transactions = bought({
        '1': [100, 90, now - 90000],
      });
      expect(stockDayProfit(transactions, 100, 105, null, now), isNull);
    });

    test('portfolio total needs every company', () {
      final withDay = {
        '15': {'acronym': 'FHG', 'price': 100.5, 'dayStart': 100.0},
        '2': {'acronym': 'SYS', 'price': 900.0},
      };
      final user = owned({
        '15': {
          'stock_id': 15,
          'total_shares': 10,
          'transactions': {
            '1': {'shares': 10, 'bought_price': 90.0, 'time_bought': 1},
          },
        },
        '2': {
          'stock_id': 2,
          'total_shares': 1,
          'transactions': {
            '1': {'shares': 1, 'bought_price': 800.0, 'time_bought': 1},
          },
        },
      });

      final partial = appWidgetStockPortfolio(user, withDay, now: now)!;
      expect(partial.containsKey('dayProfit'), isFalse);
      expect((partial['companies'] as List).where((c) => (c as Map).containsKey('dayProfit')).length, 1);

      withDay['2']!['dayStart'] = 880.0;
      final full = appWidgetStockPortfolio(user, withDay, now: now)!;
      expect(full['dayProfit'], 5 + 20);
    });

    test('day start comes from the stock chart', () {
      final reply = {
        'stocks': {
          'chart': {
            'performance': {
              'last_day': {'start': 1162.13, 'end': 1156.01},
            },
          },
        },
      };
      expect(stockDayStartPrice(reply), 1162.13);
      expect(
        stockDayStartPrice({
          'stocks': {'chart': {}},
        }),
        isNull,
      );
      expect(stockDayStartPrice(null), isNull);
    });
  });

  test('profit percent against the buy cost', () {
    expect(stockProfitPercent(150, 1150), closeTo(15, 1e-9));
    expect(stockProfitPercent(-500, 9500), closeTo(-5, 1e-9));
    expect(stockProfitPercent(100, 100), isNull);
  });
}
