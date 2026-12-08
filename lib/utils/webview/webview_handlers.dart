// ignore: depend_on_referenced_packages
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:toastification/toastification.dart';
import 'package:get/get.dart' show Get, Inst;
import 'package:torn_pda/providers/chain_status_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/theme_provider.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/providers/quick_items_provider.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/main.dart';
import 'package:torn_pda/providers/userscripts_provider.dart';
import 'package:torn_pda/utils/live_activities/live_activity_bridge.dart';
import 'package:torn_pda/utils/live_activities/live_update_models.dart';
import 'package:torn_pda/utils/notification.dart';
import 'package:torn_pda/utils/script_storage.dart';
import 'package:torn_pda/utils/webview/webview_live_update_request.dart';
import 'package:torn_pda/utils/webview/webview_notification_helper.dart';
import 'package:torn_pda/utils/webview/webview_notification_payload.dart';
import 'package:torn_pda/utils/js_snippets/js_chain_web.dart';
import 'package:torn_pda/utils/js_snippets/js_chat_profile_icon.dart';
import 'package:torn_pda/utils/js_snippets/js_quick_items.dart';
import 'package:torn_pda/utils/city_shop_purchases.dart';
import 'package:url_launcher/url_launcher.dart';

class WebviewHandlers {
  static void addTabStateHandler({
    required InAppWebViewController webview,
    required WebViewProvider webViewProvider,
    required String tabUid,
  }) {
    webview.addJavaScriptHandler(
      handlerName: 'PDA_getTabState',
      callback: (JavaScriptHandlerFunctionData data) async {
        return {
          'uid': tabUid,
          'isActiveTab': webViewProvider.isTabUidActive(tabUid),
          'isWebViewVisible': webViewProvider.browserShowInForeground,
          'isOnScreen': webViewProvider.isTabUidOnScreen(tabUid),
        };
      },
    );
  }

  static void addTornPDACheckHandler({required InAppWebViewController webview}) {
    webview.addJavaScriptHandler(
      handlerName: 'isTornPDA',
      callback: (JavaScriptHandlerFunctionData data) async {
        return {'isTornPDA': true};
      },
    );
  }

  static void addCityShopPurchaseHandler({required InAppWebViewController webview}) {
    final purchases = CityShopPurchases();
    webview.addJavaScriptHandler(
      handlerName: 'PDA_cityShopPurchase',
      callback: (JavaScriptHandlerFunctionData data) async {
        if (data.args.isEmpty || data.args[0] is! Map) return;
        await purchases.report(data.args[0] as Map);
      },
    );
  }

  static void addCityMapHandler({
    required InAppWebViewController webview,
    required Future<void> Function(Object? action, {required bool isMainFrame}) onAction,
  }) {
    webview.addJavaScriptHandler(
      handlerName: 'PDA_cityMap',
      callback: (JavaScriptHandlerFunctionData data) async {
        await onAction(data.args.isEmpty ? null : data.args.first, isMainFrame: data.isMainFrame);
      },
    );
  }

  static void addPageReloadHandler({required InAppWebViewController webview}) {
    webview.addJavaScriptHandler(
      handlerName: 'reloadPage',
      callback: (JavaScriptHandlerFunctionData data) async {
        webview.reload();
      },
    );
  }

  /// Registers the Copy to Clipboard handler
  static void addCopyToClipboardHandler({required InAppWebViewController webview}) {
    webview.addJavaScriptHandler(
      handlerName: 'copyToClipboard',
      callback: (JavaScriptHandlerFunctionData data) {
        final args = data.args;
        String copy = args.toString();
        if (copy.startsWith("[")) {
          copy = copy.replaceFirst("[", "");
          copy = copy.substring(0, copy.length - 1);
        }
        Clipboard.setData(ClipboardData(text: copy));
      },
    );
  }

