import AppIntents
import SwiftUI
import WidgetKit

struct PdaBarIntent: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Bar"
  static let description = IntentDescription("Energy, nerve, happy or life.")

  @Parameter(title: "Bar", default: .energy)
  var bar: PdaLockBar
}

struct PdaBarSingleView: View {
  @Environment(\.widgetFamily) private var family
  var entry: PdaSnapshotEntry<PdaBarIntent>

  var body: some View {
    if let snapshot = entry.snapshot {
      let style = snapshot.style(for: entry.configuration.bar)

      if family == .accessoryCircular {
        PdaLockCircularView(style: style, date: entry.date)
      } else {
        let fullAt = style.bar.value(at: entry.date) < style.bar.maximum ? style.bar.fullAt : nil

        VStack(alignment: .leading, spacing: 6) {
          HStack(spacing: 6) {
            PdaIcon(name: style.icon, size: 18)
            Text(entry.configuration.bar.rawValue.capitalized)
              .font(.system(size: 13, weight: .semibold))
              .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            PdaFooter(entry: entry, showsTime: false)
          }
          Spacer(minLength: 0)
          Text(verbatim: style.label(at: entry.date))
            .font(.system(size: 28, weight: .bold).monospacedDigit())
            .lineLimit(1)
            .minimumScaleFactor(0.5)
          PdaProgressBar(fraction: style.bar.fraction(at: entry.date), color: style.color, height: 8)
          Text(fullAt.map { "Full \(clockTime($0, entry: entry))" } ?? "Full")
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(pdaLink(style.action))
      }
    } else {
      PdaMessageView(message: entry.error ?? "Loading...", isError: entry.error != nil)
    }
  }
}

struct PdaBarSingleWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: "HomeWidgetBarSingle", intent: PdaBarIntent.self, provider: PdaIntentProvider<PdaBarIntent>()
    ) { entry in
      PdaBarSingleView(entry: entry)
        .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Bar")
    .description("Energy, nerve, happy or life.")
    .supportedFamilies([.systemSmall, .accessoryCircular])
    .pdaPush()
  }
}
