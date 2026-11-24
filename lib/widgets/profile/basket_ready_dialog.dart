import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/travel/basket_ready.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/providers/basket_ready_controller.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/widgets/travel/basket_rows.dart';

const _travelAgencyUrl = 'https://www.torn.com/travelagency.php';

class BasketReadyDialog extends StatelessWidget {
  final BasketReadyController controller;
  final void Function({required String? url, required bool? shortTap}) launchBrowser;

  const BasketReadyDialog({required this.controller, required this.launchBrowser, super.key});

  Future<void> _goTo(BuildContext context, String countryCode, {required bool shortTap}) async {
    await controller.leaveFor(countryCode);
    if (context.mounted) Navigator.of(context).pop();
    launchBrowser(url: _travelAgencyUrl, shortTap: shortTap);
  }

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
            final ready = controller.ready ?? const [];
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
                for (final readiness in BasketReadiness.values)
                  for (final basket in ready.where((basket) => basket.readiness == readiness))
                    if (CountryHelper.fromCode(basket.countryCode) case final country?)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: themeProvider.cardColor,
                          border: Border.all(
                            color: switch (readiness) {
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
                              trip: basket.trip,
                              capacity: controller.baskets.capacity,
                              money: controller.profile?.moneyOnHand,
                            ),
                            const SizedBox(height: 8),
                            BasketTimes(country: country, trip: basket.trip, clocks: controller.clocks),
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(backgroundColor: Colors.orange[800]),
                                icon: const Icon(MdiIcons.airport, size: 18),
                                label: const Text('Travel Agency'),
                                onPressed: () => _goTo(context, basket.countryCode, shortTap: true),
                                onLongPress: () => _goTo(context, basket.countryCode, shortTap: false),
                              ),
                            ),
                          ],
                        ),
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
