import AppIntents
import SwiftUI
import WidgetKit

struct PdaListView: View {
  @Environment(\.widgetFamily) private var family
  var entry: PdaSnapshotEntry<Void>
  var kind: PdaListKind

  var body: some View {
    if let snapshot = entry.snapshot {
      let large = family == .systemLarge
      let pageSize = large ? 12 : 5
      let items = kind.items(in: snapshot)
      let list = kind == .logs && snapshot.logsDeniedAt != nil ? nil : items
      let unread = list?.filter(\.unread).count ?? 0
      let pageCount = list.map { max(1, ($0.count + pageSize - 1) / pageSize) } ?? 1
      let page = pageCount > 1 ? ((entry.listPages[kind] ?? 0) % pageCount + pageCount) % pageCount : 0

      VStack(alignment: .leading, spacing: large ? 6 : 3) {
        HStack(spacing: 6) {
          Text(kind.title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.secondary)
            .lineLimit(1)
          if unread > 0 {
            Text(verbatim: "\(unread)")
              .font(.system(size: 11, weight: .bold).monospacedDigit())
              .foregroundStyle(PdaColors.green)
          }
          Spacer(minLength: 0)
          PdaFooter(entry: entry)
          if pageCount > 1 {
            Button(intent: PdaListPageIntent(kind: kind, pageCount: pageCount)) {
              HStack(spacing: 2) {
                Text(verbatim: "\(page + 1)/\(pageCount)")
                  .font(.system(size: 10, weight: .semibold).monospacedDigit())
                  .lineLimit(1)
                Image(systemName: "chevron.right")
                  .font(.system(size: 9, weight: .semibold))
              }
              .foregroundStyle(.secondary)
              .padding(.horizontal, 6)
              .padding(.vertical, 3)
              .background(Capsule().fill(Color.secondary.opacity(0.15)))
              .contentShape(Capsule())
            }
            .buttonStyle(.plain)
          }
          Link(destination: pdaLink(kind.action)) {
            Image(systemName: "arrow.up.right.square")
              .font(.system(size: 15, weight: .semibold))
              .foregroundStyle(.secondary)
              .padding(.leading, pageCount > 1 ? 4 : 8)
          }
        }

        if kind == .logs, snapshot.logsDeniedAt != nil {
          notice("Full access key needed")
        } else if let list {
          if list.isEmpty {
            notice("No \(kind.rawValue)")
          } else {
            let start = page * pageSize
            ForEach(list[start..<min(start + pageSize, list.count)]) { row($0) }
            Spacer(minLength: 0)
          }
        } else {
          notice("Loading...")
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .widgetURL(pdaLink(kind.action))
    } else {
      PdaMessageView(entry: entry)
    }
  }

  private func row(_ item: PdaListItem) -> some View {
    Link(destination: pdaLink(kind.action(for: item))) {
      rowContent(item)
    }
  }

  private func rowContent(_ item: PdaListItem) -> some View {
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
      .lineLimit(1)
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

struct PdaListPageIntent: AppIntent {
  static let title: LocalizedStringResource = "Next list page"
  static let isDiscoverable = false

  @Parameter(title: "List") var list: String
  @Parameter(title: "Pages") var pageCount: Int

  init() {
    list = ""
    pageCount = 1
  }

  init(kind: PdaListKind, pageCount: Int) {
    list = kind.rawValue
    self.pageCount = pageCount
  }

  func perform() async throws -> some IntentResult {
    guard let kind = PdaListKind(rawValue: list) else { return .result() }
    pdaReloadLocally(kind.widgetKind) { prefs in
      let next = (prefs.integer(forKey: kind.pageKey) + 1) % max(1, pageCount)
      prefs.set(next, forKey: kind.pageKey)
    }
    return .result()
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
  StaticConfiguration(kind: kind.widgetKind, provider: PdaStaticProvider(kind: kind.widgetKind)) { entry in
    PdaListView(entry: entry, kind: kind)
      .containerBackground(.fill.tertiary, for: .widget)
  }
  .configurationDisplayName(kind.title)
  .description(description)
  .supportedFamilies([.systemMedium, .systemLarge])
  .pdaPush()
}
