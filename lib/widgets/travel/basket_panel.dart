import 'dart:math';

import 'package:flutter/physics.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/providers/foreign_stock_basket_controller.dart';

// Damping ratio 0.67: one small bounce
const _spring = SpringDescription(mass: 1, stiffness: 380, damping: 26);
// Hidden under the app bar
const _overshoot = 40.0;

class BasketIconButton extends StatelessWidget {
  final ForeignStockBasketController basket;
  final bool open;
  final VoidCallback? onPressed;

  const BasketIconButton({required this.basket, required this.open, required this.onPressed, super.key});

  @override
  Widget build(BuildContext context) {
    final count = basket.itemCount;
    return IconButton(
      tooltip: 'Basket',
      onPressed: onPressed,
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        backgroundColor: Colors.orange[800],
        child: Icon(open ? MdiIcons.basket : MdiIcons.basketOutline, color: Colors.white),
      ),
    );
  }
}

class BasketButton extends StatelessWidget {
  final bool inBasket;
  final VoidCallback onPressed;

  const BasketButton({required this.inBasket, required this.onPressed, super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Icon(
          inBasket ? MdiIcons.basket : MdiIcons.basketPlusOutline,
          size: 18,
          color: inBasket ? Colors.green : Colors.grey,
        ),
      ),
    );
  }
}

class BasketPanel extends StatefulWidget {
  final bool open;
  final VoidCallback onClose;
  final Color color;
  final Widget child;

  const BasketPanel({required this.open, required this.onClose, required this.color, required this.child, super.key});

  @override
  State<BasketPanel> createState() => _BasketPanelState();
}

class _BasketPanelState extends State<BasketPanel> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController.unbounded(vsync: this);
  final _panelKey = GlobalKey();

  double get _height => _panelKey.currentContext?.size?.height ?? 300;

  @override
  void initState() {
    super.initState();
    if (widget.open) _show();
  }

  @override
  void didUpdateWidget(BasketPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.open == oldWidget.open) return;
    widget.open ? _show() : _hide();
  }

  void _show([double velocity = 0]) {
    _controller.animateWith(SpringSimulation(_spring, _controller.value, 1, velocity));
  }

  void _hide() {
    _controller.animateTo(0, duration: const Duration(milliseconds: 220), curve: Curves.easeInCubic);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => AnimatedBuilder(
        animation: _controller,
        builder: (context, panel) {
          final value = _controller.value;
          if (!widget.open && value <= 0.001) return const SizedBox.shrink();
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onClose,
                  child: ColoredBox(color: Colors.black.withAlpha((120 * value.clamp(0.0, 1.0)).round())),
                ),
              ),
              Positioned(
                top: -_overshoot,
                left: 0,
                right: 0,
                child: FractionalTranslation(translation: Offset(0, value - 1), child: panel),
              ),
            ],
          );
        },
        child: GestureDetector(
          onVerticalDragUpdate: (details) {
            if (!widget.open) return;
            _controller.value = min(1, _controller.value + details.primaryDelta! / _height);
          },
          onVerticalDragEnd: (details) {
            final velocity = details.primaryVelocity! / _height;
            if (!widget.open) {
              _hide();
            } else if (velocity < -1 || _controller.value < 0.6) {
              widget.onClose();
            } else {
              _show(velocity);
            }
          },
          child: Material(
            key: _panelKey,
            color: widget.color,
            elevation: 8,
            shadowColor: Colors.orange[800],
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22)),
            child: Padding(
              padding: const EdgeInsets.only(top: _overshoot),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.8),
                    child: widget.child,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Container(
                      width: 34,
                      height: 5,
                      decoration: BoxDecoration(color: Colors.grey[400], borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
