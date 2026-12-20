import AppIntents
import Foundation
import WidgetKit

enum PdaLockBar: String, AppEnum {
  case energy, nerve, happy, life

  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Bar"
  static let caseDisplayRepresentations: [PdaLockBar: DisplayRepresentation] = [
    .energy: "Energy", .nerve: "Nerve", .happy: "Happy", .life: "Life",
  ]
}

struct PdaBarsIntent: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Torn PDA"
  static let description = IntentDescription("Bars, status, cooldowns and shortcuts.")

  @Parameter(title: "Shortcuts in medium size", default: true)
  var showShortcuts: Bool

  @Parameter(title: "Show money", default: true)
  var showMoney: Bool

  @Parameter(title: "Lock screen bar", default: .energy)
  var lockBar: PdaLockBar
}

struct PdaRefreshIntent: AppIntent {
  static let title: LocalizedStringResource = "Refresh Torn PDA widget"
  static let isDiscoverable = false

  func perform() async throws -> some IntentResult {
    UserDefaults(suiteName: pdaAppGroup)?.set(true, forKey: "widget_force_fetch")
    UserDefaults(suiteName: pdaAppGroup)?.set(Date(), forKey: "widget_reload_requested")
    WidgetCenter.shared.reloadAllTimelines()
    return .result()
  }
}

enum PdaCooldown: String, AppEnum, CaseIterable {
  case drug, medical, booster

  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Cooldown"
  static let caseDisplayRepresentations: [PdaCooldown: DisplayRepresentation] = [
    .drug: "Drug", .medical: "Medical", .booster: "Booster",
  ]
}

struct PdaSnapshotEntry<Configuration>: TimelineEntry {
  var date: Date
  var snapshot: PdaSnapshot?
  var error: String?
  var shortcuts: [PdaShortcut]
  var use24h: Bool
  var tornTime: Bool
  var cooldownEndTime: Bool
  var hiddenStatusIcons: Set<Int> = []
  var stocksDayMode = false
  var listPages: [PdaListKind: Int] = [:]
  var reloading = false
  var paused = false
  var configuration: Configuration
}

typealias PdaEntry = PdaSnapshotEntry<PdaBarsIntent>

struct PdaIntentProvider<Intent: WidgetConfigurationIntent>: AppIntentTimelineProvider {
  var preview: () -> PdaSnapshot = { .preview }

  func placeholder(in context: Context) -> PdaSnapshotEntry<Intent> {
    PdaWidgetStore.previewEntry(snapshot: preview(), configuration: Intent())
  }

  func snapshot(for configuration: Intent, in context: Context) async -> PdaSnapshotEntry<Intent> {
    if context.isPreview { return PdaWidgetStore.previewEntry(snapshot: preview(), configuration: configuration) }
    return PdaWidgetStore.entry(
      at: Date(), snapshot: PdaWidgetStore.cachedSnapshot(), error: nil, configuration: configuration)
  }

  func timeline(for configuration: Intent, in context: Context) async -> Timeline<PdaSnapshotEntry<Intent>> {
    await PdaWidgetStore.timeline(configuration: configuration)
  }
}

struct PdaStaticProvider: TimelineProvider {
  var kind: String? = nil
  var preview: () -> PdaSnapshot = { .preview }
  var watchesRestocks = false

  func placeholder(in context: Context) -> PdaSnapshotEntry<Void> {
    PdaWidgetStore.previewEntry(snapshot: preview(), configuration: ())
  }

  func getSnapshot(in context: Context, completion: @escaping (PdaSnapshotEntry<Void>) -> Void) {
    if context.isPreview { return completion(placeholder(in: context)) }
    completion(
      PdaWidgetStore.entry(at: Date(), snapshot: PdaWidgetStore.cachedSnapshot(), error: nil, configuration: ()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<PdaSnapshotEntry<Void>>) -> Void) {
    Task {
      completion(await PdaWidgetStore.timeline(configuration: (), kind: kind, watchesRestocks: watchesRestocks))
    }
  }
}

enum PdaWidgetStore {
  static var prefs: UserDefaults? { UserDefaults(suiteName: pdaAppGroup) }

