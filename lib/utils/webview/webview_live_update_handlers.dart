import 'dart:developer';
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:get/get.dart' show Get, Inst;
import 'package:torn_pda/models/webview/webview_live_update_request.dart';
import 'package:torn_pda/utils/live_activities/live_activity_bridge.dart';
import 'package:torn_pda/utils/live_activities/live_update_models.dart';

/// Android only
void addLiveUpdateHandlers({required InAppWebViewController webview}) {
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
        request = parseWebviewLiveUpdateRequest(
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

      final reasonCode = result.reason?.name.replaceAllMapped(RegExp('[A-Z]'), (match) => '_${match[0]}').toUpperCase();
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
