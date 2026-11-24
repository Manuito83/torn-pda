import SwiftUI
import WidgetKit

struct PdaCooldownsView: View {
  @Environment(\.widgetFamily) private var family
  var entry: PdaSnapshotEntry<Void>

  var body: some View {
    if let snapshot = entry.snapshot {
      switch family {
      case .systemMedium:
        HStack(spacing: 0) {
          ForEach(PdaCooldown.allCases, id: \.self) { cooldown in
            if cooldown != .drug {
              Divider()
            }
            Link(destination: pdaLink("\(cooldown.rawValue):clicked")) {
              VStack(spacing: 10) {
                PdaIcon(name: snapshot.cooldownIcon(cooldown), size: 36)
                PdaCooldownTime(end: snapshot.cooldownEnd(cooldown), entry: entry, size: 15)
              }
              .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
          }
        }
        .overlay(alignment: .topTrailing) { PdaFooter(entry: entry) }
      case .accessoryRectangular:
        VStack(alignment: .leading, spacing: 1) {
          ForEach(PdaCooldown.allCases, id: \.self) { cooldown in
            HStack(spacing: 5) {
              PdaIcon(name: snapshot.cooldownIcon(cooldown), size: 14)
              PdaCooldownTime(end: snapshot.cooldownEnd(cooldown), entry: entry, size: 12, showsSymbol: false)
              Spacer(minLength: 0)
            }
          }
        }
        .widgetURL(pdaLink("open:app"))
      default:
        VStack(alignment: .leading, spacing: 0) {
          ForEach(PdaCooldown.allCases, id: \.self) { cooldown in
            HStack(spacing: 8) {
              PdaIcon(name: snapshot.cooldownIcon(cooldown), size: 28)
              PdaCooldownTime(end: snapshot.cooldownEnd(cooldown), entry: entry, size: 15)
              Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity)
          }
        }
        .widgetURL(pdaLink("open:app"))
      }
    } else {
      PdaMessageView(message: entry.error ?? "Loading...", isError: entry.error != nil)
    }
  }
}

struct PdaCooldownsWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "HomeWidgetCooldowns", provider: PdaStaticProvider()) { entry in
      PdaCooldownsView(entry: entry)
        .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Cooldowns")
    .description("Drug, medical and booster.")
    .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    .pdaPush()
  }
}
