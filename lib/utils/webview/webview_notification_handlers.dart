import 'dart:developer';

// ignore: depend_on_referenced_packages
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:torn_pda/models/webview/webview_notification_payload.dart';
import 'package:torn_pda/utils/notification.dart';

void addNotificationListHandlers({
  required InAppWebViewController webview,
  required FlutterLocalNotificationsPlugin notificationsPlugin,
}) {
  webview.addJavaScriptHandler(
    handlerName: 'getNotifications',
    callback: (JavaScriptHandlerFunctionData data) async {
      final params = data.args.isNotEmpty ? data.args[0] : null;
      if (params != null && params is! Map) {
        const errorMsg = 'Parameters must be passed as an object';
        log('[PDA Handler Error] $errorMsg');
        return {'status': 'error', 'message': errorMsg};
      }
      final tagParam = params is Map ? params['tag'] : null;
      if (tagParam != null && !isValidWebviewNotificationTag(tagParam)) {
        const errorMsg = 'Parameter "tag" $webviewNotificationTagFormat';
        log('[PDA Handler Error] $errorMsg');
        return {'status': 'error', 'message': errorMsg};
      }

      final pending = await notificationsPlugin.pendingNotificationRequests();
      final notifications = filterPendingWebviewNotifications(
        pending.map((n) => (pluginId: n.id, title: n.title, body: n.body, payload: n.payload)),
        prefix: webviewNotificationIdPrefix,
        tag: tagParam,
      );

      final successMsg = '${notifications.length} notification(s) found';
      log('[Notification Query] $successMsg');
      return {'status': 'success', 'message': successMsg, 'data': notifications.map((n) => n.toJson()).toList()};
    },
  );

  webview.addJavaScriptHandler(
    handlerName: 'cancelNotifications',
    callback: (JavaScriptHandlerFunctionData data) async {
      final params = data.args.isNotEmpty ? data.args[0] : null;
      if (params != null && params is! Map) {
        const errorMsg = 'Parameters must be passed as an object';
        log('[PDA Handler Error] $errorMsg');
        return {'status': 'error', 'message': errorMsg};
      }
      final tagParam = params is Map ? params['tag'] : null;
      if (!isValidWebviewNotificationTag(tagParam)) {
        const errorMsg = 'Missing or invalid parameter "tag": it $webviewNotificationTagFormat';
        log('[PDA Handler Error] $errorMsg');
        return {'status': 'error', 'message': errorMsg};
      }

      final pending = await notificationsPlugin.pendingNotificationRequests();
      final matching = filterPendingWebviewNotifications(
        pending.map((n) => (pluginId: n.id, title: n.title, body: n.body, payload: n.payload)),
        prefix: webviewNotificationIdPrefix,
        tag: tagParam,
      );

      for (final notif in matching) {
        await notificationsPlugin.cancel(id: notif.pluginId);
      }

      final successMsg = '${matching.length} notification(s) with tag "$tagParam" cancelled';
      log('[Notification Cancel Success] $successMsg');
      return {
        'status': 'success',
        'message': successMsg,
        'data': {'cancelled': matching.length},
      };
    },
  );
}
