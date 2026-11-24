import 'package:torn_pda/models/stockmarket/stockmarket_model.dart';
import 'package:torn_pda/models/stockmarket/stockmarket_user_model.dart';

const int stockPricesMaxAgeSeconds = 15 * 60;

/// Acronym and price by stock id
Map<String, Map<String, Object>> appWidgetStockPrices(StockMarketModel market) => {
  for (final stock in (market.stocks ?? {}).values)
    if (stock.stockId != null && stock.currentPrice != null)
      '${stock.stockId}': {'acronym': stock.acronym ?? '', 'price': stock.currentPrice!},
};

/// Null if a price is missing
Map<String, Object>? appWidgetStockPortfolio(StockMarketUserModel? userStocks, Map<String, dynamic> prices) {
  final companies = <Map<String, Object>>[];
  var totalValue = 0.0;
  var totalProfit = 0.0;

  for (final stock in userStocks?.stocks?.values ?? const <Stock>[]) {
    final price = prices['${stock.stockId}'];
    if (price is! Map || price['price'] is! num) return null;
    final currentPrice = (price['price'] as num).toDouble();
    final shares = stock.totalShares ?? 0;
    final value = shares * currentPrice;
    final profit = stockProfit(stock.transactions, currentPrice);
    totalValue += value;
    totalProfit += profit;

    companies.add({
      'acronym': '${price['acronym'] ?? ''}',
      'shares': shares,
      'value': value.round(),
      'profit': profit.round(),
      'bonusReady': stock.bonus?.ready ?? false,
      'bonusProgress': stock.bonus?.progress ?? 0,
      'bonusFrequency': stock.bonus?.frequency ?? 0,
    });
  }

  companies.sort((a, b) => (b['value'] as int).compareTo(a['value'] as int));
  return {'value': totalValue.round(), 'profit': totalProfit.round(), 'companies': companies};
}
