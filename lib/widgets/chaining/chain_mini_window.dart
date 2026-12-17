import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:torn_chat/chat_engine.dart';
import 'package:torn_pda/main.dart' show navigatorKey;
import 'package:torn_pda/providers/chain_status_controller.dart';
import 'package:torn_pda/providers/pip_controller.dart';
import 'package:torn_pda/providers/settings_provider.dart';
import 'package:torn_pda/providers/webview_provider.dart';
import 'package:torn_pda/utils/js_snippets/js_chain_web.dart';
import 'package:torn_pda/utils/torn_web.dart';
import 'package:torn_pda/utils/webview/webview_handlers.dart';
import 'package:torn_pda/widgets/chat/native_chat.dart';
import 'package:torn_pda/widgets/webviews/browser_engine_prewarm.dart';
import 'package:torn_pda/widgets/webviews/webview_stackview.dart';

const String chainMiniUrl = 'https://www.torn.com/factions.php?step=your#/war/chain';

// Lightest page with the sidebar bars
const String _barsPageUrl = 'https://www.torn.com/calendar.php';

// Torn hides the timer below 785 px
const String _viewportScript = r'''
(function () {
  var c = 'width=1000';
  function wide(m) {
    if (m.content !== c) m.content = c;
  }
  var mine = document.createElement('meta');
  mine.name = 'viewport';
  wide(mine);
  document.documentElement.appendChild(mine);
  var obs = new MutationObserver(function () {
    document.querySelectorAll('meta[name="viewport"]').forEach(wide);
  });
  obs.observe(document.documentElement, {
    subtree: true,
    childList: true,
    attributes: true,
    attributeFilter: ['content'],
  });
  window.addEventListener('load', function () {
    obs.disconnect();
  });
})();
''';

const String _isolateScript = r'''
(function () {
  if (window.__pdaChainMini) return window.__pdaChainMini();
  var BAR = 'a[class*="chainBar___"]';
  var base = document.createElement('style');
  base.textContent =
    'html, body { background: #1e1e1e !important; overflow: hidden !important; }' +
    'body * { visibility: hidden !important; }' +
    BAR + ', ' + BAR + ' * { visibility: visible !important; }' +
    BAR + ' { position: fixed !important; left: 0 !important; margin: 0 !important; z-index: 2147483647 !important; }';
  var fitted = document.createElement('style');
  (document.head || document.documentElement).append(base, fitted);
  var natural = 0;
  var tries = 0;
  function fit() {
    var b = document.querySelector(BAR);
    if (!b) {
      if (tries++ < 60) setTimeout(fit, 300);
      return;
    }
    if (!natural) natural = b.offsetHeight || 20;
    // Room for "1234 / 2500 (04:59)"
    var z = Math.min(innerHeight / natural, innerWidth / 155);
    var top = Math.max(0, (innerHeight - natural * z) / 2) / z;
    fitted.textContent = BAR + ' { width: ' + innerWidth / z + 'px !important; top: ' + top +
      'px !important; zoom: ' + z + ' !important; box-sizing: border-box !important; }';
  }
  window.addEventListener('resize', fit);
  window.__pdaChainMini = fit;
  fit();
})();
''';

enum _MiniState { loading, live, reload }

bool chainMiniHiddenByBrowser(BuildContext context) =>
    context.select<WebViewProvider?, bool>((w) => w?.browserShowInForeground ?? false);

// No room over a full screen chat
bool get _hiddenByChat => pdaChat().windows.screenOpen.value || pdaChat().windows.bigWindowFull;

class ChainMiniHost extends StatelessWidget {
  const ChainMiniHost({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<ChainStatusController>()) return const SizedBox.shrink();
    final hidden = chainMiniHiddenByBrowser(context);
    final open = Get.find<ChainStatusController>().miniWindowOpen;
    final mini = ListenableBuilder(
      listenable: Listenable.merge([open, pdaChat().windows.bigWindow, pdaChat().windows.screenOpen]),
      builder: (context, _) =>
          open.value && !hidden && !_hiddenByChat ? const _ChainMiniFrame() : const SizedBox.shrink(),
    );
    if (!Get.isRegistered<PipController>()) return mini;
    final pip = Get.find<PipController>();
    return Positioned.fill(
      child: Obx(() => Offstage(offstage: pip.inPip.value, child: Stack(children: [mini]))),
    );
  }
}

class _ChainMiniFrame extends StatefulWidget {
  const _ChainMiniFrame();

  @override
  State<_ChainMiniFrame> createState() => _ChainMiniFrameState();
}

