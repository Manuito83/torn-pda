import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/flight_decal.dart';

void main() {
  test('border ring of the map colour around the image', () {
    final rgba = Uint8List.fromList(List.filled(3 * 2 * 4, 255));
    final decal = withBorder(rgba, 3, 2, const Rect.fromLTRB(0, 0, 300, 100), 0xFF14191F);
    expect((decal.width, decal.height), (5, 4));
    List<int> at(int x, int y) => decal.pixels.sublist((y * 5 + x) * 4, (y * 5 + x) * 4 + 4);
    const ring = [0x14, 0x19, 0x1F, 255];
    expect([at(0, 0), at(4, 0), at(0, 3), at(4, 3), at(2, 0), at(0, 2), at(4, 1), at(3, 3)], everyElement(ring));
    expect([at(1, 1), at(3, 1), at(1, 2), at(3, 2)], everyElement([255, 255, 255, 255]));
    expect(decal.area, const Rect.fromLTRB(-100, -50, 400, 150));
  });

  test('shrinks by averaging the boxes', () {
    final rgba = Uint8List.fromList([
      for (var y = 0; y < 2; y++)
        for (var x = 0; x < 4; x++) ...[x * 10, 0, 0, 255],
    ]);
    final (small, width, height) = shrinkRgba(rgba, 4, 2, 2);
    expect((width, height), (2, 1));
    expect([small[0], small[4]], [5, 25]);
    expect(small[3], 255);
  });
}
