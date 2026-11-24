import Foundation

extension PdaSnapshot {
  static var preview: PdaSnapshot {
    let now = Date()
    func bar(_ current: Int, _ maximum: Int, _ increment: Int, _ interval: Int) -> PdaBar {
      PdaBar(
        current: current, maximum: maximum, increment: increment, interval: interval,
        firstTick: now + 120, fullAt: now + TimeInterval((maximum - current) / increment * interval))
    }
    return PdaSnapshot(
      fetchedAt: now,
      energy: bar(55, 150, 5, 600),
      nerve: bar(31, 100, 1, 300),
      happy: bar(4245, 5025, 5, 900),
      life: bar(4023, 4023, 201, 300),
      chainCurrent: 0, chainTimeoutAt: nil, chainCooldownEnd: nil,
      statusState: "Okay", statusDescription: "Okay", statusUntil: nil,
      travelDestination: "Torn", travelArrival: nil,
      drugEnd: now + 4 * 3600 + 45 * 60, boosterEnd: now + 44 * 3600, medicalEnd: nil,
      drugLevel: 3, boosterLevel: 4, medicalLevel: 0,
      unreadMessages: 2, newEvents: 5, money: 13_423_708, racing: .none,
      educationEnd: now + 4 * 86400 + 21 * 3600, bankEnd: now + 67 * 86400, bankAmount: 2_409_000_000,
      statusIcons: [4, 29, 32, 42, 51, 57, 84, 85],
      events: [
        PdaListItem(id: "1", time: now - 240, text: "Someone attacked you and lost.", unread: true),
        PdaListItem(id: "2", time: now - 3 * 3600, text: "You were sent $1,000,000 from someone.", unread: true),
        PdaListItem(id: "3", time: now - 9 * 3600, text: "Your faction's organized crime was successful."),
        PdaListItem(id: "4", time: now - 26 * 3600, text: "You have been trained by the director of your company."),
        PdaListItem(id: "5", time: now - 2 * 86400, text: "Someone mugged you and stole $52,301."),
        PdaListItem(id: "6", time: now - 3 * 86400, text: "You have completed the Biology course."),
        PdaListItem(id: "7", time: now - 4 * 86400, text: "Your bazaar sold 3x Xanax for $2,400,000."),
        PdaListItem(id: "8", time: now - 5 * 86400, text: "Someone hospitalized you."),
      ],
      messages: [
        PdaListItem(id: "1", time: now - 600, text: "Chain tonight at 20:00", sender: "Leader", unread: true),
        PdaListItem(id: "2", time: now - 5 * 3600, text: "Trade offer", sender: "Trader"),
        PdaListItem(id: "3", time: now - 30 * 3600, text: "Weekly newsletter", sender: "Faction"),
        PdaListItem(id: "4", time: now - 2 * 86400, text: "Thanks for the help!", sender: "Friend"),
        PdaListItem(id: "5", time: now - 3 * 86400, text: "War starts on Friday", sender: "Leader"),
        PdaListItem(id: "6", time: now - 4 * 86400, text: "Company news", sender: "Director"),
        PdaListItem(id: "7", time: now - 5 * 86400, text: "Re: Bazaar prices", sender: "Trader"),
        PdaListItem(id: "8", time: now - 6 * 86400, text: "Welcome!", sender: "Faction"),
      ],
      logs: [
        PdaListItem(id: "1", time: now - 120, text: "Gym train strength"),
        PdaListItem(id: "2", time: now - 900, text: "Item use Xanax"),
        PdaListItem(id: "3", time: now - 2 * 3600, text: "Attack mug receive"),
        PdaListItem(id: "4", time: now - 5 * 3600, text: "Bazaar sell"),
        PdaListItem(id: "5", time: now - 8 * 3600, text: "Crime success"),
        PdaListItem(id: "6", time: now - 20 * 3600, text: "Travel arrive"),
        PdaListItem(id: "7", time: now - 30 * 3600, text: "Money send"),
        PdaListItem(id: "8", time: now - 50 * 3600, text: "Education complete"),
      ]
    )
  }

  static var chainPreview: PdaSnapshot {
    var snapshot = preview
    snapshot.chainCurrent = 1_234
    snapshot.chainTimeoutAt = snapshot.fetchedAt + 55
    return snapshot
  }

  static var stocksPreview: PdaSnapshot {
    var snapshot = preview
    let companies = [
      PdaStockHolding(
        id: 1, acronym: "FHG", value: 4_120_000_000, profit: 310_000_000, dayProfit: 28_000_000, bonusReady: false,
        bonusProgress: 4, bonusFrequency: 7),
      PdaStockHolding(
        id: 2, acronym: "TCI", value: 1_730_000_000, profit: 245_000_000, dayProfit: 12_500_000, bonusReady: true,
        bonusProgress: 7, bonusFrequency: 7),
      PdaStockHolding(
        id: 3, acronym: "SYS", value: 912_000_000, profit: -48_000_000, dayProfit: -3_200_000, bonusReady: false,
        bonusProgress: 2, bonusFrequency: 7),
      PdaStockHolding(
        id: 4, acronym: "WSU", value: 540_000_000, profit: 62_000_000, dayProfit: 4_000_000, bonusReady: true,
        bonusProgress: 7, bonusFrequency: 7),
      PdaStockHolding(
        id: 5, acronym: "EVL", value: 98_000_000, profit: 4_500_000, dayProfit: nil, bonusReady: false,
        bonusProgress: 0, bonusFrequency: 0),
    ]
    snapshot.portfolio = PdaPortfolio(
      value: companies.map(\.value).reduce(0, +), profit: companies.map(\.profit).reduce(0, +), dayProfit: 41_300_000,
      companies: companies)
    return snapshot
  }

  static var travelPreview: PdaSnapshot {
    var snapshot = preview
    snapshot.travelDestination = "Mexico"
    snapshot.travelDeparture = snapshot.fetchedAt - 9 * 60
    snapshot.travelArrival = snapshot.fetchedAt + 17 * 60
    snapshot.statusState = "Traveling"
    return snapshot
  }

  static var restocksPreview: PdaSnapshot {
    var snapshot = preview
    let updated = snapshot.fetchedAt - 2 * 60
    snapshot.restocks = [
      ("Argentina", "Monkey Plushie", 1240), ("Cayman Islands", "Stingray Plushie", 0), ("China", "Peony", 386),
      ("South Africa", "Xanax", 2917), ("UK", "Red Fox Plushie", 73),
    ].map {
      PdaRestock(
        id: $0.1, country: $0.0, name: $0.1, quantity: $0.2, updated: updated,
        restockAt: $0.2 == 0 ? updated + 32 * 60 : nil, restockSpread: 720, reliability: 80)
    }
    return snapshot
  }
}

extension PdaShortcut {
  static var previews: [PdaShortcut] {
    ["Gym", "Crimes", "Faction", "Items", "Travel", "Bazaar"].enumerated().map {
      PdaShortcut(id: $0.offset, name: $0.element, url: "https://www.torn.com", iconBase64: "", iconTint: "")
    }
  }
}
