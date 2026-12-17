import SwiftUI
import WidgetKit

@main
struct RankedWarWidgetBundle: WidgetBundle {
  var body: some Widget {
    RankedWarWidget()
    PdaBarsWidget()
    PdaCooldownsWidget()
    PdaCooldownSingleWidget()
    PdaBarSingleWidget()
    PdaTravelWidget()
    PdaChainWidget()
    PdaStatusesWidget()
    PdaEventsWidget()
    PdaMessagesWidget()
    PdaLogsWidget()
    PdaStocksWidget()
    PdaRestocksWidget()
    if #available(iOS 18.0, *) {
      PdaShortcutControl()
    }
  }
}