  static func timeline<C>(configuration: C, kind: String? = nil, watchesRestocks: Bool = false) async -> Timeline<
    PdaSnapshotEntry<C>
  > {
    let now = Date()
    // No fetching while paused, the app reloads the timeline on open
    if isPaused(at: now) {
      let paused = entry(at: now, snapshot: nil, error: nil, configuration: configuration)
      return Timeline(entries: [paused], policy: .after(now + 3600))
    }
    let localReload = isLocalReload(kind: kind, at: now)
    let (snapshot, failure): (PdaSnapshot?, String?)
    if localReload {
      (snapshot, failure) = (cachedSnapshot(), prefs?.string(forKey: "widget_fetch_error"))
    } else {
      (snapshot, failure) = await latestSnapshot(now: now)
    }
    let horizon = now + 4 * 3600
    var dates = [now] + (snapshot?.changeDates(until: horizon) ?? []).filter { $0 > now }
    let first = entry(at: now, snapshot: snapshot, error: failure, configuration: configuration)
    let requested = prefs?.object(forKey: "widget_reload_requested") as? Date
    let reloading = !localReload && (requested.map { now.timeIntervalSince($0) < 40 } ?? false)
    // Entry that ends the spin
    if reloading, !dates.contains(where: { $0 > now && $0 < now + 40 }) { dates.insert(now + 40, at: 1) }
    let entries = dates.map { date in
      var next = first
      next.date = date
      next.reloading = reloading && date == now
      return next
    }
    var reloadAt =
      localReload
      ? max(now + 60, (snapshot?.fetchedAt ?? now) + 15 * 60)
      : now + 15 * 60
    if watchesRestocks {
      // Early reload may have read old file
      let due = prefs?.object(forKey: "restocks_reload_due") as? Date
      if let due, now < due - 60, snapshot?.restocks?.contains(where: { $0.quantity == 0 }) == true {
        reloadAt = now + 90
      }
      prefs?.set(reloadAt, forKey: "restocks_reload_due")
    }
    return Timeline(entries: entries, policy: .after(reloadAt))
  }

  static func isLocalReload(kind: String?, at now: Date) -> Bool {
    guard let kind, prefs?.bool(forKey: "widget_force_fetch") != true,
      let requested = prefs?.object(forKey: pdaLocalReloadKey(kind)) as? Date
    else { return false }
    let age = now.timeIntervalSince(requested)
    return age >= -5 && age < 10
  }

  static func entry<C>(at date: Date, snapshot: PdaSnapshot?, error: String?, configuration: C)
    -> PdaSnapshotEntry<C>
  {
    let paused = isPaused(at: date)
    return PdaSnapshotEntry(
      date: date,
      snapshot: paused ? nil : snapshot,
      error: paused ? nil : error,
      shortcuts: shortcuts(),
      use24h: prefs?.string(forKey: "widget_time_format") != "12",
      tornTime: prefs?.string(forKey: "widget_time_zone") == "torn",
      cooldownEndTime: prefs?.string(forKey: "widget_cooldown_mode") == "endTime",
      hiddenStatusIcons: hiddenStatusIcons(),
      stocksDayMode: prefs?.bool(forKey: "stocks_day_mode") == true,
      listPages: Dictionary(
        uniqueKeysWithValues: PdaListKind.allCases.map { ($0, prefs?.integer(forKey: $0.pageKey) ?? 0) }),
      paused: paused,
      configuration: configuration
    )
  }

  // No recorded open counts as open, switch off never pauses
  static func isPaused(at date: Date) -> Bool {
    if prefs?.bool(forKey: "widgets_pause_off") == true { return false }
    let lastOpen = prefs?.integer(forKey: "app_last_open") ?? 0
    return lastOpen > 0 && date.timeIntervalSince1970 - Double(lastOpen) > pdaPauseAfter
  }

