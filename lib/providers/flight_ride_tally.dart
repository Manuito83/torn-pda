import 'package:torn_flight/torn_flight.dart';
import 'package:torn_pda/models/territory_map/flight_usage.dart';
import 'package:torn_pda/providers/territory_map_usage.dart';

class FlightRideTally {
  FlightRideTally(this._usage, this._before, {required this.free});

  final TerritoryMapUsage _usage;
  final PilotBook _before;
  final bool free;
  final _clock = Stopwatch()..start();
  AircraftKind _kind = AircraftKind.sparrow;
  String? _open;

  void _count(FlightAircraftCount count, [int by = 1]) => _usage.count(flightAircraftFeature(count, _kind), by);

  void _quit() {
    if (_open case final task?) _usage.count(flightTaskFeature(FlightTaskStep.quit, task));
    _open = null;
  }

  void boarded(AircraftKind kind) {
    _kind = kind;
    if (free) _count(FlightAircraftCount.free);
  }

  void started(String task) {
    _quit();
    _open = task;
    _usage.count(flightTaskFeature(FlightTaskStep.start, task));
  }

  void passed(ExamSummary summary) {
    _open = null;
    _usage.count(flightTaskFeature(FlightTaskStep.pass, summary.mission));
  }

  void failed() => _open = null;

  void crashed() => _count(FlightAircraftCount.crash);

  void practiced() => _usage.count(flightPracticeFeature);

  void slow() => _usage.count(flightLowFpsFeature);

  void ended(PilotBook after) {
    _quit();
    _count(FlightAircraftCount.airMinutes, flightMinutes(after.airSeconds - _before.airSeconds));
    _count(FlightAircraftCount.landing, after.landings - _before.landings);
    if (free && _clock.elapsed < flightShortRide) _count(FlightAircraftCount.short);
  }
}
