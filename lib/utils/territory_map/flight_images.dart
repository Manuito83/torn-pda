import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_decal.dart';
import 'package:torn_pda/models/territory_map/flight_factions.dart';

Future<MapOverlay?> mapDecal(ui.Image image, ui.Rect bounds, ui.Color background) async {
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  if (bytes == null) return null;
  final rgba = bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
  final framed = await compute(decalOf, (
    rgba: rgba,
    width: image.width,
    height: image.height,
    area: bounds,
    border: background.toARGB32(),
  ));
  return MapOverlay(
    pixels: framed.pixels,
    width: framed.width,
    height: framed.height,
    x0: framed.area.left,
    z0: framed.area.top,
    x1: framed.area.right,
    z1: framed.area.bottom,
  );
}

Future<FactionEmblem?> downloadEmblem(String? tagImage) async {
  final url = emblemUrl(tagImage);
  if (url == null) return null;
  final response = await http.get(Uri.parse(url));
  if (response.statusCode != 200) return null;
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromUint8List(response.bodyBytes),
    getTargetSize: (width, height) {
      final size = emblemSize(width, height);
      return ui.TargetImageSize(width: size.width, height: size.height);
    },
  );
  try {
    final image = (await codec.getNextFrame()).image;
    final width = image.width, height = image.height;
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    if (bytes == null) return null;
    return FactionEmblem(
      pixels: bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      width: width,
      height: height,
    );
  } finally {
    codec.dispose();
  }
}
