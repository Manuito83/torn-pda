import SwiftUI
import WidgetKit

struct PdaRestocksView: View {
  @Environment(\.widgetFamily) private var family
  var entry: PdaSnapshotEntry<Void>

  var body: some View {
    if let snapshot = entry.snapshot {
      let large = family == .systemLarge
      VStack(alignment: .leading, spacing: large ? 7 : 5) {
        HStack(spacing: 6) {
          Text("Restocks")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.secondary)
          Spacer(minLength: 0)
          if let oldest = snapshot.restocks?.map(\.updated).min() {
            Text(verbatim: (snapshot.restocksSource ?? "Updated") + " " + clockTime(oldest, entry: entry))
              .font(.system(size: 10).monospacedDigit())
              .foregroundStyle(.secondary)
              .lineLimit(1)
          }
          PdaFooter(entry: entry, showsTime: false)
          Link(destination: pdaLink("restocks:clicked")) {
            Image(systemName: "arrow.up.right.square")
              .font(.system(size: 15, weight: .semibold))
              .foregroundStyle(.secondary)
              .padding(.leading, 8)
          }
        }

        if let restocks = snapshot.restocks {
          if restocks.isEmpty {
            notice("No items with restock alerts")
          } else {
            ForEach(restocks.prefix(large ? 12 : 5)) { row($0) }
            Spacer(minLength: 0)
          }
        } else {
          notice(snapshot.restocksFailed == true || entry.error != nil ? "Could not load stocks" : "Loading...")
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .widgetURL(pdaLink("restocks:clicked"))
    } else {
      PdaMessageView(message: entry.error ?? "Loading...", isError: entry.error != nil)
    }
  }

  private func row(_ restock: PdaRestock) -> some View {
    let country = restock.country.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
    return Link(destination: pdaLink("restocks:clicked:" + country)) {
      rowContent(restock)
    }
  }

  private func rowContent(_ restock: PdaRestock) -> some View {
    let stale = entry.date >= restock.staleAt
    return HStack(spacing: 8) {
      Image("ball_" + countryAsset(restock.country))
        .resizable()
        .frame(width: 14, height: 14)
        .opacity(stale ? 0.45 : 1)
      Text(verbatim: restock.name)
        .font(.system(size: 12))
        .foregroundStyle(stale ? Color.secondary : Color.primary)
        .lineLimit(1)
      Spacer(minLength: 0)
      if restock.quantity == 0, let time = restockTime(restock) {
        Text(verbatim: time.text)
          .font(.system(size: 11).monospacedDigit())
          .foregroundStyle(stale ? Color.secondary : time.color)
          .lineLimit(1)
          .layoutPriority(1)
      }
      Text(
        verbatim: restock.quantity > 0
          ? restock.quantity.formatted(.number.locale(Locale(identifier: "en_US"))) : "Empty"
      )
      .font(.system(size: 12, weight: .semibold).monospacedDigit())
      .foregroundStyle(stale ? Color.secondary : restock.quantity > 0 ? Color.primary : Color.red)
      .lineLimit(1)
    }
  }

  // Foreign Stock card wording
  private func restockTime(_ restock: PdaRestock) -> (text: String, color: Color)? {
    guard let at = restock.restockAt, let spread = restock.restockSpread, let reliability = restock.reliability else {
      return nil
    }
    if at <= entry.date {
      return ("Overdue (due \(clockTime(at, entry: entry)))", .orange)
    }
    let color: Color = reliability < 33 ? .red : reliability < 66 ? .orange : .green
    if let start = restock.restockFrom {
      let from = start > entry.date ? clockTime(start, entry: entry) : "Now"
      return ("\(from) to \(clockTime(at + TimeInterval(spread), entry: entry)) (\(reliability)%)", color)
    }
    let minutes = Int((Double(spread) / 60).rounded())
    return ("~\(clockTime(at, entry: entry)) (±\(minutes)m, \(reliability)%)", color)
  }

  private func notice(_ text: String) -> some View {
    Text(text)
      .font(.system(size: 12))
      .foregroundStyle(.secondary)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

struct PdaRestocksWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: pdaRestocksKind, provider: PdaStaticProvider(preview: { .restocksPreview }, watchesRestocks: true)) { entry in
      PdaRestocksView(entry: entry)
        .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Foreign restocks")
    .description("Stock of your items with restock alerts.")
    .supportedFamilies([.systemMedium, .systemLarge])
    .pdaPush()
  }
}