  /// Registers the Theme Change handler
  ///
  /// [setStateCallback]: Callback to update the UI
  static void addThemeChangeHandler({
    required InAppWebViewController webview,
    required void Function(VoidCallback fn) setStateCallback,
    required ThemeProvider themeProvider,
    required SettingsProvider settingsProvider,
  }) {
    webview.addJavaScriptHandler(
      handlerName: 'webThemeChange',
      callback: (JavaScriptHandlerFunctionData data) {
        final args = data.args;
        if (!settingsProvider.syncTornWebTheme) return;
        if (args.contains("dark")) {
          // Change to a dark theme only if currently in light mode.
          if (themeProvider.currentTheme == AppTheme.light) {
            if (settingsProvider.darkThemeToSyncFromWeb == "dark") {
              themeProvider.changeTheme = AppTheme.dark;
              log("Web theme changed to dark!");
            } else {
              themeProvider.changeTheme = AppTheme.extraDark;
              log("Web theme changed to extra dark!");
            }
          }
        } else if (args.contains("light")) {
          themeProvider.changeTheme = AppTheme.light;
          log("Web theme changed to light!");
        }
        // Triggers setstate via callback
        setStateCallback(() {
          SystemChrome.setSystemUIOverlayStyle(
            SystemUiOverlayStyle(
              statusBarColor: themeProvider.statusBar,
              systemNavigationBarColor: themeProvider.statusBar,
              systemNavigationBarIconBrightness: Brightness.light,
              statusBarIconBrightness: Brightness.light,
            ),
          );
        });
      },
    );
  }

