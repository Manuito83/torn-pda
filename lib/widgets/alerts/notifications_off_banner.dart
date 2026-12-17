import 'package:app_settings/app_settings.dart';
import 'package:bot_toast/bot_toast.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/providers/notification_permission_controller.dart';

class NotificationsOffBanner extends StatefulWidget {
  final EdgeInsets padding;

  const NotificationsOffBanner({super.key, this.padding = EdgeInsets.zero});

  @override
  State<NotificationsOffBanner> createState() => _NotificationsOffBannerState();
}

class _NotificationsOffBannerState extends State<NotificationsOffBanner> {
  @override
  void initState() {
    super.initState();
    context.read<NotificationPermissionController>().refresh();
  }

  @override
  Widget build(BuildContext context) {
    if (!context.watch<NotificationPermissionController>().notificationsOff) return const SizedBox.shrink();

    final bool light = (DefaultTextStyle.of(context).style.color?.computeLuminance() ?? 1) < 0.5;
    final Color tone = light ? Colors.red[800]! : Colors.red[400]!;
    return Padding(
      padding: widget.padding,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: light ? 0.10 : 0.16),
          border: Border.all(color: tone.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(Icons.notifications_off_outlined, color: tone, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                "Notifications are off for Torn PDA in your phone settings",
                style: TextStyle(fontSize: 13, color: tone, fontWeight: FontWeight.w600),
              ),
            ),
            const TextButton(onPressed: openNotificationSettings, child: Text("Open settings")),
          ],
        ),
      ),
    );
  }
}

Future<void> openNotificationSettings() async {
  try {
    await AppSettings.openAppSettings(type: AppSettingsType.notification);
  } catch (_) {
    BotToast.showText(
      clickClose: true,
      text: "Could not open settings",
      textStyle: const TextStyle(fontSize: 14, color: Colors.white),
      contentColor: Colors.orange[900]!,
      duration: const Duration(seconds: 3),
    );
  }
}
