// To parse this JSON data, do
//
//     final stockMarketUserModel = stockMarketUserModelFromJson(jsonString);

import 'dart:convert';

StockMarketUserModel stockMarketUserModelFromJson(String str) => StockMarketUserModel.fromJson(json.decode(str));

String stockMarketUserModelToJson(StockMarketUserModel data) => json.encode(data.toJson());

class StockMarketUserModel {
  StockMarketUserModel({
    this.stocks,
  });

  Map<String, Stock>? stocks;

  factory StockMarketUserModel.fromJson(Map<String, dynamic> json) {
    if (json["stocks"] is List) {
      // API returned an empty list
      return StockMarketUserModel(stocks: {});
    } else {
      // API returned a map
      return StockMarketUserModel(
        stocks: json["stocks"] == null
            ? null
            : Map.from(json["stocks"]).map((k, v) => MapEntry<String, Stock>(k, Stock.fromJson(v))),
      );
    }
  }

  Map<String, dynamic> toJson() => {
        "stocks": stocks == null ? null : Map.from(stocks!).map((k, v) => MapEntry<String, dynamic>(k, v.toJson())),
      };
}

/// Gain of all transactions at this price
double stockProfit(Map<String, Transaction>? transactions, double currentPrice) {
  var profit = 0.0;
  for (final transaction in transactions?.values ?? const <Transaction>[]) {
    profit += (currentPrice - (transaction.boughtPrice ?? 0)) * (transaction.shares ?? 0);
  }
  return profit;
}

class Stock {
  Stock({
    this.stockId,
    this.totalShares,
    this.transactions,
    this.bonus,
  });

  int? stockId;
  int? totalShares;
  Map<String, Transaction>? transactions;
  StockBonus? bonus;

  factory Stock.fromJson(Map<String, dynamic> json) {
    // Some stocks bring "dividend", others "benefit"
    final bonus = json["dividend"] is Map ? json["dividend"] : json["benefit"];
    return Stock(
      stockId: json["stock_id"],
      totalShares: json["total_shares"],
      transactions: json["transactions"] == null
          ? null
          : Map.from(json["transactions"]).map((k, v) => MapEntry<String, Transaction>(k, Transaction.fromJson(v))),
      bonus: bonus is Map ? StockBonus.fromJson(Map<String, dynamic>.from(bonus)) : null,
    );
  }

  Map<String, dynamic> toJson() => {
        "stock_id": stockId,
        "total_shares": totalShares,
        "transactions": transactions == null
            ? null
            : Map.from(transactions!).map((k, v) => MapEntry<String, dynamic>(k, v.toJson())),
        "benefit": bonus?.toJson(),
      };
}

class StockBonus {
  StockBonus({
    this.ready = false,
    this.progress = 0,
    this.frequency = 0,
  });

  bool ready;
  int progress;
  int frequency;

  factory StockBonus.fromJson(Map<String, dynamic> json) => StockBonus(
        ready: json["ready"] == 1,
        progress: json["progress"] ?? 0,
        frequency: json["frequency"] ?? 0,
      );

  Map<String, dynamic> toJson() => {
        "ready": ready ? 1 : 0,
        "progress": progress,
        "frequency": frequency,
      };
}

class Transaction {
  Transaction({
    this.shares,
    this.boughtPrice,
    this.timeBought,
  });

  int? shares;
  double? boughtPrice;
  int? timeBought;

  factory Transaction.fromJson(Map<String, dynamic> json) => Transaction(
        shares: json["shares"],
        boughtPrice: json["bought_price"]?.toDouble(),
        timeBought: json["time_bought"],
      );

  Map<String, dynamic> toJson() => {
        "shares": shares,
        "bought_price": boughtPrice,
        "time_bought": timeBought,
      };
}
