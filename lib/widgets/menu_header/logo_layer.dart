import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

// Header layer drawn around the logo
mixin LogoLayer<T extends StatefulWidget> on SingleTickerProviderStateMixin<T> {
  final frame = ValueNotifier<int>(0);
  late final Ticker ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  Rect? logo;

  GlobalKey get logoKey;
  bool get still;
  void advance(double dt);

  RenderBox? get scene {
    final box = context.findRenderObject();
    return box is RenderBox && box.hasSize && box.size.isFinite && !box.size.isEmpty ? box : null;
  }

  Rect? _findLogo() {
    final box = logoKey.currentContext?.findRenderObject();
    final scene = this.scene;
    if (box is! RenderBox || scene == null || !box.hasSize || box.size.isEmpty) return null;
    return box.localToGlobal(Offset.zero, ancestor: scene) & box.size;
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    if (dt < 0.033) return;
    _last = elapsed;
    logo = _findLogo();
    if (logo != null) advance(min(dt, 0.05));
    frame.value++;
  }

  void _placeAfterLayout() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      logo = _findLogo();
      frame.value++;
    });
  }

  void _runOrStop() {
    final run = !still && !MediaQuery.disableAnimationsOf(context);
    if (run && !ticker.isActive) {
      _last = Duration.zero;
      ticker.start();
    } else if (!run && ticker.isActive) {
      ticker.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _runOrStop();
    _placeAfterLayout();
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _runOrStop();
    _placeAfterLayout();
  }

  @override
  void dispose() {
    ticker.dispose();
    frame.dispose();
    super.dispose();
  }
}
