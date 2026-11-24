import SwiftUI
import WidgetKit

struct PdaListView: View {
  @Environment(\.widgetFamily) private var family
  var entry: PdaSnapshotEntry<Void>
  var kind: PdaListKind

  var body: some View {
    if let snapshot = entry.snapshot {
      let large = family == .systemLarge
      let items = kind.items(in: snapshot)
      let unread = items?.filter(\.unread).count ?? 0

      VStack(alignment: .leading, spacing: large ? 8 : 5) {
        HStack(spacing: 6) {
          Text(kind.title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.secondary)
          if unread > 0 {
            Text(verbatim: "\(unread)")
              .font(.system(size: 11, weight: .bold).monospacedDigit())
              .foregroundStyle(PdaColors.green)
          }
          Spacer(minLength: 0)
          PdaFooter(entry: entry)
          Link(destination: pdaLink(kind.action)) {
            Image(systemName: "arrow.up.right.square")
              .font(.system(size: 15, weight: .semibold))
              .foregroundStyle(.secondary)
              .padding(.leading, 8)
          }
        }

        if kind == .logs, snapshot.logsDeniedAt != nil {
          notice("Full access key needed")
        } else if let items {
          if items.isEmpty {
            notice("No \(kind.rawValue)")
          } else {
            ForEach(items.prefix(large ? 8 : 5)) { row($0, lines: large ? 2 : 1) }
            Spacer(minLength: 0)
          }
        } else {
          notice("Loading...")
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .widgetURL(pdaLink(kind.action))
    } else {
      PdaMessageView(message: entry.error ?? "Loading...", isError: entry.error != nil)
    }
  }

  private func row(_ item: PdaListItem, lines: Int) -> some View {
    Link(destination: pdaLink(kind.action(for: item))) {
      rowContent(item, lines: lines)
    }
  }

  private func rowContent(_ item: PdaListItem, lines: Int) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      Text(compactAge(of: item.time, at: entry.date))
        .font(.system(size: 11).monospacedDigit())
        .foregroundStyle(.secondary)
        .frame(width: 26, alignment: .leading)
      Circle()
        .fill(item.unread ? PdaColors.green : .clear)
        .frame(width: 6, height: 6)
      Group {
        if item.sender.isEmpty {
          Text(item.text)
        } else {
          Text(item.sender).fontWeight(.semibold) + Text(verbatim: "  ") + Text(item.text)
        }
      }
      .font(.system(size: 12, weight: item.unread ? .semibold : .regular))
      .lineLimit(lines)
      .privacySensitive()
      Spacer(minLength: 0)
    }
  }

  private func notice(_ text: String) -> some View {
    Text(text)
      .font(.system(size: 12))
      .foregroundStyle(.secondary)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

struct PdaEventsWidget: Widget {
  var body: some WidgetConfiguration {
    listConfiguration(.events, description: "Your latest events.")
  }
}

struct PdaMessagesWidget: Widget {
  var body: some WidgetConfiguration {
    listConfiguration(.messages, description: "Your latest messages.")
  }
}

struct PdaLogsWidget: Widget {
  var body: some WidgetConfiguration {
    listConfiguration(.logs, description: "Your latest log entries.")
  }
}

private func listConfiguration(_ kind: PdaListKind, description: String) -> some WidgetConfiguration {
  StaticConfiguration(kind: kind.widgetKind, provider: PdaStaticProvider()) { entry in
    PdaListView(entry: entry, kind: kind)
      .containerBackground(.fill.tertiary, for: .widget)
  }
  .configurationDisplayName(kind.title)
  .description(description)
  .supportedFamilies([.systemMedium, .systemLarge])
  .pdaPush()
}
