import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

typedef DecalImage = ({Uint8List pixels, int width, int height, Rect area});

const decalMaxWidth = 2048;

// border is ARGB
DecalImage withBorder(Uint8List rgba, int width, int height, Rect area, int border) {
  final row = width * 4, wide = width + 2, tall = height + 2;
  final pixels = Uint8List(wide * tall * 4);
  final colour = [(border >> 16) & 0xFF, (border >> 8) & 0xFF, border & 0xFF, (border >> 24) & 0xFF];
  for (var x = 0; x < wide; x++) {
    pixels.setAll(x * 4, colour);
    pixels.setAll(((tall - 1) * wide + x) * 4, colour);
  }
  for (var y = 1; y < tall - 1; y++) {
    pixels.setAll(y * wide * 4, colour);
    pixels.setAll((y * wide + wide - 1) * 4, colour);
  }
  for (var y = 0; y < height; y++) {
    final at = ((y + 1) * wide + 1) * 4;
    pixels.setRange(at, at + row, rgba, y * row);
  }
  final unitX = area.width / width, unitY = area.height / height;
  return (
    pixels: pixels,
    width: wide,
    height: height + 2,
    area: Rect.fromLTRB(area.left - unitX, area.top - unitY, area.right + unitX, area.bottom + unitY),
  );
}

(Uint8List, int, int) shrinkRgba(Uint8List rgba, int width, int height, int maxWidth) {
  if (width <= maxWidth) return (rgba, width, height);
  final w = maxWidth, h = math.max(1, (height * w / width).round());
  final out = Uint8List(w * h * 4);
  for (var oy = 0; oy < h; oy++) {
    final y0 = (oy * height / h).floor(), y1 = math.max(y0 + 1, ((oy + 1) * height / h).ceil());
    for (var ox = 0; ox < w; ox++) {
      final x0 = (ox * width / w).floor(), x1 = math.max(x0 + 1, ((ox + 1) * width / w).ceil());
      final sum = [0, 0, 0, 0];
      for (var y = y0; y < y1; y++) {
        for (var x = x0; x < x1; x++) {
          final at = (y * width + x) * 4;
          for (var c = 0; c < 4; c++) {
            sum[c] += rgba[at + c];
          }
        }
      }
      final count = (y1 - y0) * (x1 - x0), to = (oy * w + ox) * 4;
      for (var c = 0; c < 4; c++) {
        out[to + c] = (sum[c] / count).round();
      }
    }
  }
  return (out, w, h);
}

typedef DecalSource = ({Uint8List rgba, int width, int height, Rect area, int border});

// Runs in an isolate
DecalImage decalOf(DecalSource s) {
  final (rgba, width, height) = shrinkRgba(s.rgba, s.width, s.height, decalMaxWidth);
  return withBorder(rgba, width, height, s.area, s.border);
}
