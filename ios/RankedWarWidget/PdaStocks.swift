import Foundation

let pdaStocksKind = "HomeWidgetStocks"
let pdaStockPricesMaxAge: TimeInterval = 15 * 60

struct PdaStockPrice: Codable {
  var acronym: String
  var price: Double
  var dayStart: Double?
}

struct PdaStockHolding: Codable, Identifiable {
  var id: Int
  var acronym: String
  var value: Int
  var profit: Int
  var dayProfit: Int?
  var bonusReady: Bool
  var bonusProgress: Int
  var bonusFrequency: Int
}

struct PdaPortfolio: Codable {
  var value: Int
  var profit: Int
  var dayProfit: Int?
  var companies: [PdaStockHolding]

  var readyBonuses: Int { companies.filter(\.bonusReady).count }

  // Profit over the buy cost
  var profitPercent: Double? {
    let cost = value - profit
    return cost > 0 ? Double(profit) / Double(cost) * 100 : nil
  }
}

func parseStockPrices(from json: [String: Any]) -> [String: PdaStockPrice] {
  var prices: [String: PdaStockPrice] = [:]
  for case let stock as [String: Any] in (json["stocks"] as? [String: Any] ?? [:]).values {
    guard let id = stock["stock_id"] as? NSNumber, let price = stock["current_price"] as? NSNumber else { continue }
    prices["\(id.intValue)"] = PdaStockPrice(acronym: stock["acronym"] as? String ?? "", price: price.doubleValue)
  }
  return prices
}

func parseStockDayStart(from json: [String: Any]) -> Double? {
  let stock = json["stocks"] as? [String: Any]
  let chart = stock?["chart"] as? [String: Any]
  let performance = chart?["performance"] as? [String: Any]
  let lastDay = performance?["last_day"] as? [String: Any]
  return (lastDay?["start"] as? NSNumber)?.doubleValue
}

// Nil if a price is missing
func stockPortfolio(from json: [String: Any], prices: [String: PdaStockPrice], now: Date = Date()) -> PdaPortfolio? {
  func number(_ dict: [String: Any]?, _ key: String) -> Double {
    (dict?[key] as? NSNumber)?.doubleValue ?? 0
  }

  // Torn sends [] without stocks
  let stocks = (json["stocks"] as? [String: Any] ?? [:]).values.compactMap { $0 as? [String: Any] }
  let dayAgo = now.timeIntervalSince1970 - 24 * 3600
  var companies: [PdaStockHolding] = []
  var totalValue = 0.0
  var totalProfit = 0.0
  var totalDayProfit = 0.0
  var dayComplete = true

  for stock in stocks {
    let id = Int(number(stock, "stock_id"))
    guard let price = prices["\(id)"] else { return nil }
    let totalShares = number(stock, "total_shares")
    let value = totalShares * price.price
    var profit = 0.0
    var recentShares = 0.0
    var recentProfit = 0.0
    for case let transaction as [String: Any] in (stock["transactions"] as? [String: Any] ?? [:]).values {
      let gain = (price.price - number(transaction, "bought_price")) * number(transaction, "shares")
      profit += gain
      if number(transaction, "time_bought") > dayAgo {
        recentShares += number(transaction, "shares")
        recentProfit += gain
      }
    }
    var dayProfit: Double?
    if let dayStart = price.dayStart {
      dayProfit = recentProfit + max(0, totalShares - recentShares) * (price.price - dayStart)
    }
    totalValue += value
    totalProfit += profit
    if let dayProfit { totalDayProfit += dayProfit } else { dayComplete = false }

    let bonus = stock["dividend"] as? [String: Any] ?? stock["benefit"] as? [String: Any]
    companies.append(
      PdaStockHolding(
        id: id, acronym: price.acronym, value: Int(value.rounded()), profit: Int(profit.rounded()),
        dayProfit: dayProfit.map { Int($0.rounded()) },
        bonusReady: number(bonus, "ready") == 1, bonusProgress: Int(number(bonus, "progress")),
        bonusFrequency: Int(number(bonus, "frequency"))))
  }

  companies.sort { $0.value > $1.value }
  return PdaPortfolio(
    value: Int(totalValue.rounded()), profit: Int(totalProfit.rounded()),
    dayProfit: dayComplete && !companies.isEmpty ? Int(totalDayProfit.rounded()) : nil, companies: companies)
}
