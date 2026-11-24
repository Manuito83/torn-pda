import Foundation

struct PdaBar: Codable {
  var current: Int
  var maximum: Int
  var increment: Int
  var interval: Int
  var firstTick: Date
  var fullAt: Date?

  func value(at date: Date) -> Int {
    guard current < maximum, increment > 0, interval > 0, date >= firstTick else { return current }
    let ticks = 1 + Int(date.timeIntervalSince(firstTick)) / interval
    return min(maximum, current + ticks * increment)
  }

  func fullCaption(at date: Date) -> String {
    guard value(at: date) < maximum, let duration = compactDuration(from: date, to: fullAt) else { return "Full" }
    return "Full in \(duration)"
  }

  func fraction(at date: Date) -> Double {
    maximum > 0 ? min(1, Double(value(at: date)) / Double(maximum)) : 0
  }

  func tickDates(until horizon: Date) -> [Date] {
    guard current < maximum, interval > 0 else { return [] }
    let end = min(horizon, fullAt ?? horizon)
    var dates: [Date] = []
    var tick = firstTick
    while tick <= end {
      dates.append(tick)
      tick += TimeInterval(interval)
    }
    return dates
  }
}

struct PdaShortcut: Codable, Identifiable {
  var id: Int
  var name: String
  var url: String
  var iconBase64: String
  var iconTint: String
}

struct PdaSnapshot: Codable {
  var fetchedAt: Date
  var energy: PdaBar
  var nerve: PdaBar
  var happy: PdaBar
  var life: PdaBar
  var chainCurrent: Int
  var chainTimeoutAt: Date?
  var chainCooldownEnd: Date?
  var statusState: String
  var statusDescription: String
  var statusUntil: Date?
  var travelDestination: String
  var travelArrival: Date?
  var travelDeparture: Date?
  var drugEnd: Date?
  var boosterEnd: Date?
  var medicalEnd: Date?
  var drugLevel: Int
  var boosterLevel: Int
  var medicalLevel: Int
  var unreadMessages: Int
  var newEvents: Int
  var money: Int
  var racing: PdaRacing
  var educationEnd: Date?
  var bankEnd: Date?
  var bankAmount: Int
  var statusIcons: [Int]?
  var newEventIds: [String]?
  var events: [PdaListItem]?
  var messages: [PdaListItem]?
  var logs: [PdaListItem]?
  var logsDeniedAt: Date?
  var portfolio: PdaPortfolio?
  var stockPrices: [String: PdaStockPrice]?
  var stockPricesAt: Date?
  var stocksDeniedAt: Date?
  var restocks: [PdaRestock]?
  var restocksWatched: [String]?
  var restocksFetchedAt: Date?
  var restocksFailed: Bool?
  var restocksSource: String?
  var restockHistories: [String: PdaRestockHistory]?
}

enum PdaRacing: String, Codable {
  case none, inProgress, completed
}

struct PdaListItem: Codable, Identifiable {
  var id: String
  var time: Date
  var text: String
  var sender = ""
  var unread = false
}

enum PdaListKind: String, CaseIterable {
  case events, messages, logs

  var widgetKind: String {
    switch self {
    case .events: return "HomeWidgetEvents"
    case .messages: return "HomeWidgetMessages"
    case .logs: return "HomeWidgetLogs"
    }
  }

  var pageKey: String { "list_page_\(rawValue)" }

  var title: String { rawValue.capitalized }

  var action: String {
    switch self {
    case .events: return "events:clicked"
    case .messages: return "messages:clicked"
    case .logs: return "shortcut:https://www.torn.com/page.php?sid=log"
    }
  }

  func action(for item: PdaListItem) -> String {
    guard self == .messages, !item.id.isEmpty else { return action }
    return "shortcut:https://www.torn.com/messages.php#/p=read&ID=\(item.id)&suffix=inbox"
  }

  func items(in snapshot: PdaSnapshot) -> [PdaListItem]? {
    switch self {
    case .events: return snapshot.events
    case .messages: return snapshot.messages
    case .logs: return snapshot.logs
    }
  }
}

struct PdaStatusIcon {
  var asset: String
  var action: String? = nil
  var end: KeyPath<PdaSnapshot, Date?>? = nil
}

