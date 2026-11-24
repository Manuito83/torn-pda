import AppIntents
import SwiftUI
import WidgetKit

struct PdaCooldownIntent: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Cooldown"
  static let description = IntentDescription("Drug, medical or booster.")

  @Parameter(title: "Cooldown", default: .drug)
  var cooldown: PdaCooldown
}

struct PdaCooldownSingleView: View {
  @Environment(\.widgetFamily) private var family
  var entry: PdaSnapshotEntry<PdaCooldownIntent>

  var body: some View {
    if let snapshot = entry.snapshot {
      let cooldown = entry.configuration.cooldown
      let end = snapshot.cooldownEnd(cooldown)

      if family == .accessoryCircular {
        ZStack {
          AccessoryWidgetBackground()
          VStack(spacing: 2) {
            PdaIcon(name: snapshot.cooldownIcon(cooldown), size: 24)
            PdaCooldownTime(end: end, entry: entry, size: 11, showsSymbol: false)
          }
        }
        .widgetURL(pdaLink("\(cooldown.rawValue):clicked"))
      } else {
        VStack(spacing: 12) {
          PdaIcon(name: snapshot.cooldownIcon(cooldown), size: 58)
          PdaCooldownTime(end: end, entry: entry, size: 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) { PdaFooter(entry: entry, showsTime: false) }
        .widgetURL(pdaLink("\(cooldown.rawValue):clicked"))
      }
    } else {
      PdaMessageView(message: entry.error ?? "Loading...", isError: entry.error != nil)
    }
  }
}

struct PdaCooldownSingleWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: "HomeWidgetCooldownSingle", intent: PdaCooldownIntent.self,
      provider: PdaIntentProvider<PdaCooldownIntent>()
    ) { entry in
      PdaCooldownSingleView(entry: entry)
        .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Cooldown")
    .description("Drug, medical or booster.")
    .supportedFamilies([.systemSmall, .accessoryCircular])
    .pdaPush()
  }
}
