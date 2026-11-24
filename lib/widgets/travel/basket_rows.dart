import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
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
    final over = trip.units > capacity;
    const small = TextStyle(fontSize: 12);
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
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: trip.profit < 0 ? red : themeProvider.getTextColor(Colors.green),
              ),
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
            const Spacer(),
            if (money == null)
              const Text('Money unknown', style: small)
            else
              Text(
                '\$${NumberFormat("#,##0", "en_US").format(trip.cost)} needed',
                style: trip.cost > money! ? small.copyWith(color: red) : small,
              ),
          ],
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
    final forecast = line.forecast;
    final now = DateTime.now();

    Widget detail;
    if (loading) {
      detail = const SizedBox.square(dimension: 10, child: CircularProgressIndicator(strokeWidth: 1.5));
    } else {
      final empty = forecast != null && arrivesEmpty(forecast.arrival);
      final wide = forecast != null && wideRestockWindow(forecast.restock, now) != null;
      final amount = forecast == null ? null : arrivalAmountText(forecast.arrival);
      detail = Text(
        [
          if (amount == null) 'No forecast' else if (empty) 'Empty on arrival' else '$amount on arrival',
          signedMoney(line.profit),
          if (empty && wide) 'restock varies ±${marginText(forecast.restock.margin)}',
        ].join(' - '),
        style: TextStyle(fontSize: 11, color: empty ? themeProvider.getTextColor(Colors.orange[800]!) : null),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 4, 0, 4),
      decoration: BoxDecoration(color: themeProvider.cardColor, borderRadius: BorderRadius.circular(8)),
      child: Row(
        children: [
          Image.asset(
            'images/torn_items/small/${line.stock.itemId}_small.png',
            width: 28,
            height: 28,
            errorBuilder: (_, _, _) => const SizedBox(width: 28),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                detail,
              ],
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

  const BasketTimes({required this.country, required this.trip, required this.clocks, super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsProvider>();
    final red = context.watch<ThemeProvider>().getTextColor(Colors.red);
    String hour(DateTime time) => TimeFormatter(
      inputTime: time,
      timeFormatSetting: settings.currentTimeFormat,
      timeZoneSetting: settings.currentTimeZone,
    ).formatHour!;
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
