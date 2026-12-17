import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/travel/basket_line_text.dart';
import 'package:torn_pda/models/travel/basket_ready.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/travel_model.dart';
import 'package:torn_pda/providers/basket_ready_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/widgets/travel/basket_rows.dart';

class BasketReadyDialog extends StatelessWidget {
  final BasketReadyController controller;
  final void Function({required String? url, required bool? shortTap}) launchBrowser;

  const BasketReadyDialog({required this.controller, required this.launchBrowser, super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    return AlertDialog(
      backgroundColor: themeProvider.secondBackground,
      contentPadding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
      title: const Text('Basket'),
      content: SizedBox(
        width: double.maxFinite,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final ordered = [
              for (final readiness in BasketReadiness.values)
                ...(controller.ready ?? const []).where((basket) => effectiveReadiness(basket) == readiness),
            ];
            return ListView(
              shrinkWrap: true,
              children: [
                if (controller.failed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      "Couldn't load restock data",
                      style: TextStyle(fontSize: 12, color: themeProvider.getTextColor(Colors.red)),
                    ),
                  ),
                for (final (index, basket) in ordered.indexed)
                  if (CountryHelper.fromCode(basket.countryCode) case final country?)
                    _BasketCard(
                      basket: basket,
                      country: country,
                      first: index == 0,
                      controller: controller,
                      launchBrowser: launchBrowser,
                    ),
              ],
            );
          },
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close'))],
    );
  }
}

class _BasketCard extends StatelessWidget {
  final BasketReady basket;
  final CountryName country;
  final bool first;
  final BasketReadyController controller;
  final void Function({required String? url, required bool? shortTap}) launchBrowser;

  const _BasketCard({
    required this.basket,
    required this.country,
    required this.first,
    required this.controller,
    required this.launchBrowser,
  });

  Future<void> _goTo(BuildContext context, {required bool shortTap}) async {
    if (basket.here == null) await controller.leaveFor(basket.countryCode, basket.trip.profit);
    if (context.mounted) Navigator.of(context).pop();
    launchBrowser(url: travelPageUrl, shortTap: shortTap);
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final here = basket.here;
    final lines = here?.lines ?? basket.lines;
    final green = themeProvider.getTextColor(Colors.green);
    final orange = themeProvider.getTextColor(Colors.orange[800]!);
    final nextShort = basketUnitsShort(basket.lines);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: themeProvider.cardColor,
        border: Border.all(
          color: switch (effectiveReadiness(basket)) {
            BasketReadiness.ready => Colors.green,
            BasketReadiness.partial => Colors.orange,
            BasketReadiness.notReady => Colors.grey,
          },
          width: 2,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          BasketHeader(
            country: country,
            trip: here?.trip ?? basket.trip,
            capacity: controller.baskets.capacity,
            money: controller.profile?.moneyOnHand,
          ),
          if (here != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  switch (here.short) {
                    null => "You're here",
                    0 => "You're here - all in stock",
                    final short => "You're here - $short short",
                  },
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: here.short == 0 ? green : (here.short == null ? null : orange),
                  ),
                ),
              ),
            ),
          if (lines.isNotEmpty)
            ExpansionTile(
              key: ValueKey(basket.countryCode),
              initiallyExpanded: first,
              dense: true,
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              shape: const Border(),
              collapsedShape: const Border(),
              title: Row(
                children: [
                  Text('Items (${lines.length})', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  if (here == null && nextShort != null)
                    Text(
                      nextShort == 0 ? 'All in stock' : '$nextShort ${nextShort == 1 ? 'item' : 'items'} short',
                      style: TextStyle(fontSize: 12, color: nextShort == 0 ? green : orange),
                    ),
                ],
              ),
              children: [
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: BasketItemInfo(
                      itemId: line.itemId,
                      name: controller.itemName(line.itemId),
                      quantity: line.quantity,
                      forecast: line.forecast,
                      profit: line.profit,
                    ),
                  ),
              ],
            ),
          BasketTimes(
            country: country,
            trip: here?.trip ?? basket.trip,
            clocks: controller.clocks,
            leaveAt: here == null ? basket.leaveAt : null,
            arrival: here == null ? basket.arrival : null,
          ),
          if (here != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  [
                    'Next trip: arrive ${basketHour(context.read<SettingsProvider>(), basket.arrival)}',
                    if (nextShort != null) nextShort == 0 ? 'all in stock' : '$nextShort short',
                  ].join(' - '),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.orange[800]),
              icon: Icon(here == null ? MdiIcons.airport : Icons.flight_land, size: 18),
              label: Text(here == null ? 'Travel Agency' : 'Visit country'),
              onPressed: () => _goTo(context, shortTap: true),
              onLongPress: () => _goTo(context, shortTap: false),
            ),
          ),
        ],
      ),
    );
  }
}
