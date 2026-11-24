import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';

class ClosesWithFlight extends StatefulWidget {
  const ClosesWithFlight({super.key, required this.host, required this.child});

  final FlightHostController host;
  final Widget child;

  @override
  State<ClosesWithFlight> createState() => _ClosesWithFlightState();
}

class _ClosesWithFlightState extends State<ClosesWithFlight> {
  Route<Object?>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == null || route == _route) return;
    _route = route;
    widget.host.dialogOpened(route);
  }

  @override
  void dispose() {
    final route = _route;
    if (route != null) widget.host.dialogClosed(route);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