  /// Registers Notification handlers
  static void addNotificationHandlers({
    required InAppWebViewController webview,
    required FlutterLocalNotificationsPlugin notificationsPlugin,
    required Function assessNotificationPermissions,
  }) {
    webview.addJavaScriptHandler(
      handlerName: 'scheduleNotification',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        if (args.isEmpty) {
          final errorMsg = 'No arguments provided for scheduleNotification';
          log('[PDA Handler Error] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }
        final params = args[0];
        List<String> missingParams = [];
        if (params['title'] == null) missingParams.add('title');
        if (params['id'] == null) missingParams.add('id');
        if (params['timestamp'] == null) missingParams.add('timestamp');

        if (missingParams.isNotEmpty) {
          final errorMsg = 'Missing required parameter(s): ${missingParams.join(', ')}';
          log('[PDA Handler Error] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        final id = params['id'];
        if (id is! int || id < 0 || id > 9999) {
          final errorMsg = 'Parameter "id" must be an integer between 0 and 9999';
          log('[PDA Handler Error] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        final timestamp = params['timestamp'];
        if (timestamp is! int || timestamp < DateTime.now().millisecondsSinceEpoch) {
          final errorMsg = 'Parameter "timestamp" must be a future Unix timestamp in milliseconds';
          log('[PDA Handler Error] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        final urlCallbackParam = params['urlCallback'];
        if (urlCallbackParam != null && urlCallbackParam is! String) {
          final errorMsg = 'Parameter "urlCallback" must be a string';
          log('[PDA Handler Error] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }
        final urlCallback = urlCallbackParam ?? '';

        final tagParam = params['tag'];
        if (tagParam != null && !WebviewNotificationPayload.isValidTag(tagParam)) {
          const errorMsg = 'Parameter "tag" ${WebviewNotificationPayload.tagFormatDescription}';
          log('[PDA Handler Error] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        // Combine timestamp and urlCallback in the payload using "##-88-##" as delimiter
        final combinedPayload = "$timestamp##-88-##$urlCallback";

        final result = await WebviewNotificationsHelper.scheduleJsNotification(
          title: params['title'],
          subtitle: params['subtitle'] ?? '',
          id: id,
          timestampMillis: timestamp,
          overwriteID: params['overwriteID'] ?? false,
          launchNativeToast: params['launchNativeToast'] ?? true,
          toastMessage: params['toastMessage'] ?? '',
          toastColor: params['toastColor'] ?? 'blue',
          toastDurationSeconds: params['toastDurationSeconds'] ?? 3,
          assessNotificationPermissions: assessNotificationPermissions,
          payload: combinedPayload,
          tag: tagParam,
        );

        if (result.startsWith('Error')) {
          log('[Notification Error] $result');
          return {'status': 'error', 'message': result};
        }

        log('[Notification Success] $result');
        return {'status': 'success', 'message': result};
      },
    );

    webview.addJavaScriptHandler(
      handlerName: 'cancelNotification',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        if (args.isEmpty || args[0]['id'] == null) {
          final errorMsg = 'Missing required parameter "id"';
          log('[PDA Handler Error] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        final int id = args[0]['id'];
        if (id < 0 || id > 9999) {
          final errorMsg = 'Parameter "id" must be between 0 and 9999';
          log('[PDA Handler Error] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        final int finalId = int.parse('$webviewNotificationIdPrefix$id');
        final pendingNotifications = await notificationsPlugin.pendingNotificationRequests();

        final exists = pendingNotifications.any((notif) => notif.id == finalId);
        if (!exists) {
          final errorMsg = 'Notification with ID $id does not exist';
          log('[Notification Cancel Error] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        await notificationsPlugin.cancel(id: finalId);
        final successMsg = 'Notification with ID $id cancelled successfully';
        log('[Notification Cancel Success] $successMsg');
        return {'status': 'success', 'message': successMsg};
      },
    );

    webview.addJavaScriptHandler(
      handlerName: 'getNotification',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        if (args.isEmpty || args[0]['id'] == null) {
          final errorMsg = 'Missing required parameter "id"';
          log('[PDA Handler Error] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        final int id = args[0]['id'];
        if (id < 0 || id > 9999) {
          final errorMsg = 'Parameter "id" must be between 0 and 9999';
          log('[PDA Handler Error] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        final int finalId = int.parse('$webviewNotificationIdPrefix$id');
        final pendingNotifications = await notificationsPlugin.pendingNotificationRequests();

        final notif = pendingNotifications.firstWhereOrNull((notif) => notif.id == finalId);

        if (notif == null) {
          final errorMsg = 'Notification with ID $id does not exist';
          log('[Notification Query] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        // Split the payload using the "##-88-##" delimiter to extract the timestamp, URL and tag
        final payload = WebviewNotificationPayload.parse(notif.payload);
        final timestampMillis = payload?.timestampMillis ?? 0;
        final urlCallback = payload?.url ?? '';

        final successMsg = 'Notification with ID $id found';
        log('[Notification Query] $successMsg');
        return {
          'status': 'success',
          'message': successMsg,
          'data': {
            'id': id,
            'timestamp': timestampMillis,
            'title': notif.title,
            'body': notif.body,
            'tag': payload?.tag,
            'urlCallback': urlCallback.isEmpty ? null : urlCallback,
          },
        };
      },
    );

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
        if (tagParam != null && !WebviewNotificationPayload.isValidTag(tagParam)) {
          const errorMsg = 'Parameter "tag" ${WebviewNotificationPayload.tagFormatDescription}';
          log('[PDA Handler Error] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        final pending = await notificationsPlugin.pendingNotificationRequests();
        final notifications = WebviewNotificationPayload.filterPending(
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
        final tagParam = params is Map ? params['tag'] : null;
        if (!WebviewNotificationPayload.isValidTag(tagParam)) {
          const errorMsg = 'Missing or invalid parameter "tag": it ${WebviewNotificationPayload.tagFormatDescription}';
          log('[PDA Handler Error] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        final pending = await notificationsPlugin.pendingNotificationRequests();
        final matching = WebviewNotificationPayload.filterPending(
          pending.map((n) => (pluginId: n.id, title: n.title, body: n.body, payload: n.payload)),
          prefix: webviewNotificationIdPrefix,
          tag: tagParam,
        );

        for (final notif in matching) {
          await notificationsPlugin.cancel(notif.pluginId);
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

    webview.addJavaScriptHandler(
      handlerName: 'setAlarm',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        if (args.isEmpty || args[0]['timestamp'] == null) {
          const errorMsg = 'Missing required parameter: timestamp';
          log('[Alarm Handler] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        final result = await WebviewNotificationsHelper.setWebviewAlarm(
          timestampMillis: args[0]['timestamp'],
          vibrate: args[0]['vibrate'] ?? true,
          sound: args[0]['sound'] ?? true,
          message: args[0]['message'] ?? 'TORN PDA Alarm',
          logicalId: args[0]['id']?.toString(),
        );

        if (result.startsWith('Error')) {
          log('[Alarm Handler Error] $result');
          return {'status': 'error', 'message': result};
        }

        log('[Alarm Handler Success] $result');
        return {'status': 'success', 'message': result};
      },
    );

    webview.addJavaScriptHandler(
      handlerName: 'setTimer',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        if (!Platform.isAndroid) {
          const errorMsg = 'Error: Timers are only supported on Android';
          log('[Timer Handler] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        if (args.isEmpty || args[0]['seconds'] == null) {
          const errorMsg = 'Missing required parameter: seconds';
          log('[Timer Handler] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        final result = await WebviewNotificationsHelper.setAndroidTimer(
          seconds: args[0]['seconds'],
          message: args[0]['message'] ?? 'TORN PDA Timer',
        );

        if (result.startsWith('Error')) {
          log('[Timer Handler Error] $result');
          return {'status': 'error', 'message': result};
        }

        log('[Timer Handler Success] $result');
        return {'status': 'success', 'message': result};
      },
    );

    webview.addJavaScriptHandler(
      handlerName: 'getPlatform',
      callback: (JavaScriptHandlerFunctionData data) async {
        String platform;
        if (Platform.isAndroid) {
          platform = 'Android';
        } else if (Platform.isIOS) {
          platform = 'iOS';
        } else if (Platform.isWindows) {
          platform = 'Windows';
        } else {
          platform = 'Unknown';
        }
        log('[JS Handler] Platform queried: $platform');
        return {'status': 'success', 'platform': platform};
      },
    );
  }

  /// Registers the Live Update handlers (Android only)
  static void addLiveUpdateHandlers({required InAppWebViewController webview}) {
    webview.addJavaScriptHandler(
      handlerName: 'startLiveUpdate',
      callback: (JavaScriptHandlerFunctionData data) async {
        if (!Platform.isAndroid) {
          const errorMsg = 'Error: Live Updates from scripts are only supported on Android';
          log('[Live Update Handler] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        final WebviewLiveUpdateRequest request;
        try {
          request = WebviewLiveUpdateRequest.parse(
            data.args.isEmpty ? null : data.args[0],
            nowMillis: DateTime.now().millisecondsSinceEpoch,
          );
        } on FormatException catch (e) {
          log('[Live Update Handler Error] ${e.message}');
          return {'status': 'error', 'message': e.message};
        }

        final result = await Get.find<LiveActivityBridgeController>().startScriptActivity(
          arguments: request.toNativeArguments(),
        );

        if (result.isSuccess) {
          final state = result.status.name;
          log('[Live Update Handler] Live Update $state');
          return {
            'status': 'success',
            'message': 'Live Update $state',
            'data': {'state': state},
          };
        }

        final reasonCode = result.reason?.name
            .replaceAllMapped(RegExp('[A-Z]'), (match) => '_${match[0]}')
            .toUpperCase();
        final errorMsg = result.status == LiveUpdateRequestStatus.unsupported
            ? 'Live Update not available: ${reasonCode ?? 'UNKNOWN'}'
            : 'Error: ${result.errorMessage ?? 'Live Update could not be shown'}';
        log('[Live Update Handler Error] $errorMsg');
        return {'status': 'error', 'message': errorMsg};
      },
    );

    webview.addJavaScriptHandler(
      handlerName: 'endLiveUpdate',
      callback: (JavaScriptHandlerFunctionData data) async {
        if (!Platform.isAndroid) {
          const errorMsg = 'Error: Live Updates from scripts are only supported on Android';
          log('[Live Update Handler] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        final result = await Get.find<LiveActivityBridgeController>().endScriptActivity();
        if (!result.success) {
          final errorMsg = 'Error: ${result.errorMessage ?? 'Live Update could not be ended'}';
          log('[Live Update Handler Error] $errorMsg');
          return {'status': 'error', 'message': errorMsg};
        }

        return {'status': 'success', 'message': 'Live Update ended'};
      },
    );
  }

  /// Registers the Loadout Change handler
  ///
  /// [reloadCallback]: Callback to trigger reload action in web
  static void addLoadoutChangeHandler({required InAppWebViewController webview}) {
    webview.addJavaScriptHandler(
      handlerName: 'loadoutChangeHandler',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        if (args.isNotEmpty) {
          final String message = args[0];
          if (message.contains("equippedSet")) {
            final regex = RegExp(r'"equippedSet":(\d)');
            final match = regex.firstMatch(message);
            if (match != null) {
              final loadout = match.group(1);
              BotToast.showText(
                text: "Loadout $loadout activated!",
                textStyle: const TextStyle(fontSize: 14, color: Colors.white),
                contentColor: Colors.blue[600]!,
                duration: const Duration(seconds: 1),
                contentPadding: const EdgeInsets.all(10),
              );
              return;
            }
          }
        }
        BotToast.showText(
          text: "There was a problem activating the loadout, are you already using it?",
          textStyle: const TextStyle(fontSize: 14, color: Colors.white),
          contentColor: Colors.red[600]!,
          contentPadding: const EdgeInsets.all(10),
        );
      },
    );
  }

  /// Registers the Script API handlers for HTTP GET, POST, PUT, DELETE, PATCH and JavaScript evaluation
  static void addScriptApiHandlers({required InAppWebViewController webview}) {
    // HTTP GET Handler
    webview.addJavaScriptHandler(
      handlerName: 'PDA_httpGet',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        final http.Response resp = await http.get(WebUri(args[0]), headers: Map<String, String>.from(args[1]));
        return _makeScriptApiResponse(resp);
      },
    );

    // HTTP POST Handler
    webview.addJavaScriptHandler(
      handlerName: 'PDA_httpPost',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        Object? body = args[2];
        if (body is Map<String, dynamic>) {
          body = Map<String, String>.from(body);
        }
        final http.Response resp = await http.post(
          WebUri(args[0]),
          headers: Map<String, String>.from(args[1]),
          body: body,
        );
        return _makeScriptApiResponse(resp);
      },
    );

    // HTTP PUT Handler
    webview.addJavaScriptHandler(
      handlerName: 'PDA_httpPut',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        Object? body = args[2];
        if (body is Map<String, dynamic>) {
          body = Map<String, String>.from(body);
        }
        final http.Response resp = await http.put(
          WebUri(args[0]),
          headers: Map<String, String>.from(args[1]),
          body: body,
        );
        return _makeScriptApiResponse(resp);
      },
    );

    // HTTP DELETE Handler
    webview.addJavaScriptHandler(
      handlerName: 'PDA_httpDelete',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        final http.Response resp = await http.delete(WebUri(args[0]), headers: Map<String, String>.from(args[1]));
        return _makeScriptApiResponse(resp);
      },
    );

    // HTTP PATCH Handler
    webview.addJavaScriptHandler(
      handlerName: 'PDA_httpPatch',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        Object? body = args[2];
        if (body is Map<String, dynamic>) {
          body = Map<String, String>.from(body);
        }
        final http.Response resp = await http.patch(
          WebUri(args[0]),
          headers: Map<String, String>.from(args[1]),
          body: body,
        );
        return _makeScriptApiResponse(resp);
      },
    );

    // Evaluate JavaScript Handler
    webview.addJavaScriptHandler(
      handlerName: 'PDA_evaluateJavascript',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        webview.evaluateJavascript(source: args[0]);
        return;
      },
    );

    // Native per-script storage (PDA_storage)
    webview.addJavaScriptHandler(
      handlerName: 'PDA_storage',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        final sid = args[0] as String;
        final method = args[1] as String;
        final payload = args.length > 2 && args[2] is Map
            ? Map<String, dynamic>.from(args[2] as Map)
            : <String, dynamic>{};
        final result = await ScriptStorage.handle(sid, method, payload);
        final error = result['error'];
        if (result['ok'] == false && (error == 'QuotaExceeded' || error == 'GlobalQuotaExceeded')) {
          _showStorageQuotaToast(sid, isGlobal: error == 'GlobalQuotaExceeded');
        }
        return result;
      },
    );

    // GM (localStorage) quota exhausted, debug only
    webview.addJavaScriptHandler(
      handlerName: 'PDA_gmStorageQuota',
      callback: (JavaScriptHandlerFunctionData data) {
        final key = data.args.isNotEmpty ? (data.args[0]?.toString() ?? "") : "";
        logToUser("GM storage full (browser localStorage), '$key' was not saved", duration: 5);
      },
    );

    // Last one: true means the above exist
    webview.addJavaScriptHandler(
      handlerName: 'PDA_handlersReady',
      callback: (JavaScriptHandlerFunctionData data) => true,
    );
  }

  static void addTornChatCacheTrimHandler({
    required InAppWebViewController webview,
    required WebViewProvider webViewProvider,
  }) {
    webview.addJavaScriptHandler(
      handlerName: 'PDA_tornChatCacheTrimmed',
      callback: (JavaScriptHandlerFunctionData data) {
        final args = data.args;
        final int totalBytes = args.isNotEmpty && args[0] is num ? (args[0] as num).toInt() : 0;
        final int freedBytes = args.length > 1 && args[1] is num ? (args[1] as num).toInt() : 0;
        final int limitMb = args.length > 2 && args[2] is num ? (args[2] as num).toInt() : 0;
        final String reason = args.length > 3 ? (args[3]?.toString() ?? "") : "";

        webViewProvider.recordTornChatCacheTrim(freedBytes);

        analytics?.logEvent(
          name: 'torn_chat_cache_trimmed',
          parameters: {
            'total_kb': totalBytes ~/ 1024,
            'freed_kb': freedBytes ~/ 1024,
            'limit_mb': limitMb,
            'reason': const {'chat', 'safety'}.contains(reason) ? reason : 'other',
          },
        );
      },
    );
  }

  static void addChatProfileIconHandler({
    required InAppWebViewController webview,
    required bool Function(Object? userId) onClick,
  }) {
    webview.addJavaScriptHandler(
      handlerName: chatProfileIconHandler,
      callback: (JavaScriptHandlerFunctionData data) {
        try {
          return onClick(data.args.isEmpty ? null : data.args.first);
        } catch (_) {
          return false;
        }
      },
    );
  }

  static void addChainWebHandler({
    required InAppWebViewController webview,
    required bool Function() onScreen,
    void Function(Object? raw)? onReading,
  }) {
    webview.addJavaScriptHandler(
      handlerName: chainWebHandler,
      callback: (JavaScriptHandlerFunctionData data) {
        final raw = data.args.isEmpty ? null : data.args.first;
        onReading?.call(raw);
        if (raw == null || !Get.isRegistered<ChainStatusController>()) return;
        Get.find<ChainStatusController>().applyWebChain(raw, onScreen: onScreen);
      },
    );
  }

  static void addLocalStorageMeasuredHandler({
    required InAppWebViewController webview,
    required WebViewProvider webViewProvider,
  }) {
    webview.addJavaScriptHandler(
      handlerName: 'PDA_localStorageMeasured',
      callback: (JavaScriptHandlerFunctionData data) {
        final args = data.args;
        final int totalBytes = args.isNotEmpty && args[0] is num ? (args[0] as num).toInt() : 0;
        final int chatBytes = args.length > 1 && args[1] is num ? (args[1] as num).toInt() : 0;
        final List<dynamic> topKeysRaw = args.length > 2 && args[2] is List ? args[2] as List : const [];

        final String topKeysStr = topKeysRaw.map((e) {
          final Map keyMap = e is Map ? e : const {};
          final String name = (keyMap['n'] ?? '').toString();
          final int bytes = keyMap['b'] is num ? (keyMap['b'] as num).toInt() : 0;
          return '$name:${bytes ~/ 1024}';
        }).join(', ');

        webViewProvider.recordLocalStorageMeasurement(
          totalBytes: totalBytes,
          chatBytes: chatBytes,
          topKeys: topKeysStr,
        );
      },
    );
  }

  static DateTime? _lastQuotaToast;

  static void _showStorageQuotaToast(String sid, {required bool isGlobal}) {
    // Throttle
    final now = DateTime.now();
    if (_lastQuotaToast != null && now.difference(_lastQuotaToast!) < const Duration(seconds: 60)) return;
    _lastQuotaToast = now;

    String? name;
    final ctx = navigatorKey.currentContext;
    if (ctx != null) {
      try {
        name = ctx.read<UserScriptsProvider>().userScriptList.firstWhereOrNull((s) => s.storageId == sid)?.name;
      } catch (_) {}
    }
    final who = (name != null && name.isNotEmpty) ? '"$name"' : "A userscript";
    final text = isGlobal
        ? "$who hit the global storage limit. Some data was not saved."
        : "$who reached its storage limit. Raise it in the script's settings.";
    BotToast.showText(
      text: text,
      align: const Alignment(0, 0.85),
      contentColor: Colors.orange.shade900,
      textStyle: const TextStyle(fontSize: 14, color: Colors.white),
      contentPadding: const EdgeInsets.all(12),
      duration: const Duration(seconds: 5),
      clickClose: true,
    );
  }

  /// Helper method to create a Script API response similar to GM_xmlHttpRequest()
  static Map<String, dynamic> _makeScriptApiResponse(http.Response resp) {
    return {
      'status': resp.statusCode,
      'statusText': resp.reasonPhrase,
      'responseText': resp.body,
      'responseHeaders': resp.headers.keys.map((key) => '$key: ${resp.headers[key]}').join("\r\n"),
    };
  }

  /// Registers a Toast Handler that shows a toast message using BotToast
  static void addToastHandler({required InAppWebViewController webview}) {
    webview.addJavaScriptHandler(
      handlerName: 'showToast',
      callback: (JavaScriptHandlerFunctionData data) {
        final args = data.args;
        final params = args.isNotEmpty && args[0] is Map ? args[0] as Map : {};

        final String? text = params['text'] as String?;
        if (text == null || text.trim().isEmpty) {
          log('Toast Handler: No message provided, toast aborted');
          return {'status': 'error', 'message': 'Toast requires a non-empty "text" parameter'};
        }

        final bool clickClose = params['clickClose'] is bool ? params['clickClose'] as bool : false;
        final int seconds = params['seconds'] is int ? params['seconds'] as int : 3;

        final bgColorMap = params['bgColor'] is Map ? params['bgColor'] as Map : null;
        final textColorMap = params['textColor'] is Map ? params['textColor'] as Map : null;

        final bgColor = bgColorMap != null
            ? Color.fromARGB(bgColorMap['a'] ?? 255, bgColorMap['r'] ?? 0, bgColorMap['g'] ?? 0, bgColorMap['b'] ?? 255)
            : Colors.blue;

        final textColor = textColorMap != null
            ? Color.fromARGB(
                textColorMap['a'] ?? 255,
                textColorMap['r'] ?? 255,
                textColorMap['g'] ?? 255,
                textColorMap['b'] ?? 255,
              )
            : Colors.white;

        BotToast.showText(
          clickClose: clickClose,
          text: text,
          textStyle: TextStyle(fontSize: 14, color: textColor),
          contentColor: bgColor,
          duration: Duration(seconds: seconds),
          contentPadding: const EdgeInsets.all(10),
        );

        return {'status': 'success', 'message': 'Toast displayed successfully'};
      },
    );
  }

  /// Registers a handler to launch external applications via a URL
  static void addLaunchIntentHandler({required InAppWebViewController webview}) {
    webview.addJavaScriptHandler(
      handlerName: 'launchIntent',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        if (args.isEmpty || args[0] is! String || (args[0] as String).isEmpty) {
          log('[launchIntent Handler] Error: No URL provided');
          return {'success': false, 'error': 'A non-empty URL string must be provided'};
        }

        final String urlToLaunch = args[0];
        final Uri? uri = Uri.tryParse(urlToLaunch);

        if (uri == null) {
          log('[launchIntent Handler] Error: Could not parse URL: $urlToLaunch');
          return {'success': false, 'error': 'Invalid URL format'};
        }

        try {
          final bool success = await launchUrl(uri, mode: LaunchMode.platformDefault);

          if (!success) {
            toastification.show(
              closeOnClick: true,
              type: ToastificationType.error,
              alignment: Alignment.bottomCenter,
              autoCloseDuration: const Duration(seconds: 10),
              title: const Text("There was an error launching native application!", maxLines: 10),
            );
            return {'success': false, 'error': 'The application could not be launched'};
          }

          return {'success': true};
        } catch (e) {
          log('[launchIntent Handler] Exception launching URL: $urlToLaunch. Error: $e');
          toastification.show(
            closeOnClick: true,
            type: ToastificationType.error,
            alignment: Alignment.bottomCenter,
            autoCloseDuration: const Duration(seconds: 10),
            title: const Text("There was an error launching native application!", maxLines: 10),
          );
          return {'success': false, 'error': e.toString()};
        }
      },
    );
  }

  static void addExitFullScreenHandler({
    required InAppWebViewController webview,
    required Function() exitFullScreenCallback,
  }) {
    webview.addJavaScriptHandler(
      handlerName: 'tornPDAExitFullScreen',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        try {
          if (args.isNotEmpty && args[0] == 'exit') {
            exitFullScreenCallback();
            return {'success': true};
          }
          return {'success': false, 'error': 'Invalid command'};
        } catch (e) {
          return {'success': false, 'error': e.toString()};
        }
      },
    );
  }

  static void addShareFileHandler({required InAppWebViewController webview, required BuildContext context}) {
    webview.addJavaScriptHandler(
      handlerName: 'shareFile',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        try {
          if (args.isEmpty || args[0] is! Map) {
            return {'status': 'error', 'message': 'Invalid arguments'};
          }
          final params = args[0] as Map;
          final String? base64Data = params['base64Data'];
          final String? fileName = params['fileName'];

          if (base64Data == null || fileName == null) {
            return {'status': 'error', 'message': 'Missing base64Data or fileName'};
          }

          // Remove header if present (e.g., "data:text/csv;base64,")
          String cleanBase64 = base64Data;
          if (base64Data.contains(',')) {
            cleanBase64 = base64Data.split(',').last;
          }

          final bytes = base64Decode(cleanBase64);
          final tempDir = await getTemporaryDirectory();
          final file = File('${tempDir.path}/$fileName');
          await file.writeAsBytes(bytes);

          await SharePlus.instance.share(
            ShareParams(
              files: [XFile(file.path)],
              sharePositionOrigin: Rect.fromLTWH(
                0,
                0,
                MediaQuery.of(context).size.width,
                MediaQuery.of(context).size.height / 2,
              ),
            ),
          );

          return {'status': 'success', 'message': 'File shared successfully'};
        } catch (e) {
          BotToast.showText(text: "Script share file error: $e");
          log('[Share File Error] $e');
          return {'status': 'error', 'message': e.toString()};
        }
      },
    );
  }

  static void addQuickItemPickerHandler({
    required InAppWebViewController webview,
    required QuickItemsProvider quickItemsProvider,
    required SettingsProvider settingsProvider,
  }) {
    webview.addJavaScriptHandler(
      handlerName: 'quickItemPicker',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        if (args.isEmpty || args[0] is! Map) {
          return {'status': 'error', 'message': 'Invalid arguments'};
        }

        final Map payload = args[0] as Map;
        final int? itemNumber = int.tryParse('${payload['item']}');
        final String instanceId = payload['instanceId']?.toString() ?? '';

        if (itemNumber == null) {
          return {'status': 'error', 'message': 'Missing item number'};
        }

        final qtyRaw = payload['qty'];
        final int? quantity = qtyRaw is int
            ? qtyRaw
            : qtyRaw is num
            ? qtyRaw.toInt()
            : null;

        final equipData = QuickItemEquipScanData(
          instanceId: instanceId,
          quantity: quantity,
          name: payload['name'] as String?,
          category: payload['category'] as String?,
          equipped: payload['equipped'] as bool?,
          damage: payload['damage'] is num ? (payload['damage'] as num).toDouble() : null,
          accuracy: payload['accuracy'] is num ? (payload['accuracy'] as num).toDouble() : null,
          defense: payload['defense'] is num ? (payload['defense'] as num).toDouble() : null,
          armoryId: payload['armoryId']?.toString(),
          rowKey: payload['rowKey']?.toString(),
          loaned: payload['loaned'] == true,
        );

        final result = quickItemsProvider.addPickedItem(itemNumber: itemNumber, data: equipData);

        switch (result) {
          case AddPickedItemResult.added:
            BotToast.showText(
              text: '${equipData.name ?? 'Item'} added to quick items',
              textStyle: const TextStyle(fontSize: 14, color: Colors.white),
              contentColor: Colors.green[700]!,
              duration: const Duration(seconds: 3),
              contentPadding: const EdgeInsets.all(12),
            );

            // Trigger a single item verification immediately after adding
            // (guarded by Remote Config kill switch and user inventory toggle)
            if (settingsProvider.quickItemsInventoryCheckEnabled &&
                !quickItemsProvider.hideInventoryCount &&
                equipData.name != null &&
                equipData.name!.isNotEmpty) {
              try {
                webview.evaluateJavascript(source: quickItemsMassCheckJS([equipData.name!]));
              } catch (_) {}
            }

            return {'status': 'success'};
          case AddPickedItemResult.duplicate:
            BotToast.showText(
              text: '${equipData.name ?? 'Item'} is already in quick items',
              textStyle: const TextStyle(fontSize: 14, color: Colors.white),
              contentColor: Colors.orange[700]!,
              duration: const Duration(seconds: 3),
              contentPadding: const EdgeInsets.all(12),
            );
            return {'status': 'duplicate'};
          case AddPickedItemResult.missing:
            BotToast.showText(
              text: 'Item not in Torn catalog, not added',
              textStyle: const TextStyle(fontSize: 14, color: Colors.white),
              contentColor: Colors.red[700]!,
              duration: const Duration(seconds: 3),
              contentPadding: const EdgeInsets.all(12),
            );
            return {'status': 'missing'};
        }
      },
    );

    webview.addJavaScriptHandler(
      handlerName: 'quickItemMassUpdate',
      callback: (JavaScriptHandlerFunctionData data) async {
        final args = data.args;
        // Kill switch: ignore inventory updates when disabled via Remote Config or user toggle
        if (!settingsProvider.quickItemsInventoryCheckEnabled) return;
        if (quickItemsProvider.hideInventoryCount) return;

        if (args.isEmpty || args[0] is! Map) return;
        final payload = args[0] as Map;
        final originalName = payload['originalName'] as String?;
        final foundName = payload['foundName'] as String?;
        final qty = payload['qty'] is int ? payload['qty'] as int : int.tryParse('${payload['qty']}');
        final rowKey = payload['rowKey'] as String?;

        // log('[QuickItemMassUpdate] DEBUG: Received $originalName -> found: $foundName, qty: $qty, rowKey: $rowKey');

        bool? isGrouped;
        if (rowKey != null && rowKey.isNotEmpty) {
          if (rowKey.startsWith('g')) {
            isGrouped = true;
          } else if (rowKey.startsWith('u')) {
            isGrouped = false;
          }
        }

        // log('[QuickItemMassUpdate] DEBUG: Derived isGrouped: $isGrouped');

        if (originalName != null && foundName != null) {
          if (originalName.trim().toLowerCase() == foundName.trim().toLowerCase()) {
            quickItemsProvider.updateItemFromMassCheck(
              originalName: originalName,
              qty: qty,
              isGrouped: isGrouped,
              loaned: payload['loaned'] == true,
            );
          }
        }
      },
    );
  }
}
