import Foundation

let pdaStocksKind = "HomeWidgetStocks"
let pdaStockPricesMaxAge: TimeInterval = 15 * 60

struct PdaStockPrice: Codable {
  var acronym: String
  var price: Double
}

struct PdaStockHolding: Codable, Identifiable {
  var id: Int
  var acronym: String
  var value: Int
  var profit: Int
  var bonusReady: Bool
  var bonusProgress: Int
  var bonusFrequency: Int
}

struct PdaPortfolio: Codable {
  var value: Int
  var profit: Int
  var companies: [PdaStockHolding]

  var readyBonuses: Int { companies.filter(\.bonusReady).count }
}

func parseStockPrices(from json: [String: Any]) -> [String: PdaStockPrice] {
  var prices: [String: PdaStockPrice] = [:]
  for case let stock as [String: Any] in (json["stocks"] as? [String: Any] ?? [:]).values {
    guard let id = stock["stock_id"] as? NSNumber, let price = stock["current_price"] as? NSNumber else { continue }
    prices["\(id.intValue)"] = PdaStockPrice(acronym: stock["acronym"] as? String ?? "", price: price.doubleValue)
  }
  return prices
}

// Nil if a price is missing
func stockPortfolio(from json: [String: Any], prices: [String: PdaStockPrice]) -> PdaPortfolio? {
  func number(_ dict: [String: Any]?, _ key: String) -> Double {
    (dict?[key] as? NSNumber)?.doubleValue ?? 0
  }

  // Torn sends [] without stocks
  let stocks = (json["stocks"] as? [String: Any] ?? [:]).values.compactMap { $0 as? [String: Any] }
  var companies: [PdaStockHolding] = []
  var totalValue = 0.0
  var totalProfit = 0.0

  for stock in stocks {
    let id = Int(number(stock, "stock_id"))
    guard let price = prices["\(id)"] else { return nil }
    let value = number(stock, "total_shares") * price.price
    var profit = 0.0
    for case let transaction as [String: Any] in (stock["transactions"] as? [String: Any] ?? [:]).values {
      profit += (price.price - number(transaction, "bought_price")) * number(transaction, "shares")
    }
    totalValue += value
    totalProfit += profit

    let bonus = stock["dividend"] as? [String: Any] ?? stock["benefit"] as? [String: Any]
    companies.append(
      PdaStockHolding(
        id: id, acronym: price.acronym, value: Int(value.rounded()), profit: Int(profit.rounded()),
        bonusReady: number(bonus, "ready") == 1, bonusProgress: Int(number(bonus, "progress")),
        bonusFrequency: Int(number(bonus, "frequency"))))
  }

  companies.sort { $0.value > $1.value }
  return PdaPortfolio(value: Int(totalValue.rounded()), profit: Int(totalProfit.rounded()), companies: companies)
}
