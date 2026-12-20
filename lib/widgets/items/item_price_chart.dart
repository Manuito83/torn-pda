import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/items/item_price_history.dart';
import 'package:torn_pda/providers/item_price_history_controller.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/utils/number_formatter.dart';

class ItemPriceChart extends StatefulWidget {
  final int itemId;
  final ThemeProvider themeProvider;

  const ItemPriceChart({required this.itemId, required this.themeProvider, super.key});

  @override
  State<ItemPriceChart> createState() => _ItemPriceChartState();
}

class _ItemPriceChartState extends State<ItemPriceChart> {
  late Future<List<ItemPricePoint>?> _history;
  List<ItemPricePoint>? _cached;
  ItemHistoryRange _range = ItemHistoryRange.quarter;

  final _priceFormat = NumberFormat("#,##0", "en_US");

  @override
  void initState() {
    super.initState();
    final controller = Get.find<ItemPriceHistoryController>();
    _cached = controller.cached(widget.itemId);
    _history = controller.history(widget.itemId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ItemPricePoint>?>(
      future: _history,
      initialData: _cached,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done && snapshot.data == null) {
          return const Padding(
            padding: EdgeInsets.all(8),
            child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        final points = snapshot.data;
        if (points == null) {
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text("Price history unavailable", style: TextStyle(fontSize: 10, color: Colors.orange[800])),
          );
        }
        if (points.length < 2) return const SizedBox.shrink();
        return _chartSection(points);
      },
    );
  }

  Widget _chartSection(List<ItemPricePoint> points) {
    final visible = pointsInRange(points, _range);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final range in ItemHistoryRange.values)
                GestureDetector(
                  onTap: () => setState(() => _range = range),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Text(
                      range.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: range == _range ? FontWeight.bold : FontWeight.normal,
                        color: range == _range ? Colors.blue : widget.themeProvider.mainText,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          _changeLine(points),
          const SizedBox(height: 8),
          SizedBox(height: 160, child: LineChart(_chartData(visible))),
        ],
      ),
    );
  }

  Widget _changeLine(List<ItemPricePoint> points) {
    final week = priceChangePercent(points, 7);
    final month = priceChangePercent(points, 30);
    if (week == null && month == null) return const SizedBox.shrink();

    TextSpan change(String label, double value) {
      final color = value >= 0 ? Colors.green : Colors.red;
      return TextSpan(
        text: "$label: ",
        children: [
          TextSpan(
            text: "${value >= 0 ? "+" : ""}${value.toStringAsFixed(1)}%",
            style: TextStyle(color: widget.themeProvider.getTextColor(color)),
          ),
        ],
      );
    }

    return Text.rich(
      TextSpan(
        style: TextStyle(fontSize: 10, color: widget.themeProvider.mainText),
        children: [
          if (week != null) change("7d", week),
          if (week != null && month != null) const TextSpan(text: " - "),
          if (month != null) change("30d", month),
        ],
      ),
    );
  }

  LineChartData _chartData(List<ItemPricePoint> points) {
    final first = points.first.date;
    double dayOf(DateTime date) => date.difference(first).inHours / 24;

    final spots = [for (final p in points) FlSpot(dayOf(p.date), p.price.toDouble())];
    final minPrice = points.map((p) => p.price).reduce(min).toDouble();
    final maxPrice = points.map((p) => p.price).reduce(max).toDouble();
    final margin = max((maxPrice - minPrice) * 0.1, maxPrice * 0.01);
    final maxX = max(spots.last.x, 1.0);
    final dateFormat = maxX > 400 ? DateFormat("MMM yy") : DateFormat("d MMM");
    final axisColor = widget.themeProvider.currentTheme == AppTheme.dark ? Colors.blueGrey : const Color(0xff67727d);

    return LineChartData(
      minX: 0,
      maxX: maxX,
      minY: max(0, minPrice - margin),
      maxY: maxPrice + margin,
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipColor: (_) => Colors.blueGrey,
          getTooltipItems: (touched) => [
            for (final spot in touched)
              LineTooltipItem(
                "\$${_priceFormat.format(points[spot.spotIndex].price)}"
                "\n${DateFormat("d MMM yyyy").format(points[spot.spotIndex].date)}"
                "\nCirculation: ${formatBigNumbers(points[spot.spotIndex].circulation)}",
                const TextStyle(color: Colors.white, fontSize: 11),
              ),
          ],
        ),
      ),
      gridData: FlGridData(
        drawVerticalLine: false,
        getDrawingHorizontalLine: (_) => FlLine(color: axisColor, strokeWidth: 0.4),
      ),
      borderData: FlBorderData(show: true, border: Border.all(color: const Color(0xff37434d))),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 24,
            interval: maxX / 3,
            getTitlesWidget: (value, meta) => SideTitleWidget(
              meta: meta,
              fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
              child: Text(
                dateFormat.format(first.add(Duration(hours: (value * 24).round()))),
                style: TextStyle(color: axisColor, fontSize: 9),
              ),
            ),
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 40,
            getTitlesWidget: (value, meta) {
              if (value == meta.min || value == meta.max) return const SizedBox.shrink();
              return Text(formatBigNumbers(value.round()), style: TextStyle(color: axisColor, fontSize: 9));
            },
          ),
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          color: Colors.blue,
          barWidth: 1.5,
          dotData: FlDotData(show: points.length == 1),
        ),
      ],
    );
  }
}
