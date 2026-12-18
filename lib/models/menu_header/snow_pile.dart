import 'dart:math';

// Lengths in logo sides
const snowLeft = 0.15;
const snowRight = 0.85;
const snowSurface = 0.017;
const _fallsOffLeft = 0.13;
const _fallsOffRight = 0.87;

class SnowClump {
  double x;
  double y;
  double vx;
  double vy;
  final double size;
  final bool rightward;
  final bool front;

  SnowClump(this.x, this.y, this.vx, this.vy, this.size, this.rightward, {this.front = false});

  bool get falling => front || x < _fallsOffLeft || x > _fallsOffRight;
}

class SnowFlake {
  final double x;
  double y;
  final double speed;
  final double size;
  final double alpha;
  final double sway;

  SnowFlake(this.x, this.y, this.speed, this.size, this.alpha, this.sway);
}

class SnowDrip {
  final double at;
  double size = 0;
  double limit;

  SnowDrip(this.at, this.limit);
}

class SnowPile {
  final Random _random;
  final List<double> heights;
  final clumps = <SnowClump>[];
  final landed = <SnowClump>[];
  final flakes = <SnowFlake>[];
  double floor = 1.4;
  double ceiling = -0.4;
  late final List<SnowDrip> drips;
  final double flakesPerSecond;
  final double slideAt;
  double _owed = 0;

  SnowPile(this._random, {int columns = 44, this.flakesPerSecond = 3, this.slideAt = 0.1})
    : heights = List.filled(columns, 0) {
    drips = [for (var i = 0; i < 4; i++) SnowDrip(0.12 + i * 0.24 + _random.nextDouble() * 0.12, _dripLimit())];
    final head = 4 + _random.nextDouble() * 10;
    for (var t = 0.0; t < head; t += 0.1) {
      step(0.1);
    }
    clumps.clear();
    landed.clear();
    flakes.clear();
  }

  double _dripLimit() => 0.8 + _random.nextDouble() * 0.8;

  int _columnAt(double along) => (along * (heights.length - 1)).round();

  double get _column => (snowRight - snowLeft) / (heights.length - 1);

  double xOf(int i) => snowLeft + i * _column;

  // How far it hangs over the front
  double droopOf(int i) {
    final along = i / (heights.length - 1);
    var droop = heights[i] * 0.45;
    for (final drip in drips) {
      final d = (along - drip.at) / 0.035;
      droop += drip.size * heights[i] * 0.9 * exp(-d * d);
    }
    return droop;
  }

  void step(double dt) {
    _owed += dt * flakesPerSecond;
    while (_owed >= 1) {
      _owed--;
      flakes.add(
        SnowFlake(
          snowLeft + _random.nextDouble() * (snowRight - snowLeft),
          ceiling - _random.nextDouble() * 0.05,
          0.2 + _random.nextDouble() * 0.06,
          0.01 * (1 + _random.nextDouble()),
          (0.6 + _random.nextDouble() * 0.35) * 0.8,
          _random.nextDouble() * 2 * pi,
        ),
      );
    }
    _landFlakes(dt);
    _settle();
    _growDrips(dt);
    if (heights.reduce(max) > slideAt) _slide();
    _moveClumps(dt);
  }

  double flakeX(SnowFlake flake) => flake.x + 0.03 * sin(flake.y * 6 + flake.sway);

  void _landFlakes(double dt) {
    flakes.removeWhere((flake) {
      flake.y += flake.speed * dt;
      final i = ((flakeX(flake) - snowLeft) / _column).round().clamp(0, heights.length - 1);
      if (flake.y < snowSurface - heights[i]) return false;
      heights[i] += 0.016;
      if (i > 0) heights[i - 1] += 0.009;
      if (i < heights.length - 1) heights[i + 1] += 0.009;
      return true;
    });
  }

  // A tap breaks the snow around it
  void knock(double x) {
    final at = ((x - snowLeft) / _column).round().clamp(0, heights.length - 1);
    final reach = (heights.length * 0.3).round();
    for (final drip in drips) {
      if ((_columnAt(drip.at) - at).abs() <= reach && drip.size > 0.1) _dropDrip(drip);
    }
    for (var i = max(0, at - reach); i <= min(heights.length - 1, at + reach); i++) {
      final removed = heights[i] * 0.8;
      heights[i] -= removed;
      final pieces = (removed / 0.012).ceil();
      for (var p = 0; p < pieces; p++) {
        clumps.add(
          SnowClump(
            xOf(i),
            snowSurface - heights[i] - removed * _random.nextDouble(),
            (i - at) * 0.01 + (_random.nextDouble() - 0.5) * 0.1,
            -0.15 - _random.nextDouble() * 0.2,
            0.008 + _random.nextDouble() * 0.01,
            i > at,
            front: true,
          ),
        );
      }
    }
  }

  void _settle() {
    const steepest = 0.006;
    for (var pass = 0; pass < 3; pass++) {
      for (var i = 0; i < heights.length - 1; i++) {
        final excess = heights[i] - heights[i + 1];
        if (excess.abs() <= steepest) continue;
        final move = (excess.abs() - steepest) / 2 * excess.sign;
        heights[i] -= move;
        heights[i + 1] += move;
      }
    }
    // Round shoulders, the rest falls off
    for (var k = 0; k < 4; k++) {
      final edge = 0.012 + 0.01 * k;
      for (final (i, rightward) in [(k, false), (heights.length - 1 - k, true)]) {
        if (heights[i] <= edge) continue;
        final shed = heights[i] - edge;
        heights[i] = edge;
        if (_random.nextDouble() < shed * 40) _spawn(i, rightward, 0.006 + _random.nextDouble() * 0.006);
      }
    }
  }

