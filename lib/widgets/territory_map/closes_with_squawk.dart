import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/providers/squawk_host_controller.dart';

class ClosesWithSquawk extends StatefulWidget {
  const ClosesWithSquawk({super.key, required this.host, required this.child});

  final SquawkHostController host;
  final Widget child;

  @override
  State<ClosesWithSquawk> createState() => _ClosesWithSquawkState();
}

class _ClosesWithSquawkState extends State<ClosesWithSquawk> {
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