class _ChainMiniFrameState extends State<_ChainMiniFrame> with WidgetsBindingObserver {
  static const _widths = [200.0, 260.0, 340.0];
  static const _closeWidth = 26.0;
  static const _barAspect = 5.5;
  static const _labelHeight = 12.0;

  final _chain = Get.find<ChainStatusController>();
  WebViewProvider? _web;
  int _generation = 0;
  _MiniState _state = _MiniState.loading;
  InAppWebViewController? _controller;
  Timer? _noBar;
  Timer? _tornTabCheck;
  bool _tornTab = false;
  bool _warm = !Platform.isAndroid;
  bool _loadStopped = false;
  bool _probing = false;
  String _loadError = '';

  double get _width => _widths[_chain.miniWindowSize];
  double get _height => (_width - _closeWidth) / _barAspect + _labelHeight;

  @override
  void initState() {
    super.initState();
    _web = context.read<WebViewProvider?>();
    WidgetsBinding.instance.addObserver(this);
    _tornTab = _tornTabOpen();
    if (_tornTab) _armNoBar();
    // Same rule as the chat
    _tornTabCheck = Timer.periodic(const Duration(seconds: 1), (_) {
      final open = _tornTabOpen();
      if (open == _tornTab) return;
      if (open) return _reload();
      _noBar?.cancel();
      setState(() {
        _tornTab = false;
        _controller = null;
        _state = _MiniState.loading;
      });
    });
    if (!_warm) _warmEngine();
  }

  bool _tornTabOpen() {
    final web = _web;
    return web != null && NativeChat.tornTabOpen(web);
  }

  // Same cold start guard as the browser
  Future<void> _warmEngine() async {
    if (context.read<SettingsProvider>().browserEnginePrewarmRemoteConfigAllowed) {
      await BrowserEnginePrewarmController.instance.ensureWarm();
    }
    if (mounted) setState(() => _warm = true);
  }

