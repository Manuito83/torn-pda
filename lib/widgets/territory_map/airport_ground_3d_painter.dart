import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/territory_map/airport_ground.dart';
import 'package:torn_pda/models/territory_map/city_camera.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';
import 'package:torn_pda/providers/territory_map_3d_controller.dart';

void paintAirportGround3d(Canvas canvas, CityProjection p, AirportGroundPlan plan) {
  final camera = p.camera;
  if (!p.groundInView().overlaps(plan.bounds) || !p.place(camera.x, camera.y, 0)) return;
  final scale = p.k, view = Offset.zero & p.size;
  // Ground beyond this is behind the camera
  final normal = Offset(p.sinYaw, p.cosYaw) * p.sinPitch;
  final limit = p.distance - p.near * 1.02 + camera.x * normal.dx + camera.y * normal.dy;
  final paint = Paint();
  for (final layer in plan.layers) {
    if (scale < layer.fromScale) continue;
    final path = Path();
    for (final shape in layer.shapes) {
      final corners = <Offset>[];
      var box = Rect.zero;
      for (final at in clipGroundShape(shape, normal, limit)) {
        final corner = p.project(at.dx, at.dy, 0);
        if (corner == null) continue;
        box = corners.isEmpty ? corner & Size.zero : box.expandToInclude(corner & Size.zero);
        corners.add(corner);
      }
      if (corners.length > 2 && box.overlaps(view)) path.addPolygon(corners, true);
    }
    canvas.drawPath(path, paint..color = layer.color);
  }
}

class AirportGround3dPainter extends CustomPainter {
  AirportGround3dPainter({required this.host, required this.scene}) : super(repaint: Listenable.merge([host, scene]));

  final FlightHostController host;
  final TerritoryMap3dController scene;

  @override
  void paint(Canvas canvas, Size size) {
    final plan = host.ground;
    if (plan == null || !host.gameShown || host.riding || scene.mesh == null || size.isEmpty) return;
    canvas.clipRect(Offset.zero & size);
    paintAirportGround3d(canvas, scene.projection, plan);
  }

  @override
  bool shouldRepaint(AirportGround3dPainter old) => old.host != host || old.scene != scene;
}
