import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/travel/basket_line_text.dart';
import 'package:torn_pda/models/travel/basket_ready.dart';
import 'package:torn_pda/models/travel/basket_trip.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/stock_forecast.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/providers/foreign_stock_basket_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/travel_clocks_controller.dart';
import 'package:torn_pda/utils/time_formatter.dart';
import 'package:torn_pda/utils/travel/profit_formatter.dart';
import 'package:torn_pda/widgets/travel/leave_before_line.dart';

String basketHour(SettingsProvider settings, DateTime time) => TimeFormatter(
  inputTime: time,
  timeFormatSetting: settings.currentTimeFormat,
  timeZoneSetting: settings.currentTimeZone,
).formatHour!;

class BasketHeader extends StatelessWidget {
  final CountryName country;
  final BasketTrip trip;
  final int capacity;
  final int? money;

  const BasketHeader({
    required this.country,
    required this.trip,
    required this.capacity,
    required this.money,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final red = themeProvider.getTextColor(Colors.red);
    final green = themeProvider.getTextColor(Colors.green);
    final over = trip.units > capacity;
    const small = TextStyle(fontSize: 12);
    String dollars(int value) => '\$${NumberFormat("#,##0", "en_US").format(value)}';
    return Column(
      children: [
        Row(
          children: [
            ClipRRect(borderRadius: BorderRadius.circular(3), child: Image.asset(country.flagAsset!, width: 30)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                CountryHelper.getFullName(country),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
            Text(
              signedMoney(trip.profit),
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: trip.profit < 0 ? red : green),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            minHeight: 6,
            value: capacity <= 0 ? 0 : (trip.units / capacity).clamp(0, 1),
            color: over ? Colors.red : Colors.green,
            backgroundColor: Colors.grey.withAlpha(60),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Text('${trip.units}/$capacity items', style: over ? small.copyWith(color: red) : small),
            const SizedBox(width: 8),
            Expanded(
              child: switch (moneyShort(trip.cost, money)) {
                final short? => Text(
                  '${dollars(trip.cost)} needed - ${short > 0 ? '${dollars(short)} short' : 'Money OK'}',
                  textAlign: TextAlign.end,
                  style: small.copyWith(color: short > 0 ? red : green),
                ),
                null => const Text('Money unknown', textAlign: TextAlign.end, style: small),
              },
            ),
          ],
        ),
      ],
    );
  }
}

class BasketItemInfo extends StatelessWidget {
  final int itemId;
  final String name;
  final int? quantity;
  final ItemForecast? forecast;
  final int profit;
  final bool loading;

  const BasketItemInfo({
    required this.itemId,
    required this.name,
    required this.forecast,
    required this.profit,
    this.quantity,
    this.loading = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();

    Widget detail;
    if (loading) {
      detail = const SizedBox.square(dimension: 10, child: CircularProgressIndicator(strokeWidth: 1.5));
    } else {
      final (:text, :empty) = basketLineText(forecast, profit, now: DateTime.now());
      final short = quantity == null ? 0 : unitsShort(quantity!, forecast);
      final orange = themeProvider.getTextColor(Colors.orange[800]!);
      detail = Text.rich(
        TextSpan(
          text: text,
          style: TextStyle(color: empty ? orange : null),
          children: [
            if (short > 0)
              TextSpan(
                text: ' - $short short',
                style: TextStyle(color: orange),
              ),
          ],
        ),
        style: const TextStyle(fontSize: 11),
      );
    }

    return Row(
      children: [
        Image.asset(
          'images/torn_items/small/${itemId}_small.png',
          width: 28,
          height: 28,
          errorBuilder: (_, _, _) => const SizedBox(width: 28),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                quantity == null ? name : '$quantity x $name',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              ),
              detail,
            ],
          ),
        ),
      ],
    );
  }
}

class BasketItemRow extends StatelessWidget {
  final BasketLine line;
  final String name;
  final bool loading;
  final Key fieldKey;
  final ValueChanged<String> onTyped;
  final VoidCallback onCommit;
  final ValueChanged<int> onStep;

  const BasketItemRow({
    required this.line,
    required this.name,
    required this.loading,
    required this.fieldKey,
    required this.onTyped,
    required this.onCommit,
    required this.onStep,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 4, 0, 4),
      decoration: BoxDecoration(color: themeProvider.cardColor, borderRadius: BorderRadius.circular(8)),
      child: Row(
        children: [
          Expanded(
            child: BasketItemInfo(
              itemId: line.stock.itemId,
              name: name,
              forecast: line.forecast,
              profit: line.profit,
              loading: loading,
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 18,
            icon: const Icon(Icons.remove),
            onPressed: () => onStep(-1),
          ),
          SizedBox(
            width: 44,
            child: TextFormField(
              key: fieldKey,
              initialValue: '${line.quantity}',
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(vertical: 6)),
              onChanged: onTyped,
              onFieldSubmitted: (_) => onCommit(),
              onTapOutside: (_) {
                FocusManager.instance.primaryFocus?.unfocus();
                onCommit();
              },
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 18,
            icon: const Icon(Icons.add),
            onPressed: () => onStep(1),
          ),
        ],
      ),
    );
  }
}

class BasketTimes extends StatelessWidget {
  final CountryName country;
  final BasketTrip trip;
  final TravelClocksController clocks;
  // Both set: next trip from Torn
  final DateTime? leaveAt;
  final DateTime? arrival;

  const BasketTimes({
    required this.country,
    required this.trip,
    required this.clocks,
    this.leaveAt,
    this.arrival,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsProvider>();
    final red = context.watch<ThemeProvider>().getTextColor(Colors.red);
    String hour(DateTime time) => basketHour(settings, time);
    String span(DateTime from, DateTime to) => hour(from) == hour(to) ? hour(from) : '${hour(from)} to ${hour(to)}';

    final wait = trip.wait;
    final now = DateTime.now();
    final reason = clocks.limit(now)?.reason;
    final leave = clocks.lastDeparture(settings, now);
    final lateShownBelow = leave != null && leave.late && leave.country == country;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.withAlpha(120)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (leaveAt != null && arrival != null)
            _line(Icons.flight_takeoff, '${leaveInText(leaveAt!, now)} - arrive ${hour(arrival!)}'),
          if (wait != null)
            _line(Icons.hourglass_bottom, 'Wait for restock ${span(wait.from, wait.to)} (${wait.confidence}%)'),
          if (trip.waitUnknown)
            _line(Icons.help_outline, 'No departure time: restock varies')
          else
            _line(Icons.flight_land, 'Back ${span(trip.back.from, trip.back.to)}'),
          if (trip.late && trip.lastDeparture != null && reason != null && !lateShownBelow)
            Text(
              'Back late for ${travelClockNames[reason]} - leave before ${hour(trip.lastDeparture!)}',
              style: TextStyle(fontSize: 12, color: red),
            ),
          LeaveBeforeLine(clocks: clocks, fontSize: 12),
        ],
      ),
    );
  }

  Widget _line(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          Icon(icon, size: 14, color: Colors.grey),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }
}
