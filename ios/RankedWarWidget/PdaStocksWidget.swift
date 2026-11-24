import AppIntents
import SwiftUI
import WidgetKit

struct PdaStocksView: View {
  @Environment(\.widgetFamily) private var family
  var entry: PdaSnapshotEntry<Void>

  var body: some View {
    if let snapshot = entry.snapshot {
      Group {
        if let portfolio = snapshot.portfolio, snapshot.stocksDeniedAt == nil, !portfolio.companies.isEmpty {
          if family == .systemMedium {
            HStack(alignment: .top, spacing: 14) {
              summary(portfolio)
                .frame(width: 112)
              VStack(spacing: 6) {
                modeButton
                ForEach(portfolio.companies.prefix(5)) { row($0) }
                Spacer(minLength: 0)
              }
            }
          } else {
            summary(portfolio)
          }
        } else {
          VStack(alignment: .leading, spacing: 0) {
            title
            Text(
              snapshot.stocksDeniedAt != nil
                ? "Limited access key needed" : snapshot.portfolio == nil ? "Loading..." : "No stocks"
            )
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
          }
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .widgetURL(pdaLink("stocks:clicked"))
    } else {
      PdaMessageView(message: entry.error ?? "Loading...", isError: entry.error != nil)
    }
  }

  private var title: some View {
    HStack(spacing: 6) {
      Image(systemName: "chart.line.uptrend.xyaxis")
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(PdaColors.green)
      Text("Stocks")
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(.secondary)
      Spacer(minLength: 0)
      PdaFooter(entry: entry, showsTime: false)
    }
  }

  private func summary(_ portfolio: PdaPortfolio) -> some View {
    let ready = portfolio.readyBonuses
    return VStack(alignment: .leading, spacing: 2) {
      title
      Spacer(minLength: 4)
      Text(verbatim: compactMoney(portfolio.value))
        .font(.system(size: 28, weight: .bold).monospacedDigit())
        .lineLimit(1)
        .minimumScaleFactor(0.6)
      profit(portfolio.profit, size: 15, percent: portfolio.profitPercent)
      if let day = portfolio.dayProfit {
        HStack(spacing: 4) {
          Text(verbatim: "24h")
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
          profit(day, size: 12)
        }
      }
      Spacer(minLength: 4)
      HStack(spacing: 4) {
        Image(systemName: "checkmark.seal.fill")
          .font(.system(size: 12))
          .foregroundStyle(ready > 0 ? PdaColors.green : Color.secondary)
        Text(verbatim: ready == 0 ? "No bonus ready" : ready == 1 ? "1 bonus ready" : "\(ready) bonuses ready")
          .font(.system(size: 12))
          .foregroundStyle(ready > 0 ? Color.primary : Color.secondary)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func row(_ company: PdaStockHolding) -> some View {
    HStack(spacing: 6) {
      Text(verbatim: company.acronym)
        .font(.system(size: 12, weight: .semibold))
        .lineLimit(1)
        .frame(width: 36, alignment: .leading)
      Text(verbatim: compactMoney(company.value))
        .font(.system(size: 12).monospacedDigit())
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .trailing)
      Group {
        if entry.stocksDayMode, company.dayProfit == nil {
          Text(verbatim: "-")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
        } else {
          profit(entry.stocksDayMode ? company.dayProfit ?? 0 : company.profit, size: 11)
        }
      }
      .frame(width: 56, alignment: .trailing)
      Group {
        if company.bonusReady {
          Image(systemName: "checkmark.seal.fill")
            .font(.system(size: 12))
            .foregroundStyle(PdaColors.green)
        } else if company.bonusFrequency > 0 {
          VStack(spacing: 2) {
            Text(verbatim: "\(company.bonusProgress)/\(company.bonusFrequency)")
              .font(.system(size: 9).monospacedDigit())
              .foregroundStyle(.secondary)
            PdaProgressBar(
              fraction: Double(company.bonusProgress) / Double(company.bonusFrequency), color: .secondary, height: 3)
          }
        } else {
          Color.clear.frame(height: 1)
        }
      }
      .frame(width: 24)
    }
  }

  private var modeButton: some View {
    let day = entry.stocksDayMode
    return Button(intent: PdaStocksModeIntent()) {
      HStack(spacing: 3) {
        Text(verbatim: "Total")
          .fontWeight(day ? .regular : .bold)
          .foregroundStyle(day ? Color.secondary : Color.primary)
        Text(verbatim: "/").foregroundStyle(.secondary)
        Text(verbatim: "24h")
          .fontWeight(day ? .bold : .regular)
          .foregroundStyle(day ? Color.primary : Color.secondary)
      }
      .font(.system(size: 10))
      .padding(.horizontal, 6)
      .padding(.vertical, 2)
      .background(Capsule().fill(Color.secondary.opacity(0.15)))
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .frame(maxWidth: .infinity, alignment: .trailing)
  }

  private func profit(_ value: Int, size: CGFloat, percent: Double? = nil) -> some View {
    Text(verbatim: (value < 0 ? "-" : "+") + compactMoney(abs(value)) + (percent.map { String(format: "  %+.1f%%", $0) } ?? ""))
      .font(.system(size: size, weight: .semibold).monospacedDigit())
      .foregroundStyle(value < 0 ? Color.red : PdaColors.green)
      .lineLimit(1)
      .minimumScaleFactor(0.8)
  }
}

struct PdaStocksModeIntent: AppIntent {
  static let title: LocalizedStringResource = "Switch stocks profit"
  static let isDiscoverable = false

  func perform() async throws -> some IntentResult {
    let prefs = UserDefaults(suiteName: pdaAppGroup)
    prefs?.set(prefs?.bool(forKey: "stocks_day_mode") != true, forKey: "stocks_day_mode")
    WidgetCenter.shared.reloadTimelines(ofKind: pdaStocksKind)
    return .result()
  }
}

struct PdaStocksWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: pdaStocksKind, provider: PdaStaticProvider(preview: { .stocksPreview })) { entry in
      PdaStocksView(entry: entry)
        .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Stocks")
    .description("Portfolio value, profit and bonuses.")
    .supportedFamilies([.systemSmall, .systemMedium])
    .pdaPush()
  }
}
