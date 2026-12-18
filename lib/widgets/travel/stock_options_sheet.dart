import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/items/museum_sets.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/providers/theme_provider.dart';

const _lowSize = 0.48;
const _highSize = 0.8;

class StockOptionsSheet extends StatelessWidget {
  final DraggableScrollableController controller;
  final VoidCallback onClose;

  final List<CountryName> countries;
  final List<bool> flags;
  final bool alphabetical;
  final ValueChanged<int> onFlagTapped;
  final VoidCallback onCountryOrderTapped;

  final List<String> typeNames;
  final List<bool> types;
  final ValueChanged<int> onTypeTapped;
  final VoidCallback onShowAllTypes;
  final ({String name, MuseumSetCount count})? museumSets;

  final Widget more;

  const StockOptionsSheet({
    required this.controller,
    required this.onClose,
    required this.countries,
    required this.flags,
    required this.alphabetical,
    required this.onFlagTapped,
    required this.onCountryOrderTapped,
    required this.typeNames,
    required this.types,
    required this.onTypeTapped,
    required this.onShowAllTypes,
    required this.museumSets,
    required this.more,
    super.key,
  });

  bool get _isHigh => controller.isAttached && controller.size > (_lowSize + _highSize) / 2;

  void _toggleHeight() {
    controller.animateTo(
      _isHigh ? _lowSize : _highSize,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  void _dragGrabber(DragUpdateDetails details) {
    if (!controller.isAttached) return;
    final size = controller.size - controller.pixelsToSize(details.delta.dy);
    controller.jumpTo(size.clamp(0.0, 1.0));
  }

  void _endGrabberDrag(DragEndDetails _) {
    // The Listener already closes a low sheet
    if (!controller.isAttached || controller.size < _lowSize / 2) return;
    controller.animateTo(
      _isHigh ? _highSize : _lowSize,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    void closeIfLow(PointerEvent _) {
      if (controller.isAttached && controller.size < _lowSize / 2) onClose();
    }

    return NotificationListener<DraggableScrollableNotification>(
      onNotification: (notification) {
        if (notification.extent <= notification.minExtent) onClose();
        return false;
      },
      child: Listener(
        onPointerUp: closeIfLow,
        onPointerCancel: closeIfLow,
        child: DraggableScrollableSheet(
          controller: controller,
          initialChildSize: _lowSize,
          minChildSize: 0,
          maxChildSize: _highSize,
          snap: true,
          snapSizes: const [_lowSize],
          builder: (context, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: themeProvider.secondBackground,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                boxShadow: [BoxShadow(blurRadius: 2, color: Colors.orange[800]!)],
              ),
              // A Column would overflow while closing
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 32),
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                      children: [
                        _countries(themeProvider),
                        _items(themeProvider),
                        ListenableBuilder(
                          listenable: controller,
                          builder: (context, _) => Center(
                            child: OutlinedButton.icon(
                              onPressed: _toggleHeight,
                              icon: Icon(_isHigh ? Icons.expand_more : Icons.expand_less, color: Colors.orange[800]),
                              label: Text(_isHigh ? 'Less' : 'More', style: TextStyle(color: Colors.orange[800])),
                              style: OutlinedButton.styleFrom(side: BorderSide(color: Colors.orange[800]!)),
                            ),
                          ),
                        ),
                        more,
                      ],
                    ),
                  ),
                  _grabber(themeProvider),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _grabber(ThemeProvider themeProvider) {
    return SizedBox(
      height: 32,
      child: Stack(
        children: [
          GestureDetector(
            onTap: _toggleHeight,
            onVerticalDragUpdate: _dragGrabber,
            onVerticalDragEnd: _endGrabberDrag,
            behavior: HitTestBehavior.opaque,
            child: Center(
              child: Container(
                width: 34,
                height: 5,
                decoration: BoxDecoration(color: Colors.grey[400], borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              visualDensity: VisualDensity.compact,
              iconSize: 20,
              icon: Icon(Icons.close, color: themeProvider.mainText),
              onPressed: onClose,
            ),
          ),
        ],
      ),
    );
  }

  Widget _link(String text, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(text, style: TextStyle(fontSize: 12, color: Colors.orange[800])),
      ),
    );
  }

  Widget _countries(ThemeProvider themeProvider) {
    Widget flag(int index, Widget icon, String code) {
      return InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => onFlagTapped(index),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: flags[index] ? Colors.green : Colors.grey.withAlpha(90), width: 1.5),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Opacity(opacity: flags[index] ? 1 : 0.4, child: icon),
              Text(code, style: const TextStyle(fontSize: 9)),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        StockSheetTitle(
          'Countries',
          trailing: _link(alphabetical ? 'A-Z ⇅' : 'By flight time ⇅', onCountryOrderTapped),
        ),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 6,
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          childAspectRatio: 1.15,
          children: [
            for (final (index, country) in countries.indexed)
              flag(index, Image.asset(country.flagAsset!, width: 22, height: 22), country.code),
            flag(flags.length - 1, Icon(Icons.select_all, size: 22, color: themeProvider.mainText), 'ALL'),
          ],
        ),
      ],
    );
  }

  Widget _items(ThemeProvider themeProvider) {
    final icons = <int, Widget>{
      0: Image.asset('images/icons/ic_flower_black_48dp.png', width: 18, color: themeProvider.mainText),
      1: Image.asset('images/icons/ic_dog_black_48dp.png', width: 18, color: themeProvider.mainText),
      2: Image.asset('images/icons/ic_pill_black_48dp.png', width: 18, color: themeProvider.mainText),
      4: Icon(MdiIcons.fingerprint, size: 18, color: themeProvider.mainText),
      3: Icon(MdiIcons.packageVariantClosed, size: 18, color: themeProvider.mainText),
    };
    final sets = museumSets;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StockSheetTitle('Items', trailing: types.contains(false) ? _link('Show all', onShowAllTypes) : null),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final MapEntry(key: index, value: icon) in icons.entries)
              FilterChip(
                avatar: icon,
                label: Text(typeNames[index], style: const TextStyle(fontSize: 12)),
                selected: types[index],
                selectedColor: Colors.green.withAlpha(70),
                side: BorderSide(color: types[index] ? Colors.green : Colors.grey.withAlpha(90)),
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => onTypeTapped(index),
              ),
          ],
        ),
        if (sets != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('${sets.name}: ${museumSetsText(sets.count)}', style: const TextStyle(fontSize: 12)),
          ),
        const SizedBox(height: 10),
      ],
    );
  }
}

class StockSheetTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const StockSheetTitle(this.text, {this.trailing, super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Row(
        children: [
          Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}