// Status icons the app shows
let pdaStatusIcons: [Int: PdaStatusIcon] = {
  var icons = [
    15: PdaStatusIcon(asset: "hospital", action: "hospital:status:icon:clicked", end: \.statusUntil),
    16: PdaStatusIcon(asset: "jail", action: "jail:status:icon:clicked", end: \.statusUntil),
    17: PdaStatusIcon(asset: "racing_progress", action: "racing:clicked"),
    18: PdaStatusIcon(asset: "racing_completed", action: "racing:clicked"),
    20: PdaStatusIcon(asset: "status_icon20", action: "education:clicked"),
    29: PdaStatusIcon(asset: "status_icon29", action: "bank:clicked", end: \.bankEnd),
    30: PdaStatusIcon(asset: "status_icon30", action: "bank:clicked"),
  ]
  for level in 1...5 {
    icons[38 + level] = PdaStatusIcon(asset: "booster\(level)", action: "booster:clicked", end: \.boosterEnd)
    icons[43 + level] = PdaStatusIcon(asset: "medical\(level)", action: "medical:clicked", end: \.medicalEnd)
    icons[48 + level] = PdaStatusIcon(asset: "drug\(level)", action: "drug:clicked", end: \.drugEnd)
  }
  for id in [3, 4, 12, 13, 31, 32, 33, 37, 75, 76] + Array(57...61) + Array(63...68) + Array(78...81) + Array(83...86) {
    icons[id] = PdaStatusIcon(asset: "status_icon\(id)")
  }
  return icons
}()

func parseList(_ kind: PdaListKind, from json: [String: Any], newIds: Set<String>) -> [PdaListItem]? {
  guard let rows = json[kind == .logs ? "log" : kind.rawValue] as? [[String: Any]] else { return nil }
  return rows.prefix(pdaListLimit).map { row in
    let id = "\(row["id"] ?? "")"
    let time = Date(timeIntervalSince1970: (row["timestamp"] as? NSNumber)?.doubleValue ?? 0)
    switch kind {
    case .events:
      return PdaListItem(id: id, time: time, text: plainText(row["event"]), unread: newIds.contains(id))
    case .messages:
      let seen = row["seen"] as? Bool
      return PdaListItem(
        id: id, time: time, text: plainText(row["topic"]),
        sender: plainText((row["sender"] as? [String: Any])?["name"]),
        unread: seen.map { !$0 } ?? newIds.contains(id))
    case .logs:
      return PdaListItem(id: id, time: time, text: plainText((row["details"] as? [String: Any])?["title"]))
    }
  }
}

let pdaListLimit = 25

