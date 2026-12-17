import 'dart:math';

import 'package:torn_pda/models/stockmarket/stockmarket_model.dart';
import 'package:torn_pda/models/stockmarket/stockmarket_user_model.dart';

const int stockPricesMaxAgeSeconds = 15 * 60;
const int _daySeconds = 24 * 60 * 60;

/// Acronym and price by stock id
Map<String, Map<String, Object>> appWidgetStockPrices(StockMarketModel market) => {
  for (final stock in (market.stocks ?? {}).values)
    if (stock.stockId != null && stock.currentPrice != null)
      '${stock.stockId}': {'acronym': stock.acronym ?? '', 'price': stock.currentPrice!},
};

double? stockDayStartPrice(dynamic response) {
  dynamic node = response;
  for (final key in const ['stocks', 'chart', 'performance', 'last_day', 'start']) {
    node = node is Map ? node[key] : null;
  }
  return node is num ? node.toDouble() : null;
}

double? stockDayProfit(
  Map<String, Transaction>? transactions,
  int totalShares,
  double currentPrice,
  double? dayStartPrice,
  int now,
) {
  if (dayStartPrice == null) return null;
  var recentShares = 0;
  var profit = 0.0;
  for (final transaction in transactions?.values ?? const <Transaction>[]) {
    if ((transaction.timeBought ?? 0) <= now - _daySeconds) continue;
    final shares = transaction.shares ?? 0;
    recentShares += shares;
    profit += (currentPrice - (transaction.boughtPrice ?? 0)) * shares;
  }
  return profit + max(0, totalShares - recentShares) * (currentPrice - dayStartPrice);
}

double? stockProfitPercent(num profit, num value) {
  final cost = value - profit;
  return cost > 0 ? profit / cost * 100 : null;
}

/// Null if a price is missing
Map<String, Object>? appWidgetStockPortfolio(
  StockMarketUserModel? userStocks,
  Map<String, dynamic> prices, {
  int? now,
}) {
  final companies = <Map<String, Object>>[];
  final nowSeconds = now ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
  var totalValue = 0.0;
  var totalProfit = 0.0;
  var totalDayProfit = 0.0;
  var dayComplete = true;

  for (final stock in userStocks?.stocks?.values ?? const <Stock>[]) {
    final price = prices['${stock.stockId}'];
    if (price is! Map || price['price'] is! num) return null;
    final currentPrice = (price['price'] as num).toDouble();
    final shares = stock.totalShares ?? 0;
    final value = shares * currentPrice;
    final profit = stockProfit(stock.transactions, currentPrice);
    final dayStart = price['dayStart'];
    final dayProfit = stockDayProfit(
      stock.transactions,
      shares,
      currentPrice,
      dayStart is num ? dayStart.toDouble() : null,
      nowSeconds,
    );
    totalValue += value;
    totalProfit += profit;
    if (dayProfit == null) {
      dayComplete = false;
    } else {
      totalDayProfit += dayProfit;
    }

    companies.add({
      'acronym': '${price['acronym'] ?? ''}',
      'shares': shares,
      'value': value.round(),
      'profit': profit.round(),
      if (dayProfit != null) 'dayProfit': dayProfit.round(),
      'bonusReady': stock.bonus?.ready ?? false,
      'bonusProgress': stock.bonus?.progress ?? 0,
      'bonusFrequency': stock.bonus?.frequency ?? 0,
    });
  }

  companies.sort((a, b) => (b['value'] as int).compareTo(a['value'] as int));
  final percent = stockProfitPercent(totalProfit.round(), totalValue.round());
  return {
    'value': totalValue.round(),
    'profit': totalProfit.round(),
    if (percent != null) 'profitPercent': percent,
    if (dayComplete && companies.isNotEmpty) 'dayProfit': totalDayProfit.round(),
    'companies': companies,
  };
}
