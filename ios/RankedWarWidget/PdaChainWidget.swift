import SwiftUI
import WidgetKit

struct PdaChainView: View {
  @Environment(\.widgetFamily) private var family
  var entry: PdaSnapshotEntry<Void>

  var body: some View {
    if let snapshot = entry.snapshot {
      let current = snapshot.chainCurrent
      let fraction = Double(current) / Double(max(snapshot.chainTier, 1))
      let timeout = snapshot.chainTimeoutAt.flatMap { $0 > entry.date && current > 0 ? $0 : nil }
      let cooldown = snapshot.chainCooldownEnd.flatMap { $0 > entry.date ? $0 : nil }
      let timerColor = timeout.map { $0.timeIntervalSince(entry.date) < 60 } == true ? PdaColors.nerve : Color.primary

      switch family {
      case .accessoryCircular:
        Gauge(value: min(fraction, 1)) {
          Image(systemName: "link")
        } currentValueLabel: {
          Text(verbatim: "\(current)").monospacedDigit()
        }
        .gaugeStyle(.accessoryCircular)
        .widgetURL(pdaLink("chain:box:clicked"))
      case .accessoryRectangular:
        VStack(alignment: .leading, spacing: 2) {
          HStack(spacing: 4) {
            Image(systemName: "link").font(.system(size: 11))
            Text(verbatim: "\(current)").font(.system(size: 14, weight: .bold).monospacedDigit())
            Spacer(minLength: 0)
            if let cooldown {
              PdaTimerText(until: cooldown, date: entry.date, size: 12, color: .primary)
            } else if let timeout {
              PdaTimerText(until: timeout, date: entry.date, size: 12, weight: .semibold, color: .primary)
            }
          }
          Gauge(value: min(fraction, 1)) {
            EmptyView()
          }
          .gaugeStyle(.accessoryLinearCapacity)
          Text(verbatim: cooldown != nil ? "Cooldown" : snapshot.chainTier > current ? "Next \(snapshot.chainTier)" : "")
            .font(.system(size: 11))
            .lineLimit(1)
        }
        .widgetURL(pdaLink("chain:box:clicked"))
      default:
        VStack(alignment: .leading, spacing: 6) {
          HStack(spacing: 6) {
            PdaIcon(name: "chain_mini", size: 16, template: true)
              .foregroundStyle(PdaColors.chain)
            Text("Chain")
              .font(.system(size: 13, weight: .semibold))
              .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            PdaFooter(entry: entry, showsTime: false)
          }
          Spacer(minLength: 0)
          Text(verbatim: "\(current)")
            .font(.system(size: 30, weight: .bold).monospacedDigit())
            .lineLimit(1)
            .minimumScaleFactor(0.5)
          PdaProgressBar(fraction: min(fraction, 1), color: PdaColors.chain, height: 8)
          HStack(spacing: 4) {
            if let cooldown {
              Text("Cooldown").font(.system(size: 12)).foregroundStyle(.secondary)
              Spacer(minLength: 0)
              PdaTimerText(until: cooldown, date: entry.date, size: 12, weight: .semibold, color: .primary)
            } else {
              if snapshot.chainTier > current {
                Text(verbatim: "Next \(snapshot.chainTier)")
                  .font(.system(size: 12))
                  .foregroundStyle(.secondary)
                  .lineLimit(1)
                  .minimumScaleFactor(0.7)
              }
              Spacer(minLength: 0)
              if let timeout {
                PdaTimerText(until: timeout, date: entry.date, size: 13, weight: .semibold, color: timerColor)
              }
            }
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(pdaLink("chain:box:clicked"))
      }
    } else {
      PdaMessageView(message: entry.error ?? "Loading...", isError: entry.error != nil)
    }
  }
}

struct PdaChainWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "HomeWidgetChain", provider: PdaStaticProvider(preview: { .chainPreview })) { entry in
      PdaChainView(entry: entry)
        .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Chain")
    .description("Hits, timeout and next bonus.")
    .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular])
    .pdaPush()
  }
}