private func plainText(_ value: Any?) -> String {
  var text = (value as? String ?? "").replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
  for (entity, character) in [("&quot;", "\""), ("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">")] {
    text = text.replacingOccurrences(of: entity, with: character)
  }
  text = text.replacing(#/&#([xX]?)([0-9a-fA-F]+);/#) { match in
    let scalar = UInt32(match.output.2, radix: match.output.1.isEmpty ? 10 : 16).flatMap { Unicode.Scalar($0) }
    return scalar.map { String(Character($0)) } ?? String(match.output.0)
  }
  return text.replacingOccurrences(of: "&amp;", with: "&").trimmingCharacters(in: .whitespacesAndNewlines)
}

enum PdaApiError: Error {
  case noKey
  case torn(code: Int, reason: String)
  case network
}

func parseSnapshot(from json: [String: Any], fetchedAt: Date) -> PdaSnapshot {
  func int(_ dict: [String: Any]?, _ key: String) -> Int {
    (dict?[key] as? NSNumber)?.intValue ?? 0
  }

  func after(_ seconds: Int) -> Date? {
    seconds > 0 ? fetchedAt + TimeInterval(seconds) : nil
  }

  func epoch(_ seconds: Int) -> Date? {
    seconds > 0 ? Date(timeIntervalSince1970: TimeInterval(seconds)) : nil
  }

  func bar(_ key: String) -> PdaBar {
    let raw = json[key] as? [String: Any]
    return PdaBar(
      current: int(raw, "current"),
      maximum: int(raw, "maximum"),
      increment: int(raw, "increment"),
      interval: int(raw, "interval"),
      firstTick: fetchedAt + TimeInterval(int(raw, "ticktime")),
      fullAt: after(int(raw, "fulltime"))
    )
  }

  let status = json["status"] as? [String: Any]
  let travel = json["travel"] as? [String: Any]
  let chain = json["chain"] as? [String: Any]
  let cooldowns = json["cooldowns"] as? [String: Any]
  let icons = json["icons"] as? [String: Any] ?? [:]
  let bank = json["city_bank"] as? [String: Any]

  // Torn shows the cooldown level as icons
  func level(firstIcon: Int) -> Int {
    (0..<5).first { icons["icon\(firstIcon + $0)"] != nil }.map { $0 + 1 } ?? 0
  }
  let messages = json["messages"] as? [String: Any] ?? [:]
  let events = json["events"] as? [String: Any] ?? [:]

  let unread = messages.values.filter { (($0 as? [String: Any])?["seen"] as? NSNumber)?.intValue == 0 }
  let life = json["life"] as? [String: Any]
  let lowLife = int(life, "current") <= int(life, "maximum") / 4
  let statusIcons = icons.keys.compactMap { Int($0.dropFirst(4)) }.filter { $0 != 12 || lowLife }.sorted()

  return PdaSnapshot(
    fetchedAt: fetchedAt,
    energy: bar("energy"),
    nerve: bar("nerve"),
    happy: bar("happy"),
    life: bar("life"),
    chainCurrent: int(chain, "current"),
    chainTimeoutAt: after(int(chain, "timeout")),
    chainCooldownEnd: after(int(chain, "cooldown")),
    statusState: status?["state"] as? String ?? "Okay",
    statusDescription: status?["description"] as? String ?? "",
    statusUntil: epoch(int(status, "until")),
    travelDestination: travel?["destination"] as? String ?? "Torn",
    travelArrival: int(travel, "time_left") > 0 ? epoch(int(travel, "timestamp")) : nil,
    travelDeparture: int(travel, "time_left") > 0 ? epoch(int(travel, "departed")) : nil,
    drugEnd: after(int(cooldowns, "drug")),
    boosterEnd: after(int(cooldowns, "booster")),
    medicalEnd: after(int(cooldowns, "medical")),
    drugLevel: level(firstIcon: 49),
    boosterLevel: level(firstIcon: 39),
    medicalLevel: level(firstIcon: 44),
    unreadMessages: unread.count,
    newEvents: events.count,
    money: (json["money_onhand"] as? NSNumber)?.intValue ?? 0,
    racing: icons["icon17"] != nil ? .inProgress : icons["icon18"] != nil ? .completed : .none,
    educationEnd: after(int(json, "education_timeleft")),
    bankEnd: after(int(bank, "time_left")),
    bankAmount: int(bank, "amount"),
    statusIcons: statusIcons,
    newEventIds: Array(events.keys)
  )
}

enum PdaStatusKind {
  case okay, hospital, jail, traveling, abroad, other
}

struct PdaStatus {
  var kind: PdaStatusKind
  var title: String
  var until: Date?
  var icons: [String] = []
}

extension PdaSnapshot {
  func status(at date: Date) -> PdaStatus {
    let abroad = travelDestination != "Torn" && !travelDestination.isEmpty
    let flying = travelArrival.map { $0 > date } ?? false
    let lockedUntil = statusUntil.flatMap { $0 > date ? $0 : nil }
    let place = shortCountry(travelDestination)
    let flag = "ball_\(countryAsset(travelDestination))"

    if statusState == "Jail", let until = lockedUntil {
      return PdaStatus(kind: .jail, title: "Jail for", until: until, icons: ["jail"])
    }
    if statusState == "Hospital", flying, !abroad {
      return PdaStatus(kind: .hospital, title: "Repatriated in", until: travelArrival, icons: ["plane_left"])
    }
    if statusState == "Hospital", let until = lockedUntil {
      if abroad {
        return PdaStatus(kind: .hospital, title: "Hospital in \(place):", until: until, icons: [flag, "hospital"])
      }
      return PdaStatus(kind: .hospital, title: "Hospital for", until: until, icons: ["hospital"])
    }
    if flying {
      return abroad
        ? PdaStatus(kind: .traveling, title: "\(place) in", until: travelArrival, icons: ["plane_right", flag])
        : PdaStatus(kind: .traveling, title: "Torn in", until: travelArrival, icons: ["plane_left"])
    }
    if abroad {
      return PdaStatus(kind: .abroad, title: "Visiting \(place)", until: nil, icons: [flag])
    }
    switch statusState {
    case "Okay", "Hospital", "Jail", "Traveling", "Abroad":
      return PdaStatus(kind: .okay, title: "Okay", until: nil)
    default:
      return PdaStatus(kind: .other, title: statusDescription.isEmpty ? statusState : statusDescription, until: nil)
    }
  }

  func cooldownEnd(_ cooldown: PdaCooldown) -> Date? {
    switch cooldown {
    case .drug: return drugEnd
    case .medical: return medicalEnd
    case .booster: return boosterEnd
    }
  }

  func cooldownIcon(_ cooldown: PdaCooldown) -> String {
    let level: Int
    switch cooldown {
    case .drug: level = drugLevel
    case .medical: level = medicalLevel
    case .booster: level = boosterLevel
    }
    return "\(cooldown.rawValue)\(min(max(level, 1), 5))"
  }

  func chainOnCooldown(at date: Date) -> Bool {
    chainCooldownEnd.map { $0 > date } ?? false
  }

  // Past 100000 the bar stays full
  var chainTier: Int {
    let tiers = [10, 25, 50, 100, 250, 500, 1000, 2500, 5000, 10000, 25000, 50000, 100_000]
    return tiers.first { chainCurrent < $0 } ?? chainCurrent
  }

  func changeDates(until horizon: Date) -> [Date] {
    var dates = [energy, nerve, happy, life].flatMap { $0.tickDates(until: horizon) }
    dates += [
      statusUntil, travelArrival, drugEnd, boosterEnd, medicalEnd, chainTimeoutAt, chainTimeoutAt.map { $0 - 60 },
      chainCooldownEnd, educationEnd, bankEnd,
    ]
      .compactMap { $0 }
      .filter { $0 <= horizon }
    dates += (restocks ?? []).flatMap { [$0.staleAt, $0.restockAt, $0.restockFrom] }.compactMap { $0 }
      .filter { $0 <= horizon }
    return Set(dates).filter { $0 > fetchedAt }.sorted()
  }
}

func countryAsset(_ name: String) -> String {
  switch name {
  case "United Kingdom": return "uk"
  case "Cayman Islands": return "cayman"
  case "United Arab Emirates", "UAE": return "uae"
  default: return name.lowercased().replacingOccurrences(of: " ", with: "-")
  }
}

func shortCountry(_ name: String) -> String {
  switch name {
  case "Cayman Islands": return "Cayman"
  case "South Africa": return "S. Africa"
  case "United Kingdom": return "UK"
  default: return name
  }
}

func compactDuration(from start: Date, to end: Date?) -> String? {
  guard let end, end > start else { return nil }
  let minutes = Int(end.timeIntervalSince(start)) / 60
  let days = minutes / 1440
  let hours = (minutes % 1440) / 60
  if days > 0 { return "\(days)d \(hours)h" }
  if hours > 0 { return "\(hours)h \(String(format: "%02d", minutes % 60))m" }
  return "\(max(1, minutes % 60))m"
}

func compactAge(of time: Date, at date: Date) -> String {
  let minutes = max(0, Int(date.timeIntervalSince(time)) / 60)
  if minutes < 1 { return "now" }
  if minutes < 60 { return "\(minutes)m" }
  if minutes < 1440 { return "\(minutes / 60)h" }
  if minutes < 43200 { return "\(minutes / 1440)d" }
  return "\(minutes / 43200)mo"
}

func compactMoney(_ value: Int) -> String {
  let amount = Double(value)
  switch value {
  case 999_950_000_000...: return String(format: "$%.1fT", amount / 1e12)
  case 999_950_000...: return String(format: "$%.1fB", amount / 1e9)
  case 999_500...: return String(format: "$%.1fM", amount / 1e6)
  case 9_950...: return String(format: "$%.0fK", amount / 1e3)
  case 1_000...: return String(format: "$%.1fK", amount / 1e3)
  default: return "$\(value)"
  }
}