  static func hiddenStatusIcons() -> Set<Int> {
    guard let data = prefs?.string(forKey: "status_icons_hidden")?.data(using: .utf8),
      let ids = try? JSONSerialization.jsonObject(with: data) as? [String]
    else { return [] }
    return Set(ids.compactMap { Int($0.dropFirst(4)) })
  }

  static func previewEntry<C>(snapshot: PdaSnapshot, configuration: C) -> PdaSnapshotEntry<C> {
    var preview = entry(at: Date(), snapshot: snapshot, error: nil, configuration: configuration)
    preview.shortcuts = PdaShortcut.previews
    preview.use24h = true
    preview.tornTime = false
    return preview
  }

  // One API call for every widget kind
  static func latestSnapshot(now: Date) async -> (PdaSnapshot?, String?) {
    func date(_ key: String) -> Date? { prefs?.object(forKey: key) as? Date }
    // Awaited before the lock check
    let placed = await placedKinds()
    let lists = [PdaListKind.events, .messages, .logs].filter { placed.contains($0.widgetKind) }
    let withStocks = placed.contains(pdaStocksKind)
    let withRestocks = placed.contains(pdaRestocksKind)

    if let started = date("widget_fetch_started"), now.timeIntervalSince(started) < 20,
      (date("widget_fetch_finished") ?? .distantPast) < started
    {
      let deadline = started + 20
      while Date() < deadline, (date("widget_fetch_finished") ?? .distantPast) < started, !Task.isCancelled {
        try? await Task.sleep(nanoseconds: 1_000_000_000)
      }
      return (cachedSnapshot(), prefs?.string(forKey: "widget_fetch_error"))
    }

    let cached = cachedSnapshot()
    // Widget just placed, no data yet
    let missingList = cached.map { cached in
      lists.contains { $0.items(in: cached) == nil && ($0 != .logs || cached.logsDeniedAt == nil) }
        || withStocks && cached.portfolio == nil && cached.stocksDeniedAt == nil
        || withRestocks && cached.restocks == nil
    } ?? false
    let listsDue = now.timeIntervalSince(date("widget_lists_fetch_started") ?? .distantPast) > 60
    let forced = prefs?.bool(forKey: "widget_force_fetch") == true
    guard shouldFetch(now: now) || missingList && listsDue else {
      return (cached, prefs?.string(forKey: "widget_fetch_error"))
    }

    prefs?.set(now, forKey: "widget_fetch_started")
    if !lists.isEmpty || withStocks || withRestocks {
      prefs?.set(now, forKey: "widget_lists_fetch_started")
    }
    var snapshot = cached
    var failure: String?
    do {
      snapshot = try await fetch(
        lists: lists, withCounter: placed.contains("HomeWidgetTornPda"), withStocks: withStocks,
        withRestocks: withRestocks, forced: forced, previous: cached)
    } catch PdaApiError.noKey {
      snapshot = nil
      clearSnapshot()
      failure = missingKeyMessage
    } catch PdaApiError.torn(let code, let reason) {
      if [2, 13, 16, 18].contains(code) {
        snapshot = nil
        clearSnapshot()
      }
      failure = "API error: \(reason)"
    } catch {
      failure = "Could not reach Torn"
    }
    prefs?.set(failure, forKey: "widget_fetch_error")
    prefs?.set(Date(), forKey: "widget_fetch_finished")
    return (snapshot, failure)
  }

  static func cachedSnapshot() -> PdaSnapshot? {
    guard let data = prefs?.data(forKey: "widget_snapshot") else { return nil }
    return try? JSONDecoder().decode(PdaSnapshot.self, from: data)
  }

  // Nil: app has shared nothing yet
  static var missingKeyMessage: String {
    prefs?.string(forKey: "widget_api_key") == nil
      ? "Open Torn PDA once and come back. Still here? Tap Reload."
      : "Add your API key in Torn PDA"
  }

  static func clearSnapshot() {
    prefs?.removeObject(forKey: "widget_snapshot")
  }

  static func shouldFetch(now: Date) -> Bool {
    let elapsed = (prefs?.object(forKey: "widget_fetch_started") as? Date)
      .map { now.timeIntervalSince($0) } ?? .infinity
    if prefs?.bool(forKey: "widget_force_fetch") == true {
      prefs?.set(false, forKey: "widget_force_fetch")
      return elapsed > 10
    }
    return elapsed > 60
  }

