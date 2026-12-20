import 'dart:math';

// How the man in the hat reacts
class WatchedLogoMood {
  final Random _random;
  double lit = 0;
  double wide = 0;
  double shut = 0;
  double alarm = 0;
  bool blinking = false;
  double _caughtFor = 0;
  double _startled = 0;
  double _toBlink;
  double _blinkLeft = 0;

  WatchedLogoMood(this._random) : _toBlink = 1 + _random.nextDouble() * 3;

  static const _widenFor = 0.7;

  void startle() {
    alarm = 1;
    wide = 1;
    shut = 0;
    _startled = 1.2;
  }

  void step(double dt, {required bool caught}) {
    lit = _toward(lit, caught ? 1 : 0, dt * 4);
    _caughtFor = caught ? _caughtFor + dt : 0;
    _startled = max(0, _startled - dt);
    final hiding = caught && _caughtFor > _widenFor && _startled == 0;
    shut = _toward(shut, hiding ? 1 : 0, dt * 6);
    wide = _toward(wide, (caught && !hiding) || _startled > 0 ? 1 : 0, dt * 3);
    alarm = max(0, alarm - dt / 1.2);
    _blink(dt);
  }

  void _blink(double dt) {
    if (_blinkLeft > 0) {
      _blinkLeft -= dt;
      blinking = _blinkLeft > 0;
      return;
    }
    _toBlink -= dt;
    if (_toBlink > 0) return;
    _blinkLeft = 0.12;
    blinking = true;
    _toBlink = 2 + _random.nextDouble() * 3;
  }

  double _toward(double value, double target, double amount) =>
      value < target ? min(target, value + amount) : max(target, value - amount);
}
