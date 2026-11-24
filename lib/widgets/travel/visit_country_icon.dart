import 'package:material_ui/material_ui.dart';

class VisitCountryIcon extends StatefulWidget {
  const VisitCountryIcon({super.key});

  @override
  State<VisitCountryIcon> createState() => _VisitCountryIconState();
}

class _VisitCountryIconState extends State<VisitCountryIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final pulse = Curves.easeInOut.transform(_controller.value);
        return Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Color.lerp(Colors.orange.shade800, Colors.amber, pulse),
            boxShadow: [
              BoxShadow(
                color: Colors.amber.withValues(alpha: 0.4 + 0.5 * pulse),
                blurRadius: 4 + 8 * pulse,
              ),
            ],
          ),
          child: Transform.scale(scale: 1 + 0.15 * pulse, child: child),
        );
      },
      child: const Icon(Icons.flight_land, color: Colors.black87, size: 22),
    );
  }
}