  void _growDrips(double dt) {
    for (final drip in drips) {
      drip.size += dt * (0.04 + _random.nextDouble() * 0.04);
      if (drip.size >= drip.limit) _dropDrip(drip);
    }
  }

  // The hanging bit falls over the logo
  void _dropDrip(SnowDrip drip) {
    final i = _columnAt(drip.at);
    final hang = drip.size * heights[i] * 0.9;
    final pieces = (hang / 0.01).ceil().clamp(1, 6);
    for (var p = 0; p < pieces; p++) {
      clumps.add(
        SnowClump(
          xOf(i) + (_random.nextDouble() - 0.5) * 0.03,
          snowSurface + heights[i] * 0.45 + hang * _random.nextDouble(),
          (_random.nextDouble() - 0.5) * 0.04,
          _random.nextDouble() * 0.05,
          0.006 + _random.nextDouble() * 0.008,
          false,
          front: true,
        ),
      );
    }
    drip
      ..size = 0
      ..limit = _dripLimit();
  }

  // Breaks behind the peak
  void _slide() {
    var peak = 0;
    for (var i = 1; i < heights.length; i++) {
      if (heights[i] > heights[peak]) peak = i;
    }
    final middle = (heights.length - 1) / 2;
    final rightward = peak == middle ? _random.nextBool() : peak > middle;
    final crack = (peak + (rightward ? -1 : 1) * (2 + _random.nextInt(3))).clamp(0, heights.length - 1);
    final first = rightward ? crack : 0;
    final last = rightward ? heights.length - 1 : crack;
    for (final drip in drips) {
      final at = _columnAt(drip.at);
      if (at >= first && at <= last && drip.size > 0.2) _dropDrip(drip);
    }
    for (var i = first; i <= last; i++) {
      final fromCrack = (i - crack).abs();
      final keep = fromCrack < 2 ? 0.6 : 0.2 + _random.nextDouble() * 0.15;
      final removed = heights[i] * (1 - keep);
      heights[i] -= removed;
      final pieces = (removed / 0.012).ceil();
      for (var p = 0; p < pieces; p++) {
        _spawn(i, rightward, 0.008 + _random.nextDouble() * 0.012, lift: heights[i] + removed * _random.nextDouble());
      }
    }
  }

  void _spawn(int i, bool rightward, double size, {double? lift}) {
    final direction = rightward ? 1 : -1;
    clumps.add(
      SnowClump(
        xOf(i),
        snowSurface - (lift ?? heights[i]),
        direction * (0.02 + _random.nextDouble() * 0.06),
        0,
        size,
        rightward,
      ),
    );
  }

  void _moveClumps(double dt) {
    for (final clump in clumps) {
      if (clump.falling) {
        clump.vy += 1.4 * dt;
        clump.vx *= 1 - dt;
      } else {
        clump.vx += (clump.rightward ? 1 : -1) * 0.5 * dt;
      }
      clump.x += clump.vx * dt;
      clump.y += clump.vy * dt;
    }
    clumps.removeWhere((clump) {
      if (clump.y < floor) return false;
      landed.add(clump);
      return true;
    });
  }
}

// Heights in pixels, x in widths
class SnowStreet {
  final Random _random;
  final List<double> heights;
  double? plowX;
  bool plowRightward = true;
  double berm = 0;
  double _waited;
  double _owed = 0;

  SnowStreet(this._random, {int columns = 90})
    : heights = List.filled(columns, 0),
      _waited = 30 + _random.nextDouble() * 12 {
    for (var i = 0; i < columns * 3; i++) {
      add(_random.nextDouble(), 0.5);
    }
  }

  static const plowSpeed = 0.12;
  static const _deepest = 7.0;

  void add(double x, double amount) {
    if (x < 0 || x > 1) return;
    final i = (x * (heights.length - 1)).round();
    heights[i] = min(heights[i] + amount, _deepest);
  }

  void step(double dt) {
    _owed += dt * 5;
    while (_owed >= 1) {
      _owed--;
      add(_random.nextDouble(), 0.12);
    }
    _settle();
    _waited += dt;
    if (plowX == null && _waited > 45) {
      plowRightward = _random.nextBool();
      plowX = plowRightward ? -0.1 : 1.1;
    }
    final at = plowX;
    if (at == null) return;
    final next = at + (plowRightward ? 1 : -1) * plowSpeed * dt;
    for (var i = 0; i < heights.length; i++) {
      final x = i / (heights.length - 1);
      final passed = plowRightward ? x <= next : x >= next;
      if (passed && heights[i] > 0) {
        berm += heights[i];
        heights[i] = 0;
      }
    }
    plowX = next;
    if (next < -0.15 || next > 1.15) {
      plowX = null;
      berm = 0;
      _waited = 0;
    }
  }

  void _settle() {
    const steepest = 1.2;
    for (var i = 0; i < heights.length - 1; i++) {
      final excess = heights[i] - heights[i + 1];
      if (excess.abs() <= steepest) continue;
      final move = (excess.abs() - steepest) / 2 * excess.sign;
      heights[i] -= move;
      heights[i + 1] += move;
    }
  }
}
