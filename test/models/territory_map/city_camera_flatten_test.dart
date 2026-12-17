import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:torn_pda/models/territory_map/city_camera.dart';

Offset _apply(Float64List m, Offset p) => Offset(m[0] * p.dx + m[4] * p.dy + m[12], m[1] * p.dx + m[5] * p.dy + m[13]);

void main() {
  const size = Size(400, 800);

  CityProjection view({double yaw = 0, double pitch = 0}) =>
      CityProjection((yaw: yaw, pitch: pitch, zoom: 2, x: 100, y: 200), size);

  test('seen from above it matches the projection everywhere', () {
    final p = view(yaw: 0.4), m = Float64List(16);
    expect(p.flatten(const Offset(130, 240), m), isTrue);
    for (final at in const [Offset(130, 240), Offset(160, 300), Offset(60, 150)]) {
      final real = p.project(at.dx, at.dy, 0)!;
      expect((_apply(m, at) - real).distance, lessThan(1e-6));
    }
  });

  test('tilted it matches at the point and near it', () {
    final p = view(yaw: 0.4, pitch: 0.9), m = Float64List(16);
    const around = Offset(130, 240);
    expect(p.flatten(around, m), isTrue);
    expect((_apply(m, around) - p.project(around.dx, around.dy, 0)!).distance, lessThan(1e-6));
    final near = around + const Offset(4, -3);
    expect((_apply(m, near) - p.project(near.dx, near.dy, 0)!).distance, lessThan(1));
  });

  test('is refused behind the camera', () {
    expect(view(pitch: 1.2).flatten(const Offset(100, 2400), Float64List(16)), isFalse);
  });
}
