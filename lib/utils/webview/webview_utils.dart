// ignore_for_file: unintended_html_in_doc_comment

// ignore: depend_on_referenced_packages
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:html/parser.dart';

Future<String> currentWebViewPackage() async {
  try {
    final pkg = await InAppWebViewController.getCurrentWebViewPackage();
    if (pkg != null) return "${pkg.packageName} ${pkg.versionName}";
  } catch (_) {}
  return "unknown";
}

class WebViewUtils {
  /// Checks for a specific element by [selector] in the HTML from [webViewController]
  /// It will attempt to find the element(s) up to [maxSeconds] total, checking every [intervalSeconds]
  ///
  /// If [returnElements] is true, it returns a tuple-like result:
  /// {
  ///   'document': dom.Document,
  ///   'elements': List<dom.Element>
  /// }
  ///
  /// Otherwise, it only returns the [dom.Document]
  ///
  /// If the element is never found, returns null
  static Future<Map<String, dynamic>?> waitForElement({
    required InAppWebViewController webViewController,
    required String selector,
    int maxSeconds = 6,
    int intervalSeconds = 1,
    bool returnElements = false,
  }) async {
    final int attempts = (maxSeconds / intervalSeconds).ceil();

    for (int attempt = 0; attempt < attempts; attempt++) {
      await Future.delayed(Duration(seconds: intervalSeconds));

      final html = await webViewController.getHtml();
      final document = parse(html);
      final elements = document.querySelectorAll(selector);

      if (elements.isNotEmpty) {
        if (returnElements) {
          return {'document': document, 'elements': elements};
        } else {
          return {'document': document};
        }
      }
    }

    return null;
  }
}

extension WebViewSettingsUpdate on InAppWebViewController {
  Future<void> updateSettings(void Function(InAppWebViewSettings settings) change) async {
    final settings = await getSettings();
    if (settings == null) return;
    change(settings);
    // Stale insets can crash WebKit
    settings
      ..minimumViewportInset = null
      ..maximumViewportInset = null;
    await setSettings(settings: settings);
  }
}
