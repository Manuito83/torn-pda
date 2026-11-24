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
}
