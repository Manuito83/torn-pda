import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/territory_map/squawk_quality.dart';
import 'package:torn_pda/providers/squawk_controller.dart';

class SquawkQualitySetting extends StatelessWidget {
  const SquawkQualitySetting({super.key});

  @override
  Widget build(BuildContext context) {
    final squawk = context.watch<SquawkController>();
    return Padding(
      padding: const EdgeInsets.only(left: 20, top: 10, right: 20, bottom: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Flexible(child: Text("Flight quality")),
          DropdownButton<SquawkQuality>(
            value: squawk.quality,
            onChanged: (value) {
              if (value != null) squawk.setQuality(value);
            },
            items: const [
              DropdownMenuItem(
                value: SquawkQuality.auto,
                child: Text("Auto", style: TextStyle(fontSize: 14)),
              ),
              DropdownMenuItem(
                value: SquawkQuality.high,
                child: Text("High", style: TextStyle(fontSize: 14)),
              ),
              DropdownMenuItem(
                value: SquawkQuality.low,
                child: Text("Low", style: TextStyle(fontSize: 14)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
