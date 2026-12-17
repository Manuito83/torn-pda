import Foundation

let pdaRestocksKind = "HomeWidgetForeignRestock"
let pdaRestockStaleAfter: TimeInterval = 10 * 60
let pdaRestockFileEvery: TimeInterval = 60

struct PdaRestock: Codable, Identifiable {
  var id: String
  var country: String
  var name: String
  var quantity: Int
  var updated: Date
  var restockAt: Date?
  // Only for wide windows
  var restockFrom: Date?
  var restockSpread: Int?
  var reliability: Int?

  var staleAt: Date { updated + pdaRestockStaleAfter }
  var countryCode: String { String(id.prefix { $0 != "-" }) }
}

struct PdaRestockHistory: Codable {
  var etag: String?
  var generatedAt: Date
  // [next_restock, restock_spread, reliability]
  var times: [String: [Int]]
}

// Items with next_restock
func parseRestockHistory(from json: [String: Any]) -> PdaRestockHistory? {
  guard json["format"] as? Int == 1, let generatedAt = json["generated_at"] as? Int,
    let items = json["items"] as? [String: Any]
  else { return nil }
  var times: [String: [Int]] = [:]
  for (codeName, value) in items {
    guard let item = value as? [String: Any], let at = item["next_restock"] as? Int,
      let spread = item["restock_spread"] as? Int, let reliability = item["reliability"] as? Int
    else { continue }
    times[codeName] = [at, spread, reliability]
  }
  return PdaRestockHistory(generatedAt: Date(timeIntervalSince1970: TimeInterval(generatedAt)), times: times)
}

// Times only from fresh files
func withRestockTimes(
  _ restocks: [PdaRestock], histories: [String: PdaRestockHistory], now: Date, maxAge: TimeInterval,
  wideMargin: Int
) -> [PdaRestock] {
  restocks.map { restock in
    var restock = restock
    restock.restockAt = nil
    restock.restockFrom = nil
    restock.restockSpread = nil
    restock.reliability = nil
    if restock.quantity == 0, let history = histories[restock.countryCode],
      now.timeIntervalSince(history.generatedAt) <= maxAge,
      let time = history.times[restock.id], time.count == 3
    {
      let at = Date(timeIntervalSince1970: TimeInterval(time[0]))
      restock.restockAt = at
      restock.restockFrom = time[1] > wideMargin ? at - TimeInterval(time[1]) : nil
      restock.restockSpread = time[1]
      restock.reliability = time[2]
    }
    return restock
  }
}

// YATA and Prometheus group by country
func parseBackupRestocks(from json: [String: Any], watched: [String]) -> [PdaRestock]? {
  guard let countries = json["stocks"] as? [String: Any] else { return nil }
  var items: [String: Any] = [:]
  for (code, value) in countries {
    guard let details = value as? [String: Any], let update = details["update"] as? Int,
      let stocks = details["stocks"] as? [[String: Any]]
    else { continue }
    for stock in stocks {
      guard let name = stock["name"] as? String, let quantity = stock["quantity"] as? Int else { continue }
      items["\(code)-\(name)"] = ["country": code, "name": name, "quantity": quantity, "updated": update]
    }
  }
  return parseRestocks(from: ["format": 1, "items": items], watched: watched)
}

private let restockCountries = [
  "arg": "Argentina", "can": "Canada", "cay": "Cayman Islands", "chi": "China", "haw": "Hawaii", "jap": "Japan",
  "mex": "Mexico", "sou": "South Africa", "swi": "Switzerland", "uae": "UAE", "uni": "UK",
]

// Watched items found, by country and name
func parseRestocks(from json: [String: Any], watched: [String]) -> [PdaRestock]? {
  guard json["format"] as? Int == 1, let items = json["items"] as? [String: Any] else { return nil }
  let restocks = Set(watched).compactMap { codeName -> PdaRestock? in
    guard let item = items[codeName] as? [String: Any], let code = item["country"] as? String,
      let country = restockCountries[code], let name = item["name"] as? String,
      let quantity = item["quantity"] as? Int, let updated = item["updated"] as? Int
    else { return nil }
    return PdaRestock(
      id: codeName, country: country, name: name, quantity: quantity,
      updated: Date(timeIntervalSince1970: TimeInterval(updated)))
  }
  return restocks.sorted { ($0.country, $0.name) < ($1.country, $1.name) }
}

