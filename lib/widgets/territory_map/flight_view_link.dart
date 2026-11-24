import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/territory_map/city_night.dart';
import 'package:torn_pda/models/territory_map/city_planes.dart';
import 'package:torn_pda/providers/city_life_controller.dart';
import 'package:torn_pda/providers/flight_host_controller.dart';

class FlightViewLink {
  FlightViewLink({required this.life, required this.changed});

  final CityLifeController? Function() life;
  final VoidCallback changed;
  FlightHostController? _host;

  void bind(FlightHostController? host) {
    unbind();
    if (host == null) return;
    _host = host;
    host.night = () => life()?.night.level.value ?? daylight;
    host.addListener(_onGame);
    life()?.night.level.addListener(_onNight);
    life()?.taxiways = host.taxiways;
  }

  void unbind() {
    _host?.removeListener(_onGame);
    life()?.night.level.removeListener(_onNight);
    life()?.taxiways = noTaxiRoutes;
    _host = null;
  }

  void watch(CityLifeController sky) {
    final host = _host;
    if (host == null) return;
    sky.night.level.addListener(_onNight);
    sky.taxiways = host.taxiways;
  }

  void _onGame() {
    life()?.taxiways = _host!.taxiways;
    changed();
  }

  void _onNight() => _host?.nightChanged();
}