  // Counts from opening, not from load stop
  void _armNoBar() {
    _noBar?.cancel();
    _noBar = Timer(const Duration(seconds: 30), () {
      if (mounted && _state == _MiniState.loading) _toReload('no_bar');
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _noBar?.cancel();
    _tornTabCheck?.cancel();
    // Closed over a hidden browser: pause again
    final WebViewProvider? web = _web;
    if (Platform.isAndroid && !_chain.miniWindowOpen.value && web != null && !web.browserShowInForeground) {
      web.pauseAllWebviews();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _publishShown();

  bool get _visible {
    if (!mounted || !_chain.miniWindowOpen.value) return false;
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return false;
    return !(Get.isRegistered<PipController>() && Get.find<PipController>().inPip.value);
  }

  bool _isOnScreen() => _visible && _state == _MiniState.live;

  void _publishShown() => _controller?.evaluateJavascript(source: chainWebShown(_visible));

  void _onReading(Object? raw) {
    if (!mounted || !_tornTab) return;
    // The sidebar renders after load
    if (raw is Map && raw['none'] == true) {
      if (_state == _MiniState.live) _toReload('bar_lost');
      return;
    }
    _noBar?.cancel();
    if (_state != _MiniState.live) {
      setState(() => _state = _MiniState.live);
      // The fit stops looking after 18 s
      _controller?.evaluateJavascript(source: _isolateScript);
    }
  }

  Future<void> _toReload(String why) async {
    if (_probing) return;
    final c = _controller;
    final generation = _generation;
    final state = _state;
    var message = 'Chain mini window $why created=${c != null} loadStop=$_loadStopped error=$_loadError';
    final probing = (why == 'no_bar' || why == 'bar_lost') && !_chain.miniWindowFailureReported && !Platform.isWindows;
    if (probing && c != null) {
      _probing = true;
      try {
        final result = await c.evaluateJavascript(source: chainWebProbe).timeout(const Duration(seconds: 2));
        message += ' ${result ?? 'probe=null'}';
      } catch (_) {
        message += ' probe=failed';
      } finally {
        _probing = false;
      }
      if (!mounted || _generation != generation || _state != state || _controller != c) return;
    }
    _reportFailure(message);
    setState(() {
      _controller = null;
      _state = _MiniState.reload;
    });
  }

  void _reportFailure(String message) {
    if (_chain.miniWindowFailureReported || Platform.isWindows) return;
    _chain.miniWindowFailureReported = true;
    try {
      FirebaseCrashlytics.instance.recordError(
        message,
        null,
        reason: 'Chain mini window failure',
        fatal: false,
      );
    } catch (_) {}
  }

  void _reload() {
    setState(() {
      _tornTab = true;
      _controller = null;
      _state = _MiniState.loading;
      _generation++;
      _loadStopped = false;
      _loadError = '';
    });
    _armNoBar();
  }

  void _openInBrowser() {
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    nav.context.read<WebViewProvider>().openBrowserPreference(
      context: nav.context,
      url: chainMiniUrl,
      browserTapType: BrowserTapType.short,
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    var pos = _chain.miniWindowPos ?? Offset(screen.width - _width - 12, screen.height - pad.bottom - _height - 96);
    pos = Offset(
      pos.dx.clamp(0, (screen.width - _width).clamp(0, double.infinity)),
      pos.dy.clamp(pad.top, (screen.height - _height - pad.bottom).clamp(pad.top, double.infinity)),
    );

    return Positioned(
      left: pos.dx,
      top: pos.dy,
      width: _width,
      height: _height,
      child: Material(
        color: const Color(0xFF1E1E1E),
        elevation: 8,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(6),
        child: Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _state == _MiniState.reload ? _reload : _openInBrowser,
                onLongPress: () =>
                    setState(() => _chain.miniWindowSize = (_chain.miniWindowSize + 1) % _widths.length),
                onPanUpdate: (d) => setState(() => _chain.miniWindowPos = pos + d.delta),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: _labelHeight,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 6, top: 2),
                        child: Text(
                          _tornTab ? 'Live browser view' : 'Live chain paused',
                          style: const TextStyle(color: Colors.white38, fontSize: 8, height: 1),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (_tornTab && _warm && _state != _MiniState.reload) IgnorePointer(child: _webView()),
                          if (!_tornTab || _state != _MiniState.live)
                            ColoredBox(
                              color: const Color(0xFF1E1E1E),
                              child: Center(
                                child: Text(
                                  !_tornTab
                                      ? 'Back on a Torn tab to resume'
                                      : _state == _MiniState.loading
                                      ? 'Loading...'
                                      : 'Tap to reload',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _chain.miniWindowOpen.value = false,
              child: const SizedBox(
                width: _closeWidth,
                child: Icon(Icons.close, size: 16, color: Colors.white70),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _webView() {
    final settings = context.read<SettingsProvider>();
    return InAppWebView(
      key: ValueKey(_generation),
      initialUrlRequest: URLRequest(url: WebUri(_barsPageUrl)),
      initialSettings: InAppWebViewSettings(
        transparentBackground: false,
        useOnRenderProcessGone: true,
        useShouldOverrideUrlLoading: true,
        useWideViewPort: true,
        loadWithOverviewMode: true,
        supportZoom: false,
        builtInZoomControls: false,
        disableVerticalScroll: true,
        disableHorizontalScroll: true,
        overScrollMode: OverScrollMode.NEVER,
        preferredContentMode: Platform.isIOS ? UserPreferredContentMode.DESKTOP : UserPreferredContentMode.RECOMMENDED,
        applicationNameForUserAgent: webviewUserAgentSuffix,
        textZoom: 100,
        mediaPlaybackRequiresUserGesture: true,
        isInspectable: kDebugMode || settings.browserRemoteDebugging,
        contentBlockers: [if (pdaChat().session.compiled) tchatBundleBlocker],
      ),
      initialUserScripts: UnmodifiableListView([
        UserScript(source: _viewportScript, injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START),
        if (pdaChat().session.compiled) tchatGuardScript,
      ]),
      onWebViewCreated: (c) {
        _controller = c;
        // Closing the browser pauses every webview
        if (Platform.isAndroid) c.resumeTimers();
        WebviewHandlers.addChainWebHandler(webview: c, onScreen: _isOnScreen, onReading: _onReading);
      },
      shouldOverrideUrlLoading: (c, action) async {
        final url = action.request.url;
        final isBarsPage = url?.host == 'www.torn.com' && url?.path == Uri.parse(_barsPageUrl).path;
        return isBarsPage && action.isForMainFrame ? NavigationActionPolicy.ALLOW : NavigationActionPolicy.CANCEL;
      },
      onReceivedError: (c, request, error) {
        if (request.isForMainFrame ?? false) _loadError = '${error.type}';
      },
      onReceivedHttpError: (c, request, response) {
        if (request.isForMainFrame ?? false) _loadError = 'http_${response.statusCode}';
      },
      onLoadStop: (c, url) async {
        _loadStopped = true;
        if (url?.path != Uri.parse(_barsPageUrl).path) {
          if (mounted) _toReload('page ${url?.path}');
          return;
        }
        await c.evaluateJavascript(source: _isolateScript);
        await c.evaluateJavascript(source: chainWebInject(true));
      },
      onRenderProcessGone: (c, detail) {
        if (mounted) _toReload('gone');
      },
    );
  }
}
