import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';

const worldPopulationDaySky = SkyTheme(
  skyLight: [Color(0xFF46485A), Color(0xFF6E7186), Color(0xFFA8AABD), Color(0xFFD6D7E2)],
  skyDark: [Color(0xFF090A10), Color(0xFF13151F), Color(0xFF1F2230), Color(0xFF2B2E3E)],
  towersLight: [Color(0x59878AA0), Color(0xE05A5C72)],
  towersDark: [Color(0x59383A54), Color(0xEB1E1F2E)],
  beams: Color(0xFFFFF0D2),
  plane: true,
  stillTime: 0.45,
  decor: WorldPopulationDayDecor.new,
);

const _litShare = 0.58;
const _crowdSize = 28;
const _windows = [Color(0xFFFFD68C), Color(0xFFFFECBE), Color(0xFFBED7FF), Color(0xFFFFBE96)];
const _clothes = [
  Color.fromRGBO(230, 230, 236, 0.92),
  Color.fromRGBO(255, 200, 150, 0.92),
  Color.fromRGBO(170, 200, 255, 0.92),
  Color.fromRGBO(255, 170, 190, 0.92),
  Color.fromRGBO(190, 240, 190, 0.92),
];

// Darker clothes against the light sky
const _clothesByDay = [
  Color.fromRGBO(80, 80, 82, 0.95),
  Color.fromRGBO(89, 70, 52, 0.95),
  Color.fromRGBO(59, 70, 89, 0.95),
  Color.fromRGBO(89, 59, 66, 0.95),
  Color.fromRGBO(66, 84, 66, 0.95),
];

List<Color> _crowdClothes(bool dark) {
  final random = Random(712);
  return [for (var i = 0; i < _crowdSize; i++) (dark ? _clothes : _clothesByDay)[random.nextInt(5)]];
}

class WorldPopulationDayDecor extends SkyDecor {
  final bool dark;

  WorldPopulationDayDecor(this.dark);

  final _paint = Paint();
  final _windowsLit = TowerWindows(_litShare);
  final _crowd = skyWalkers(_crowdSize, 711);
  late final _crowdColors = _crowdClothes(dark);

  @override
  void afterTowers(Canvas canvas, Size size, double t, List<Rect> towers) =>
      _windowsLit.paint(canvas, _paint, size, towers, t, _windows, dark ? 0.8 : 0.6);

  @override
  void front(Canvas canvas, Size size, double t) =>
      paintWalkers(canvas, size, t, _crowd, _paint, dark: dark, colors: _crowdColors);
}
