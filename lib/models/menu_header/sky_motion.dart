import 'dart:math';

// One loop of the sky
const skyLoopSeconds = 60.0;

class SkyTower {
  // Fractions of sky width and top height
  final double x;
  final double width;
  final double height;

  const SkyTower({required this.x, required this.width, required this.height});
}

class PlanePass {
  final double progress;
  final double fade;
  final bool rightward;
  final double heightFraction;

  const PlanePass({required this.progress, required this.fade, required this.rightward, required this.heightFraction});
}

List<SkyTower> skyTowers({int count = 16}) {
  final random = Random(11);
  return [
    for (var i = 0; i < count; i++)
      SkyTower(
        x: (i + random.nextDouble() * 0.6) / count,
        width: 0.04 + random.nextDouble() * 0.04,
        height: 0.3 + 0.7 * random.nextDouble(),
      ),
  ];
}

// 0 outside, 1 inside, ramped
double skyWindow(double t, double start, double end, {double fade = 0.02}) {
  if (t <= start || t >= end) return 0;
  return min(1.0, min((t - start) / fade, (end - t) / fade));
}

// Fades in, holds, fades out over 0..1
double skyFade(double progress, double fadeIn, double fadeOut) =>
    min(1.0, min(progress / fadeIn, (1 - progress) / fadeOut));

PlanePass? planePassAt(double t) {
  if (t > 0.04 && t < 0.20) {
    return PlanePass(
      progress: (t - 0.04) / 0.16,
      fade: skyWindow(t, 0.04, 0.20),
      rightward: true,
      heightFraction: 0.32,
    );
  }
  if (t > 0.56 && t < 0.72) {
    return PlanePass(
      progress: (t - 0.56) / 0.16,
      fade: skyWindow(t, 0.56, 0.72),
      rightward: false,
      heightFraction: 0.45,
    );
  }
  return null;
}

// Searchlight tilt, whole cycles per loop
double beamAngle(double t, int index) {
  if (index == 0) return -0.3 + 0.55 * sin(2 * pi * 2 * t);
  return 0.3 - 0.55 * sin(2 * pi * (3 * t + 0.3));
}

double raidStrength(double t) => max(skyWindow(t, 0.30, 0.40), skyWindow(t, 0.82, 0.92));

// Raids swell the constant lights
double policeEnvelope(double t) => 0.55 + 0.45 * raidStrength(t);

// -1 red side, 1 blue side
double policeBeat(double t, {double offset = 0}) => sin(2 * pi * 1.5 * t * skyLoopSeconds + offset);

class PatrolCar {
  // Whole crossings per loop
  final int crossings;
  final bool rightward;
  final double phase;

  // 0 curb, 1 far side
  final double lane;

  const PatrolCar({required this.crossings, required this.rightward, required this.phase, required this.lane});
}

const patrolCars = [
  PatrolCar(crossings: 4, rightward: true, phase: 0.1, lane: 0),
  PatrolCar(crossings: 3, rightward: false, phase: 0.55, lane: 1),
  PatrolCar(crossings: 6, rightward: true, phase: 0.65, lane: 0),
];

// Extra range, cars start offscreen
const _carMargin = 0.12;

// Width fraction, null when offscreen
double? patrolCarX(PatrolCar car, double t) {
  final cycle = (car.phase + (car.rightward ? 1 : -1) * car.crossings * t) % 1;
  final x = -_carMargin + (1 + 2 * _carMargin) * cycle;
  return x < -0.04 || x > 1.04 ? null : x;
}

class HelicopterScene {
  final bool fromLeft;

  // 0 out of sight, 1 hovering
  final double arrival;
  final bool leaving;

  // 0 retracted, 1 down to the roof
  final double ropes;

  // One 0 to 1 slide per trooper
  final List<double> descent;
  final double spotlight;

  // Radians off the vertical
  final double spotAngle;
  final double rotor;

  const HelicopterScene({
    required this.fromLeft,
    required this.arrival,
    required this.leaving,
    required this.ropes,
    required this.descent,
    required this.spotlight,
    required this.spotAngle,
    required this.rotor,
  });
}

const _helicopterRuns = 3;
const _helicopterTroopers = 3;

// Already arriving at t=0
const _helicopterOffset = 0.05;

double skyEase(double x) => x * x * (3 - 2 * x);

// Eased step from start to end
double skyRamp(double u, double start, double end) => skyEase(((u - start) / (end - start)).clamp(0.0, 1.0));

HelicopterScene? helicopterAt(double t) {
  final shifted = t * _helicopterRuns + _helicopterOffset;
  final run = shifted.floor();
  final u = shifted - run;
  if (u >= 0.88) return null;
  final leaving = u >= 0.7;
  final hover = min(skyRamp(u, 0.12, 0.22), 1 - skyRamp(u, 0.62, 0.72));
  final seconds = t * skyLoopSeconds;
  final sweep = sin(2 * pi * seconds / 3);
  return HelicopterScene(
    fromLeft: (run % _helicopterRuns).isEven,
    arrival: leaving ? 1 - skyRamp(u, 0.7, 0.88) : skyRamp(u, 0.0, 0.2),
    leaving: leaving,
    ropes: min(skyRamp(u, 0.22, 0.3), 1 - skyRamp(u, 0.62, 0.7)),
    descent: [for (var i = 0; i < _helicopterTroopers; i++) skyRamp(u, 0.28 + i * 0.07, 0.42 + i * 0.07)],
    spotlight: min(skyRamp(u, 0.02, 0.1), 1 - skyRamp(u, 0.78, 0.88)),
    spotAngle: (1 - hover) * 0.5 * sweep + hover * 0.04 * sweep,
    rotor: seconds * 24 % 1,
  );
}
