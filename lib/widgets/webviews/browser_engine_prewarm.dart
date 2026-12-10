import 'dart:async';
import 'dart:io';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:provider/provider.dart';
import 'package:torn_pda/providers/settings_provider.dart';

/// Warms the Android WebView engine right before the first real browser webview is built
/// The first bridge-enabled webview of a cold process can race Chromium's browser startup: registering
/// document-start scripts before startup completes throws "Must be started before we block!" and the
/// platform view create fails (#2843, blank webview)
class BrowserEnginePrewarmController {
  BrowserEnginePrewarmController._();
  static final BrowserEnginePrewarmController instance = BrowserEnginePrewarmController._();

  final ValueNotifier<bool> shouldMount = ValueNotifier<bool>(false);
  Completer<void>? _loaded;
  bool _loadStopped = false;

  // Not set by the ensureWarm timeout
  bool get loadStopped => _loadStopped;

  void unmount() => shouldMount.value = false;

  /// Completes when the engine is warm (the prewarm finished loading about:blank). Never holds the
  /// browser open for longer than [timeout].
  Future<void> ensureWarm({Duration timeout = const Duration(seconds: 5)}) {
    if (_loaded != null) return _loaded!.future;
    final completer = Completer<void>();
    _loaded = completer;
    // Mutating the notifier during build would drop the rebuild in release; defer out of the build
    Future.microtask(() => shouldMount.value = true);
    Timer(timeout, () {
      if (completer.isCompleted) return;
      try {
        if (!Platform.isWindows) {
          FirebaseCrashlytics.instance.recordError("Prewarm ensureWarm timeout", null, fatal: false);
        }
      } catch (_) {}
      completer.complete();
    });
    return completer.future;
  }

  void _onLoadStop() {
    _loadStopped = true;
    if (_loaded != null && !_loaded!.isCompleted) _loaded!.complete();
  }
}

/// Settings of the prewarm webview
///
/// No hybrid composition: while a hybrid composition view is in the scene, Flutter rasterizes on the
/// Android main thread and composites through the view hierarchy, so every screen scrolls slower.
/// The prewarm stays mounted behind the app, so it would keep that mode on everywhere.
@visibleForTesting
InAppWebViewSettings prewarmSettings({required bool useOnRenderProcessGone}) => InAppWebViewSettings(
  javaScriptBridgeEnabled: false,
  transparentBackground: true,
  useOnRenderProcessGone: useOnRenderProcessGone,
  useHybridComposition: false,
);

/// Mounted once at the app root
class BrowserEnginePrewarm extends StatelessWidget {
  const BrowserEnginePrewarm({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Platform.isAndroid) return const SizedBox.shrink();
    final allowed = context.select<SettingsProvider, bool>((s) => s.browserEnginePrewarmRemoteConfigAllowed);
    if (!allowed) return const SizedBox.shrink();
    final renderGoneAllowed = context.select<SettingsProvider, bool>(
      (s) => s.browserRenderProcessGoneRemoteConfigAllowed,
    );
    final unmountAfterLoad = context.select<SettingsProvider, bool>(
      (s) => s.browserEnginePrewarmUnmountAfterLoadRemoteConfigAllowed,
    );
    final controller = BrowserEnginePrewarmController.instance;
    // Covers the flag arriving from RC after the load already finished
    if (unmountAfterLoad && controller.loadStopped && controller.shouldMount.value) {
      Future.microtask(controller.unmount);
    }
    return ValueListenableBuilder<bool>(
      valueListenable: controller.shouldMount,
      builder: (context, mount, _) {
        if (!mount) return const SizedBox.shrink();
        return SizedBox(
          width: 1,
          height: 1,
          child: InAppWebView(
            initialUrlRequest: URLRequest(url: WebUri("about:blank")),
            initialSettings: prewarmSettings(useOnRenderProcessGone: renderGoneAllowed),
            onLoadStop: (c, u) {
              controller._onLoadStop();
              if (unmountAfterLoad) controller.unmount();
            },
          ),
        );
      },
    );
  }
}
