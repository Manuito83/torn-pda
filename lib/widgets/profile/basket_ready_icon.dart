import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/profile/own_profile_model.dart';
import 'package:torn_pda/providers/basket_ready_controller.dart';
import 'package:torn_pda/widgets/profile/basket_ready_dialog.dart';

class BasketReadyIcon extends StatefulWidget {
  final BasketReadyController controller;
  final OwnProfileExtended? profile;
  final void Function({required String? url, required bool? shortTap}) launchBrowser;

  const BasketReadyIcon({required this.controller, required this.profile, required this.launchBrowser, super.key});

  @override
  State<BasketReadyIcon> createState() => _BasketReadyIconState();
}

class _BasketReadyIconState extends State<BasketReadyIcon> {
  BasketReadyController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.start(widget.profile);
  }

  @override
  void didUpdateWidget(BasketReadyIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.useProfile(widget.profile);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final summary = _controller.summary;
        if (summary != null && _controller.ready!.isEmpty) return const SizedBox.shrink();
        final color = summary == null || _controller.failed
            ? Colors.grey
            : summary.ready > 0
            ? Colors.green
            : summary.partial > 0
            ? Colors.orange
            : Colors.grey;
        final count = summary?.ready ?? 0;
        final buyNow = (summary?.buyNow ?? 0) > 0;

        return Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Semantics(
            button: true,
            label: buyNow ? 'Basket, buy now' : 'Basket',
            child: Badge(
              isLabelVisible: buyNow,
              smallSize: 10,
              backgroundColor: Colors.orange[800],
              child: Material(
                color: color,
                elevation: 3,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: summary == null
                      ? null
                      : () => showDialog(
                          context: context,
                          builder: (_) =>
                              BasketReadyDialog(controller: _controller, launchBrowser: widget.launchBrowser),
                        ),
                  child: Container(
                    height: 32,
                    constraints: const BoxConstraints(minWidth: 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (summary == null)
                          const SizedBox.square(
                            dimension: 14,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        else
                          const Icon(MdiIcons.basket, size: 16, color: Colors.white),
                        if (count > 0) ...[
                          const SizedBox(width: 4),
                          Text(
                            '$count',
                            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
