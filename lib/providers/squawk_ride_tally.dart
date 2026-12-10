import 'package:squawk/squawk.dart';
import 'package:torn_pda/models/territory_map/squawk_usage.dart';
import 'package:torn_pda/providers/territory_map_usage.dart';

class SquawkRideTally {
  SquawkRideTally(this._usage, this._before, {required this.free});

  final TerritoryMapUsage _usage;
  final CrewBook _before;
  final bool free;
  final _clock = Stopwatch()..start();
  RigKind _kind = RigKind.sparrow;
  String? _open;

  void _count(SquawkRigCount count, [int by = 1]) => _usage.count(squawkRigFeature(count, _kind), by);

  void _quit() {
    if (_open case final task?) _usage.count(squawkTaskFeature(SquawkTaskStep.quit, task));
    _open = null;
  }

  void boarded(RigKind kind) {
    _kind = kind;
    if (free) _count(SquawkRigCount.free);
  }

  void started(String task) {
    _quit();
    _open = task;
    _usage.count(squawkTaskFeature(SquawkTaskStep.start, task));
  }

  void passed(TrialSummary summary) {
    _open = null;
    _usage.count(squawkTaskFeature(SquawkTaskStep.pass, summary.mission));
  }

  void failed() => _open = null;

  void crashed() => _count(SquawkRigCount.crash);

  void practiced() => _usage.count(squawkPracticeFeature);

  void slow() => _usage.count(squawkLowFpsFeature);

  void ended(CrewBook after) {
    _quit();
    _count(SquawkRigCount.minutes, squawkMinutes(after.airSeconds - _before.airSeconds));
    _count(SquawkRigCount.finish, after.finishes - _before.finishes);
    if (free && _clock.elapsed < squawkShortRide) _count(SquawkRigCount.short);
  }
}
