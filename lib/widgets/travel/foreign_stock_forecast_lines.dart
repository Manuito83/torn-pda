import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/providers/foreign_stock_forecast_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/utils/time_formatter.dart';
import 'package:torn_pda/utils/travel/profit_formatter.dart';

class ForeignStockForecastLines extends StatefulWidget {
  const ForeignStockForecastLines({
    required this.stockForecast,
    required this.forecast,
    required this.codeName,
    required this.quantity,
    required this.quantityAt,
    required this.arrivalTime,
    required this.alternatives,
    super.key,
  });

  final ForeignStockForecastController stockForecast;
  final ItemForecast forecast;
  final String codeName;
  final int quantity;
  final int quantityAt;
  final DateTime arrivalTime;
  final List<StockAlternative> alternatives;

  @override
  State<ForeignStockForecastLines> createState() => _ForeignStockForecastLinesState();
}

class _ForeignStockForecastLinesState extends State<ForeignStockForecastLines> {
  bool _infoOpen = false;

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.read<ThemeProvider>();
    final forecast = widget.forecast;
    final settings = context.read<SettingsProvider>();
    TimeFormatter formatter(DateTime time) => TimeFormatter(
      inputTime: time,
      timeFormatSetting: settings.currentTimeFormat,
      timeZoneSetting: settings.currentTimeZone,
    );
    String withDay(DateTime time) =>
        formatter(time).formatHourWithDaysElapsed(includeToday: true, includeYesterday: true);

    final restock = forecast.restock;
    final confidence = restock.confidence;
    final confidenceColor = themeProvider.getTextColor(
      confidence < 33
          ? Colors.red
          : confidence < 66
          ? Colors.orangeAccent
          : Colors.green,
    );

    String? restockText;
    Color? restockColor = themeProvider.getTextColor(Colors.orangeAccent);
    var showReliability = false;
    final wideWindow = wideRestockWindow(restock, DateTime.now());
    switch (restock.state) {
      case RestockState.unknown:
        restockText = "Restock: unknown";
        restockColor = null;
      case RestockState.inStock:
        showReliability = true;
      case RestockState.expected:
        final at = restock.at!;
        if (at.isAfter(DateTime.now())) {
          restockText = wideWindow != null
              ? "Next restock ${withDay(wideWindow.from)} to ${withDay(wideWindow.to)} ($confidence%)"
              : "Next restock ~${withDay(at)} (±${marginText(restock.margin)}, $confidence%)";
          restockColor = confidenceColor;
        } else {
          restockText = "Restock overdue (due ${withDay(at)})";
          showReliability = true;
        }
      case RestockState.notSeen:
        final lastEmpty = DateTime.fromMillisecondsSinceEpoch(forecast.history.lastEmpty * 1000);
        final since = DateTime.now().difference(lastEmpty) > const Duration(days: 1)
            ? formatter(lastEmpty).formatHourAndDayMonth
            : withDay(lastEmpty);
        restockText = "Restock not seen since $since";
    }

    final amount = arrivalAmountText(forecast.arrival);
    final arrivalText = amount == null
        ? null
        : "$amount on arrival if you leave now (${formatter(widget.arrivalTime).formatHour})";

    final restockLines = [
      if (restockText != null) Text(restockText, style: TextStyle(fontSize: 12, color: restockColor)),
      if (showReliability)
        Text.rich(
          TextSpan(
            text: "Reliability: ",
            children: [
              TextSpan(
                text: "$confidence%",
                style: TextStyle(color: confidenceColor),
              ),
            ],
          ),
          style: const TextStyle(fontSize: 12),
        ),
    ];

    final history = forecast.history;
    final restockAverage = averageSeconds(history.restockElapsed);
    final selloutAverage = averageSeconds(history.selloutElapsed);
    final perSecond = forecast.perSecond ?? 0;
    final perHour = (perSecond * 3600).floor();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: restockLines),
            ),
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => setState(() => _infoOpen = !_infoOpen),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  Icons.info_outline,
                  size: 16,
                  color: _infoOpen ? Colors.orange[800] : themeProvider.mainText.withAlpha(150),
                ),
              ),
            ),
          ],
        ),
        if (_infoOpen)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.withAlpha(120)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Average restock time: "
                  "${restockAverage > 0 ? durationText(Duration(seconds: restockAverage)) : "unknown"}",
                  style: const TextStyle(fontSize: 12),
                ),
                if (selloutAverage > 0)
                  Text(
                    "Average time to sell out: ${durationText(Duration(seconds: selloutAverage))}",
                    style: const TextStyle(fontSize: 12),
                  ),
                Text(
                  perHour > 0 && perSecond < 86400 ? "Depletion rate: $perHour/hour" : "Depletion rate: unknown",
                  style: const TextStyle(fontSize: 12),
                ),
                if (wideWindow != null)
                  Text(
                    "No departure time: restock varies ±${marginText(restock.margin)}",
                    style: const TextStyle(fontSize: 12),
                  ),
              ],
            ),
          ),
        if (arrivalText != null) Text(arrivalText, style: const TextStyle(fontSize: 12)),
        ?_alternativeLine(themeProvider),
      ],
    );
  }

  Widget? _alternativeLine(ThemeProvider themeProvider) {
    final search = widget.stockForecast.alternative(
      widget.codeName,
      quantity: widget.quantity,
      quantityAt: widget.quantityAt,
      arrival: widget.arrivalTime,
      options: widget.alternatives,
    );
    if (search == null) return null;
    final best = search.best;
    if (search.loading) {
      return const Row(
        children: [
          Text("Alt: ", style: TextStyle(fontSize: 12)),
          SizedBox.square(dimension: 10, child: CircularProgressIndicator(strokeWidth: 1.5)),
        ],
      );
    }
    if (best != null) {
      final amount = arrivalAmountText(search.forecast!.arrival);
      return Text(
        "Alt: ${best.name}, $amount on arrival, +\$${formatProfit(inputInt: best.profit)}",
        style: TextStyle(fontSize: 12, color: themeProvider.getTextColor(Colors.green)),
      );
    }
    if (search.failed) {
      return Text("Alt: server error", style: TextStyle(fontSize: 12, color: themeProvider.getTextColor(Colors.red)));
    }
    return null;
  }
}