// Strips the gzip header and trailer
func gunzip(_ data: Data) -> Data? {
  let bytes = [UInt8](data)
  guard bytes.count > 18, bytes[0] == 0x1f, bytes[1] == 0x8b, bytes[2] == 8 else { return nil }
  let flags = bytes[3]
  var offset = 10
  if flags & 4 != 0, offset + 2 <= bytes.count {
    offset += 2 + Int(bytes[offset]) + Int(bytes[offset + 1]) << 8
  }
  for flag: UInt8 in [8, 16] where flags & flag != 0 {
    while offset < bytes.count, bytes[offset] != 0 { offset += 1 }
    offset += 1
  }
  if flags & 2 != 0 { offset += 2 }
  guard offset < bytes.count - 8 else { return nil }
  return try? (Data(bytes[offset..<(bytes.count - 8)]) as NSData).decompressed(using: .zlib) as Data
}

private let restockOutsideSources: Set<String> = ["yata", "prometheus"]

// Mirrors stockMixExcluded in Dart
func restockMixExcluded(_ value: String) -> Set<String> {
  restockOutsideSources.intersection(
    value.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
}

// Mirrors stockInMix in Dart
func restockInMix(_ source: String?, excluded: Set<String>) -> Bool {
  let name = source?.lowercased() ?? ""
  return excluded.isSuperset(of: restockOutsideSources) ? name == "worker" : !excluded.contains(name)
}

// Mirrors newestStockFile in Dart
func newestRestockFile(_ files: [[String: Any]?], now: Date, excluded: Set<String>) -> [String: Any]? {
  // Broken items left out, as in Dart
  func complete(_ item: [String: Any]?) -> [String: Any]? {
    guard let item, item["id"] is Int, item["cost"] is Int, item["quantity"] is Int, item["updated"] is Int,
      let name = item["name"] as? String, !name.isEmpty,
      let country = item["country"] as? String, restockCountries[country.lowercased()] != nil,
      restockInMix(item["source"] as? String, excluded: excluded)
    else { return nil }
    return item
  }
  func valid(_ json: [String: Any]?) -> (items: [String: [String: Any]], generatedAt: Int)? {
    guard let json, json["format"] as? Int == 1, let generatedAt = json["generated_at"] as? Int,
      let items = json["items"] as? [String: Any],
      now.timeIntervalSince1970 - TimeInterval(generatedAt) <= pdaRestockStaleAfter
    else { return nil }
    return (items.compactMapValues { complete($0 as? [String: Any]) }, generatedAt)
  }
  func dates(_ items: [String: [String: Any]]) -> [String: Int] {
    var dates: [String: Int] = [:]
    for item in items.values {
      if let country = item["country"] as? String, let updated = item["updated"] as? Int {
        dates[country] = max(dates[country] ?? 0, updated)
      }
    }
    return dates
  }
  // Emptied files count as no data
  let found = files.compactMap(valid).filter { !$0.items.isEmpty }
  guard let base = found.first else { return nil }
  guard found.count == 2 else { return ["format": 1, "items": base.items] }
  let own = found[1]
  let baseDates = dates(base.items)
  let ownDates = dates(own.items)
  func ownWins(_ item: [String: Any]) -> Bool {
    guard let country = item["country"] as? String else { return false }
    return (ownDates[country] ?? -1) > (baseDates[country] ?? -1)
  }
  let merged = base.items.filter { !ownWins($0.value) }.merging(own.items.filter { ownWins($0.value) }) { $1 }
  return ["format": 1, "items": merged]
}

extension PdaWidgetStore {
  // Nil status: no answer
  static func fetchRestockFile(_ url: URL) async -> (status: Int?, json: [String: Any]?) {
    var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
    if let header = prefs?.string(forKey: "stock_file_header"), !header.isEmpty {
      request.setValue(header, forHTTPHeaderField: "x-pda-map")
    }
    let response = try? await URLSession.shared.data(for: request)
    let status = (response?.1 as? HTTPURLResponse)?.statusCode
    guard status == 200, let file = response.flatMap({ gunzip($0.0) }) else { return (status, nil) }
    return (status, try? JSONSerialization.jsonObject(with: file) as? [String: Any])
  }

  // The CDN keeps the files a minute
  static func fetchRestocks(into snapshot: inout PdaSnapshot) async {
    let watched =
      prefs?.string(forKey: "restocks_watched")?.data(using: .utf8)
      .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String] } ?? []
    guard let url = prefs?.string(forKey: "stock_file_url").flatMap(URL.init(string:)), !watched.isEmpty else {
      snapshot.restocks = []
      snapshot.restocksWatched = watched
      snapshot.restocksFailed = false
      return
    }
    let sameWatched = snapshot.restocksWatched == watched && snapshot.restocks != nil
    if sameWatched, let last = snapshot.restocksFetchedAt, Date().timeIntervalSince(last) < pdaRestockFileEvery {
      return
    }

    snapshot.restocksFetchedAt = Date()
    let workerUrl = prefs?.string(forKey: "stock_worker_file_url").flatMap(URL.init(string:))
    async let first = fetchRestockFile(url)
    async let second: (status: Int?, json: [String: Any]?)? = workerUrl == nil ? nil : fetchRestockFile(workerUrl!)
    var answers = [await first]
    if let worker = await second { answers.append(worker) }
    let excluded = restockMixExcluded(prefs?.string(forKey: "restocks_blocked_sources") ?? "")
    let merged = newestRestockFile(answers.map(\.json), now: Date(), excluded: excluded)
    // Down or old, not refused
    let down = answers.allSatisfy { $0.status == nil || $0.status! >= 500 }
    let readable = answers.contains { $0.status == 200 }
    if let merged, let restocks = parseRestocks(from: merged, watched: watched) {
      snapshot.restocks = restocks
      snapshot.restocksWatched = watched
      snapshot.restocksSource = nil
      snapshot.restocksFailed = false
    } else if down || readable, let backup = await backupRestocks(watched: watched) {
      snapshot.restocks = backup.restocks
      snapshot.restocksWatched = watched
      snapshot.restocksSource = backup.source
      snapshot.restocksFailed = false
      return
    } else {
      snapshot.restocksFailed = true
      // Rows of another watch list are wrong
      if !sameWatched { snapshot.restocks = nil }
      return
    }
    await fetchRestockHistories(into: &snapshot)
  }

  // Only when our file does not answer
  static func backupRestocks(watched: [String]) async -> (restocks: [PdaRestock], source: String)? {
    let sources =
      prefs?.string(forKey: "stock_backup_urls")?.data(using: .utf8)
      .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [[String]] } ?? []
    for source in sources where source.count == 2 {
      guard let url = URL(string: source[1]) else { continue }
      let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 6)
      let response = try? await URLSession.shared.data(for: request)
      guard (response?.1 as? HTTPURLResponse)?.statusCode == 200,
        let json = response.flatMap({ try? JSONSerialization.jsonObject(with: $0.0) as? [String: Any] }),
        let restocks = parseBackupRestocks(from: json, watched: watched)
      else { continue }
      return (restocks, source[0])
    }
    return nil
  }

  // Failed or 304 keeps the last read
  static func fetchRestockHistories(into snapshot: inout PdaSnapshot) async {
    guard let restocks = snapshot.restocks else { return }
    guard prefs?.bool(forKey: "restocks_history_file") == true,
      let template = prefs?.string(forKey: "stock_history_url"), !template.isEmpty
    else {
      snapshot.restockHistories = nil
      snapshot.restocks = withRestockTimes(restocks, histories: [:], now: Date(), maxAge: 0, wideMargin: 0)
      return
    }
    var histories: [String: PdaRestockHistory] = [:]
    for country in Set(restocks.filter { $0.quantity == 0 }.map(\.countryCode)) {
      let previous = snapshot.restockHistories?[country]
      guard let url = URL(string: template.replacingOccurrences(of: "{country}", with: country)) else { continue }
      var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 6)
      if let header = prefs?.string(forKey: "stock_file_header"), !header.isEmpty {
        request.setValue(header, forHTTPHeaderField: "x-pda-map")
      }
      if let etag = previous?.etag {
        request.setValue(etag, forHTTPHeaderField: "If-None-Match")
      }
      let response = try? await URLSession.shared.data(for: request)
      let http = response?.1 as? HTTPURLResponse
      if http?.statusCode == 200, let file = response.flatMap({ gunzip($0.0) }),
        let json = try? JSONSerialization.jsonObject(with: file) as? [String: Any],
        var history = parseRestockHistory(from: json)
      {
        history.etag = http?.value(forHTTPHeaderField: "Etag")
        histories[country] = history
      } else {
        histories[country] = previous
      }
    }
    snapshot.restockHistories = histories
    snapshot.restocks = withRestockTimes(
      restocks, histories: histories, now: Date(),
      maxAge: TimeInterval(prefs?.integer(forKey: "restock_history_max_age") ?? 0),
      wideMargin: prefs?.integer(forKey: "restock_wide_margin") ?? 0)
  }
}
