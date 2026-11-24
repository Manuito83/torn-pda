import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

// Unit halo, sized and faded when drawn
ui.Shader glowShader(Color color) {
  return ui.Gradient.radial(Offset.zero, 1, [color, color.withValues(alpha: 0)]);
}

void drawGlow(
  Canvas canvas,
  Paint paint,
  Offset center,
  double radius,
  ui.Shader shader,
  double alpha, {
  double squash = 1,
}) {
  if (alpha <= 0.002) return;
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(radius, radius * squash);
  canvas.drawCircle(
    Offset.zero,
    1,
    paint
      ..shader = shader
      ..color = Color.fromRGBO(255, 255, 255, alpha),
  );
  canvas.restore();
}