  static func placedKinds() async -> Set<String> {
    await withCheckedContinuation { continuation in
      WidgetCenter.shared.getCurrentConfigurations { result in
        continuation.resume(returning: Set(((try? result.get()) ?? []).map(\.kind)))
      }
    }
  }

  static func fetch(
    lists: [PdaListKind], withCounter: Bool, withStocks: Bool, withRestocks: Bool, forced: Bool,
    previous: PdaSnapshot?
  ) async throws -> PdaSnapshot {
    guard let key = prefs?.string(forKey: "widget_api_key"), !key.isEmpty else { throw PdaApiError.noKey }

    let selections = "profile,icons,bars,cooldowns,newevents,travel,money,education"
    // Denied keys retry on manual reload
    let stocksDue = withStocks && (previous?.stocksDeniedAt == nil || forced)
    var stocksDeniedAt = previous?.stocksDeniedAt
    let json: [String: Any]
    do {
      json = try await tornApi("user/", ["selections": selections + (stocksDue ? ",stocks" : "")], key: key)
      if stocksDue { stocksDeniedAt = nil }
    } catch PdaApiError.torn(16, _) where stocksDue {
      json = try await tornApi("user/", ["selections": selections], key: key)
      stocksDeniedAt = Date()
    }
    var snapshot = parseSnapshot(from: json, fetchedAt: Date())
    snapshot.events = previous?.events
    snapshot.messages = previous?.messages
    snapshot.unreadMessages = previous?.unreadMessages ?? 0
    snapshot.logs = previous?.logs
    snapshot.logsDeniedAt = previous?.logsDeniedAt
    if withStocks {
      snapshot.stocksDeniedAt = stocksDeniedAt
      snapshot.portfolio = previous?.portfolio
      snapshot.stockPrices = previous?.stockPrices
      snapshot.stockPricesAt = previous?.stockPricesAt
    }
    if withRestocks {
      snapshot.restocks = previous?.restocks
      snapshot.restocksWatched = previous?.restocksWatched
      snapshot.restocksFetchedAt = previous?.restocksFetchedAt
      snapshot.restocksFailed = previous?.restocksFailed
      snapshot.restocksSource = previous?.restocksSource
      snapshot.restockHistories = previous?.restockHistories
    }
    // iOS may stop the next calls
    saveSnapshot(snapshot)

    let withMessages = lists.contains(.messages)
    var inbox = lists.filter { $0 != .logs }.map(\.rawValue)
    if withCounter && !withMessages { inbox.append("newmessages") }
    if !inbox.isEmpty {
      func inboxCall(_ selections: [String]) async throws -> [String: Any] {
        let query = [
          "selections": selections.joined(separator: ","), "limit": "\(withCounter ? 100 : pdaListLimit)",
          "striptags": "true",
        ]
        return try await tornApi("v2/user", query, key: key)
      }
      var response: [String: Any]?
      do {
        response = try await inboxCall(inbox)
      } catch PdaApiError.torn(let code, _) where [4, 16].contains(code) && inbox.count > 1 {
        // One refused selection fails them all
        response = try? await inboxCall([PdaListKind.events.rawValue])
      } catch {}
      if let response {
        let newEventIds = Set(snapshot.newEventIds ?? [])
        if withCounter, let messages = response["messages"] as? [[String: Any]] {
          snapshot.unreadMessages = messages.filter { $0["seen"] as? Bool == false }.count
        }
        if let events = parseList(.events, from: response, newIds: newEventIds) {
          if events.map(\.id) != snapshot.events?.map(\.id) { prefs?.removeObject(forKey: PdaListKind.events.pageKey) }
          snapshot.events = events
        }
        if withMessages, let messages = parseList(.messages, from: response, newIds: []) {
          if messages.map(\.id) != snapshot.messages?.map(\.id) { prefs?.removeObject(forKey: PdaListKind.messages.pageKey) }
          snapshot.messages = messages
        }
      }
    }

    // Limited keys get error 16
    if lists.contains(.logs) {
      do {
        let response = try await tornApi("v2/user", ["selections": "log", "limit": "\(pdaListLimit)"], key: key)
        if let logs = parseList(.logs, from: response, newIds: []) {
          if logs.map(\.id) != snapshot.logs?.map(\.id) { prefs?.removeObject(forKey: PdaListKind.logs.pageKey) }
          snapshot.logs = logs
        }
        snapshot.logsDeniedAt = nil
      } catch PdaApiError.torn(16, _) {
        snapshot.logs = nil
        snapshot.logsDeniedAt = Date()
      } catch {}
    }

    if stocksDue, stocksDeniedAt == nil {
      let fresh = snapshot.stockPricesAt.map { Date().timeIntervalSince($0) < pdaStockPricesMaxAge } ?? false
      var portfolio = stockPortfolio(from: json, prices: fresh ? snapshot.stockPrices ?? [:] : [:])
      // Stale prices or a new stock
      if portfolio == nil {
        snapshot.stockPricesAt = Date()
        if let market = try? await tornApi("torn/", ["selections": "stocks"], key: key) {
          var prices = parseStockPrices(from: market)
          let ownedIds = Set((json["stocks"] as? [String: Any] ?? [:]).values.compactMap { stock in
            ((stock as? [String: Any])?["stock_id"] as? NSNumber)?.intValue
          })
          await withTaskGroup(of: (Int, Double?).self) { group in
            for id in ownedIds where prices["\(id)"] != nil {
              group.addTask {
                let reply = try? await tornApi("v2/torn/\(id)/stocks", [:], key: key)
                return (id, reply.flatMap(parseStockDayStart))
              }
            }
            for await (id, dayStart) in group { prices["\(id)"]?.dayStart = dayStart }
          }
          snapshot.stockPrices = prices
        }
        portfolio = stockPortfolio(from: json, prices: snapshot.stockPrices ?? [:])
      }
      snapshot.portfolio = portfolio ?? snapshot.portfolio
    }

    if withRestocks { await fetchRestocks(into: &snapshot) }

    saveSnapshot(snapshot)
    return snapshot
  }

