import 'dart:developer';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:home_widget/home_widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:torn_pda/main.dart';
import 'package:torn_pda/models/appwidget/widgets_pause.dart';
import 'package:torn_pda/utils/appwidget/installed_widgets_info.dart';
import 'package:torn_pda/utils/notification.dart';

const _lastOpenKey = 'app_last_open';
const _pauseOffKey = 'widgets_pause_off';
const _reminderId = 5600;

Future<bool> widgetsArePaused() async {
  final lastOpen = await HomeWidget.getWidgetData<int>(_lastOpenKey);
  final off = await HomeWidget.getWidgetData<bool>(_pauseOffKey) ?? false;
  return widgetsPaused(lastOpen, DateTime.now(), switchedOff: off);
}

/// Remote Config switch for the cut, stored for Java, Swift and the background pass
Future<void> applyWidgetsPauseSwitch(bool enabled) async {
  try {
    final wasPaused = await widgetsArePaused();
    await HomeWidget.saveWidgetData<bool>(_pauseOffKey, !enabled);
    if (!enabled) await flutterLocalNotificationsPlugin.cancel(id: _reminderId);
    if (wasPaused != await widgetsArePaused()) {
      final installed = await getInstalledWidgetsInfo();
      if (installed.anyWidgetInstalled) await updateInstalledWidgets(installed);
    }
  } catch (e, s) {
    log('Widgets pause switch: $e', name: 'WIDGETS', stackTrace: s);
  }
}

/// Stores the open date for the widgets and re-arms the 6 day reminder
Future<void> registerAppOpenForWidgets() async {
  try {
    final now = DateTime.now();
    final wasPaused = await widgetsArePaused();
    await HomeWidget.saveWidgetData<int>(_lastOpenKey, now.millisecondsSinceEpoch ~/ 1000);

    final installed = await getInstalledWidgetsInfo();
    if (wasPaused && installed.anyWidgetInstalled) await updateInstalledWidgets(installed);

    await flutterLocalNotificationsPlugin.cancel(id: _reminderId);
    final switchedOff = await HomeWidget.getWidgetData<bool>(_pauseOffKey) ?? false;
    if (!installed.anyWidgetInstalled || switchedOff) return;

    final modifier = await getNotificationChannelsModifiers();
    final channelId = 'Widgets ${modifier.channelIdModifier}';
    await flutterLocalNotificationsPlugin.zonedSchedule(
      id: _reminderId,
      title: 'Torn PDA',
      body: 'Open Torn PDA to keep your widgets updated',
      scheduledDate: tz.TZDateTime.from(now.add(widgetsReminderAfter), tz.local),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelId,
          channelDescription: 'Reminder to open the app so widgets keep updating',
          icon: 'notification_icon',
          color: Colors.grey,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  } catch (e, s) {
    log('Widgets last open: $e', name: 'WIDGETS', stackTrace: s);
  }
}
