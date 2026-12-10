import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/widgets/webviews/browser_engine_prewarm.dart';

void main() {
  group('prewarmSettings', () {
    test('does not use hybrid composition', () {
      // A hybrid composition view left mounted behind the app moves Flutter's raster work to the Android
      // main thread on every screen, which cost about a fifth of the frames while scrolling (OnePlus 13)
      expect(prewarmSettings(useOnRenderProcessGone: false).useHybridComposition, isFalse);
    });

    test('keeps the bridge off and the background transparent', () {
      final settings = prewarmSettings(useOnRenderProcessGone: false);
      expect(settings.javaScriptBridgeEnabled, isFalse);
      expect(settings.transparentBackground, isTrue);
    });

    test('passes the render process gone flag through', () {
      expect(prewarmSettings(useOnRenderProcessGone: true).useOnRenderProcessGone, isTrue);
      expect(prewarmSettings(useOnRenderProcessGone: false).useOnRenderProcessGone, isFalse);
    });
  });
}
