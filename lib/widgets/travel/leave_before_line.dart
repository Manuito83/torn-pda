import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/travel_clocks_controller.dart';
import 'package:torn_pda/utils/time_formatter.dart';
import 'package:torn_pda/widgets/travel/delayed_travel_dialog.dart';

class LeaveBeforeLine extends StatefulWidget {
  final TravelClocksController clocks;
  final double fontSize;

  const LeaveBeforeLine({required this.clocks, this.fontSize = 11, super.key});

  @override
  State<LeaveBeforeLine> createState() => _LeaveBeforeLineState();
}

class _LeaveBeforeLineState extends State<LeaveBeforeLine> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsProvider>();
    final now = DateTime.now();
    final leave = widget.clocks.lastDeparture(settings, now);
    if (leave == null) return const SizedBox.shrink();

    final reason = travelClockNames[leave.reason]!;
    if (leave.late) {
      return Text(
        'Back late for $reason',
        style: TextStyle(fontSize: widget.fontSize, color: Colors.orange[800]),
      );
    }

    final time = TimeFormatter(
      inputTime: leave.at,
      timeFormatSetting: settings.currentTimeFormat,
      timeZoneSetting: settings.currentTimeZone,
    ).formatHour;
    final country = CountryHelper.getFullName(leave.country);
    // The dialog needs 5 minutes of margin
    final canAlert = leave.at.isAfter(now.add(const Duration(minutes: 5)));

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text('Leave before $time to be back for $reason', style: TextStyle(fontSize: widget.fontSize)),
        ),
        if (canAlert)
          IconButton(
            iconSize: 18,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.notifications_none),
            onPressed: () => showDelayedTravelDialog(
              context,
              DelayedTravelDialog(
                boardingTime: leave.at,
                country: country,
                title: 'Time to fly back from $country',
                body: 'Leave now to be back for $reason',
                alarmLabel: reason,
                hint: null,
                ids: leaveBeforeAlertIds,
                payload: 'abroadStay',
                latestDelay: 0,
              ),
            ),
          ),
      ],
    );
  }
}
