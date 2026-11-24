import SwiftUI
import WidgetKit

struct PdaStatusesView: View {
  @Environment(\.widgetFamily) private var family
  var entry: PdaSnapshotEntry<Void>

  var body: some View {
    if let snapshot = entry.snapshot {
      let columns = family == .systemMedium ? 6 : 3
      let ids = (snapshot.statusIcons ?? []).filter { pdaStatusIcons[$0] != nil && !entry.hiddenStatusIcons.contains($0) }
      let icons = Array(ids.prefix(columns * 3))
      let rows = stride(from: 0, to: icons.count, by: columns).map { Array(icons[$0..<min($0 + columns, icons.count)]) }

      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text("Statuses")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.secondary)
          Spacer(minLength: 0)
          PdaFooter(entry: entry, showsTime: family == .systemMedium)
        }
        if icons.isEmpty {
          Text("No status icons")
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
          ForEach(rows, id: \.self) { row in
            HStack(spacing: 0) {
              ForEach(row, id: \.self) { id in
                if let icon = pdaStatusIcons[id] { cell(icon, snapshot: snapshot) }
              }
              ForEach(row.count..<columns, id: \.self) { _ in Color.clear.frame(height: 1).frame(maxWidth: .infinity) }
            }
          }
          Spacer(minLength: 0)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .widgetURL(pdaLink("open:app"))
    } else {
      PdaMessageView(message: entry.error ?? "Loading...", isError: entry.error != nil)
    }
  }

  @ViewBuilder
  private func cell(_ icon: PdaStatusIcon, snapshot: PdaSnapshot) -> some View {
    let content = VStack(spacing: 2) {
      PdaIcon(name: icon.asset, size: 26)
      Text(compactDuration(from: entry.date, to: icon.end.flatMap { snapshot[keyPath: $0] }) ?? " ")
        .font(.system(size: 10, weight: .medium).monospacedDigit())
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
    .frame(maxWidth: .infinity)

    if let action = icon.action {
      Link(destination: pdaLink(action)) { content }
    } else {
      content
    }
  }
}

struct PdaStatusesWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "HomeWidgetStatuses", provider: PdaStaticProvider()) { entry in
      PdaStatusesView(entry: entry)
        .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Statuses")
    .description("Your active status icons.")
    .supportedFamilies([.systemSmall, .systemMedium])
    .pdaPush()
  }
}
