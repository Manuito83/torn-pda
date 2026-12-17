import 'dart:math';

import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/items_model.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart';
import 'package:torn_pda/models/travel/basket.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/providers/foreign_stock_basket_controller.dart';
import 'package:torn_pda/providers/foreign_stock_forecast_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/travel_clocks_controller.dart';
import 'package:torn_pda/widgets/travel/basket_rows.dart';

class BasketContent extends StatefulWidget {
  final ForeignStockBasketController basket;
  final ForeignStockForecastController forecasts;
  final TravelClocksController clocks;
  final ForeignStockInModel stocksModel;
  final ItemsModel? items;
  final OwnProfileExtended? profile;
  final VoidCallback onClose;

  const BasketContent({
    required this.basket,
    required this.forecasts,
    required this.clocks,
    required this.stocksModel,
    required this.items,
    required this.profile,
    required this.onClose,
    super.key,
  });

  @override
  State<BasketContent> createState() => _BasketContentState();
}

class _BasketContentState extends State<BasketContent> {
  String? _selected;
  bool _filling = false;
  bool _loadFailed = false;
  final _typed = <int, String>{};
  int _resets = 0;

  @override
  void initState() {
    super.initState();
    if (_countries().keys.firstOrNull case final first?) _select(first);
  }

  // Unknown codes left out
  Map<String, CountryName> _countries() => {
    for (final code in widget.basket.countries)
      if (CountryHelper.fromCode(code) case final country?) code: country,
  };

  List<BasketStock> _stocks(String country) => basketStocks(widget.stocksModel, widget.items, country);

  BasketFlight? _flight(SettingsProvider settings) => basketFlight(
    widget.profile?.travel,
    ticket: settings.travelTicket,
    reductionPercent: settings.travelTimeReduction,
  );

  void _select(String country) {
    _selected = country;
    _typed.clear();
    _loadFailed = false;
    // Never notify while building
    Future.microtask(() => widget.basket.loadForecasts(country, _stocks(country))).then((ok) {
      if (mounted && _selected == country) setState(() => _loadFailed = !ok);
    });
  }

  Future<void> _fill(String country, BasketFlight flight, int feePercent) async {
    setState(() {
      _filling = true;
      _loadFailed = false;
    });
    final ok = await widget.basket.fill(
      country,
      _stocks(country),
      flight: flight,
      feePercent: feePercent,
      profile: widget.profile,
    );
    if (!mounted) return;
    setState(() {
      _filling = false;
      _loadFailed = !ok;
    });
  }

  void _commit(String country, int itemId) {
    final typed = int.tryParse(_typed.remove(itemId) ?? '');
    if (typed != null) widget.basket.setQuantity(country, itemId, typed);
    setState(() => _resets++);
  }

  // Steps from what is typed, if anything
  void _step(String country, int itemId, int delta) {
    final current = int.tryParse(_typed.remove(itemId) ?? '') ?? widget.basket.basket(country)?.items[itemId] ?? 0;
    widget.basket.setQuantity(country, itemId, max(0, current + delta));
    setState(() => _resets++);
  }

  String _name(int itemId) => widget.items?.items?['$itemId']?.name ?? '#$itemId';

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsProvider>();
    final red = context.watch<ThemeProvider>().getTextColor(Colors.red);

    return ListenableBuilder(
      listenable: Listenable.merge([widget.basket, widget.forecasts]),
      builder: (context, _) {
        final countries = _countries();
        if (countries.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(MdiIcons.basketOutline, size: 36, color: Colors.grey),
                SizedBox(height: 8),
                Text('Empty basket', style: TextStyle(color: Colors.grey)),
              ],
            ),
          );
        }

        final MapEntry(key: code, value: country) = countries.entries.firstWhere(
          (entry) => entry.key == _selected,
          orElse: () => countries.entries.first,
        );
        final flight = _flight(settings);
        final view = widget.basket.view(
          code,
          _stocks(code),
          flight: flight,
          feePercent: settings.foreignStockSellingFee,
          limit: widget.clocks.limit(DateTime.now()),
        );
        if (view == null) return const SizedBox.shrink();

        final buttonSize = ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 36)),
          fixedSize: const WidgetStatePropertyAll(Size.fromHeight(36)),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
        );

        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          children: [
            if (countries.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(
                  spacing: 6,
                  children: [
                    for (final MapEntry(key: other, value: otherCountry) in countries.entries)
                      ChoiceChip(
                        avatar: Image.asset(otherCountry.flagAsset!, width: 18),
                        label: Text(otherCountry.code, style: const TextStyle(fontSize: 12)),
                        selected: other == code,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _select(other)),
                      ),
                  ],
                ),
              ),
            BasketHeader(
              country: country,
              trip: view.trip,
              capacity: widget.basket.capacity,
              money: widget.profile?.moneyOnHand,
            ),
            const SizedBox(height: 12),
            for (final line in view.lines)
              BasketItemRow(
                line: line,
                name: _name(line.stock.itemId),
                loading: widget.forecasts.status(line.stock.codeName) == StockHistoryStatus.loading,
                fieldKey: ValueKey((line.stock.itemId, line.quantity, _resets)),
                onTyped: (text) => _typed[line.stock.itemId] = text,
                onCommit: () {
                  if (_typed.containsKey(line.stock.itemId)) _commit(code, line.stock.itemId);
                },
                onStep: (delta) => _step(code, line.stock.itemId, delta),
              ),
            if (view.notOnSale.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.only(top: 6, bottom: 2),
                child: Text('Not on sale', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
              for (final MapEntry(key: id, value: quantity) in view.notOnSale.entries)
                Row(
                  children: [
                    Expanded(child: Text('${_name(id)} - $quantity', style: const TextStyle(fontSize: 13))),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      iconSize: 18,
                      icon: const Icon(Icons.close),
                      onPressed: () => widget.basket.setQuantity(code, id, 0),
                    ),
                  ],
                ),
            ],
            if (view.timed) ...[
              const SizedBox(height: 8),
              BasketTimes(country: country, trip: view.trip, clocks: widget.clocks),
            ],
            if (_loadFailed)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text("Couldn't load restock data", style: TextStyle(fontSize: 12, color: red)),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (flight != null)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: Colors.orange[800]).merge(buttonSize),
                    onPressed: _filling ? null : () => _fill(code, flight, settings.foreignStockSellingFee),
                    icon: _filling
                        ? const SizedBox.square(
                            dimension: 14,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.auto_fix_high, size: 18),
                    label: const Text('Fill by profit'),
                  ),
                const Spacer(),
                const SizedBox(width: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.grey).merge(buttonSize),
                  onPressed: () {
                    widget.basket.clear(code);
                    final others = countries.keys.where((other) => other != code);
                    if (others.isNotEmpty) setState(() => _select(others.first));
                  },
                  child: const Text('Clear'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.grey).merge(buttonSize),
                  onPressed: widget.onClose,
                  child: const Text('Close'),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