  static func saveSnapshot(_ snapshot: PdaSnapshot) {
    if let encoded = try? JSONEncoder().encode(snapshot) {
      prefs?.set(encoded, forKey: "widget_snapshot")
    }
  }

  static func tornApi(_ path: String, _ query: [String: String], key: String) async throws -> [String: Any] {
    var components = URLComponents(string: "https://api.torn.com/\(path)")!
    components.queryItems =
      query.map { URLQueryItem(name: $0.key, value: $0.value) } + [
        URLQueryItem(name: "comment", value: "PDA-Widget"), URLQueryItem(name: "key", value: key),
      ]
    var request = URLRequest(url: components.url!)
    request.timeoutInterval = 15

    let data: Data
    do {
      (data, _) = try await URLSession.shared.data(for: request)
    } catch {
      throw PdaApiError.network
    }
    guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      throw PdaApiError.network
    }
    if let error = json["error"] as? [String: Any] {
      throw PdaApiError.torn(code: (error["code"] as? NSNumber)?.intValue ?? 0, reason: error["error"] as? String ?? "")
    }
    return json
  }

  static func shortcuts() -> [PdaShortcut] {
    guard let prefs else { return [] }
    let count = prefs.integer(forKey: "shortcuts_number")
    return (0..<min(count, 9)).compactMap { index in
      let name = prefs.string(forKey: "shortcut\(index + 1)_name") ?? ""
      let url = prefs.string(forKey: "shortcut\(index + 1)_url") ?? ""
      guard !name.isEmpty, !url.isEmpty else { return nil }
      return PdaShortcut(
        id: index, name: name, url: url,
        iconBase64: prefs.string(forKey: "shortcut\(index + 1)_icon") ?? "",
        iconTint: prefs.string(forKey: "shortcut\(index + 1)_icon_tint") ?? "")
    }
  }
}
