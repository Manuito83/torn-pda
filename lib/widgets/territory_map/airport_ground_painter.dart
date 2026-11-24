import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/territory_map/airport_ground.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';

// Flat paths, built once per plan
class AirportGroundArt {
  AirportGroundPlan? _plan;
  var _paths = const <Path>[];
  final _paint = Paint();

  List<Path> _pathsOf(AirportGroundPlan plan) {
    if (identical(plan, _plan)) return _paths;
    _plan = plan;
    return _paths = [
      for (final layer in plan.layers) layer.shapes.fold(Path(), (path, shape) => path..addPolygon(shape, true)),
    ];
  }

  // Canvas in map units
  void flat(Canvas canvas, AirportGroundPlan plan, Rect visible, double scale) {
    if (!visible.overlaps(plan.bounds)) return;
    final paths = _pathsOf(plan);
    for (var i = 0; i < paths.length; i++) {
      final layer = plan.layers[i];
      if (scale >= layer.fromScale) canvas.drawPath(paths[i], _paint..color = layer.color);
    }
  }
}

class AirportGroundPainter extends CustomPainter {
  AirportGroundPainter({required this.host, required this.art, required this.visible, required this.scale})
    : super(repaint: host);

  final FlightHostController host;
  final AirportGroundArt art;
  final Rect visible;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final plan = host.ground;
    if (plan == null || !host.gameShown || host.riding) return;
    art.flat(canvas, plan, visible, scale);
  }

  @override
  bool shouldRepaint(AirportGroundPainter old) =>
      old.host != host || old.art != art || old.visible != visible || old.scale != scale;
}
