import SwiftUI
import WidgetKit

struct PdaTravelView: View {
  @Environment(\.widgetFamily) private var family
  var entry: PdaSnapshotEntry<Void>

  var body: some View {
    if let snapshot = entry.snapshot {
      let destination = snapshot.travelDestination.isEmpty ? "Torn" : snapshot.travelDestination
      let flag = PdaIcon(name: "ball_\(countryAsset(destination))", size: family == .systemMedium ? 58 : 34)
      let place = Text(shortCountry(destination))
        .font(.system(size: family == .systemMedium ? 20 : 17, weight: .bold))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
      let status = snapshot.status(at: entry.date)

      Group {
        if status.kind == .traveling, let arrival = snapshot.travelArrival {
          let flight = VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
              PdaIcon(name: destination == "Torn" ? "plane_left" : "plane_right", size: 16)
              place
            }
            PdaTimerText(
              until: arrival, date: entry.date, size: family == .systemMedium ? 26 : 22, weight: .semibold,
              color: PdaColors.life)
            if let departure = snapshot.travelDeparture, departure < arrival {
              ProgressView(timerInterval: departure...arrival, countsDown: false) {
                EmptyView()
              } currentValueLabel: {
                EmptyView()
              }
              .tint(PdaColors.life)
            }
            Text("ETA \(clockTime(arrival, entry: entry))")
              .font(.system(size: 12))
              .foregroundStyle(.secondary)
              .lineLimit(1)
          }

          if family == .systemMedium {
            HStack(spacing: 16) {
              flag
              flight
            }
            .frame(maxWidth: .infinity, alignment: .leading)
          } else {
            VStack(alignment: .leading, spacing: 0) {
              flag
              Spacer(minLength: 4)
              flight
            }
            .frame(maxWidth: .infinity, alignment: .leading)
          }
        } else {
          let caption = Group {
            if status.kind == .abroad {
              Text("Visiting")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
            } else {
              PdaStatusLine(snapshot: snapshot, date: entry.date, size: 13)
            }
          }

          if family == .systemMedium {
            HStack(spacing: 16) {
              flag
              VStack(alignment: .leading, spacing: 4) {
                place
                caption
              }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
          } else {
            VStack(alignment: .leading, spacing: 4) {
              flag
              Spacer(minLength: 0)
              place
              caption
            }
            .frame(maxWidth: .infinity, alignment: .leading)
          }
        }
      }
      .overlay(alignment: .topTrailing) { PdaFooter(entry: entry, showsTime: family == .systemMedium) }
      .widgetURL(pdaLink("blue:status:clicked"))
    } else {
      PdaMessageView(message: entry.error ?? "Loading...", isError: entry.error != nil)
    }
  }
}

struct PdaTravelWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "HomeWidgetTravel", provider: PdaStaticProvider(preview: { .travelPreview })) { entry in
      PdaTravelView(entry: entry)
        .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Travel")
    .description("Destination, countdown and arrival time.")
    .supportedFamilies([.systemSmall, .systemMedium])
    .pdaPush()
  }
}
