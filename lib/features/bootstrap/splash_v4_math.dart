import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:homizi/core/brand/homizi_mark.dart';

/// Approved v4 splash timing, in seconds, taken from the canvas reference.
abstract final class SplashV4Timing {
  /// Logo wheel starts rolling in from the left.
  static const rollStart = 0.25;

  /// Wheel reaches the centre.
  static const rollEnd = 1.17;

  /// End of the small settle bounce. The wordmark starts here.
  static const glideStart = 1.25;

  /// Lockup finished gliding apart on the orange field.
  static const glideEnd = 2.0;

  /// Waves, sheet, and the move up to the header.
  static const sceneStart = 2.15;
  static const sceneEnd = 3.35;

  /// White sheet begins to rise.
  static const sheetStart = 2.25;

  /// Skyline, stars, and clouds.
  static const skyStart = 2.6;

  /// Settled welcome. The exit morph has not started.
  static const hold = 4.7;

  /// Welcome copy leaves and the sheet eases toward sign-in.
  static const exitStart = 4.95;

  /// Sheet morph finished.
  static const exitEnd = 6.15;
}

/// Feature pills on the welcome sheet. Never "Zero brokerage".
const splashFeaturePills = <String>[
  'Verified listings',
  'Smart match',
  'Move-in ready',
];

/// CSS cubic-bezier as a unit-progress function.
double Function(double) splashCubic(
  double x1,
  double y1,
  double x2,
  double y2,
) {
  final cx = 3 * x1;
  final bx = 3 * (x2 - x1) - cx;
  final ax = 1 - cx - bx;
  final cy = 3 * y1;
  final by = 3 * (y2 - y1) - cy;
  final ay = 1 - cy - by;
  double sampleX(double t) => ((ax * t + bx) * t + cx) * t;
  double sampleY(double t) => ((ay * t + by) * t + cy) * t;
  double slopeX(double t) => (3 * ax * t + 2 * bx) * t + cx;
  return (double x) {
    if (x <= 0) {
      return 0;
    }
    if (x >= 1) {
      return 1;
    }
    var t = x;
    for (var i = 0; i < 8; i++) {
      final error = sampleX(t) - x;
      if (error.abs() < 1e-6) {
        return sampleY(t);
      }
      final slope = slopeX(t);
      if (slope.abs() < 1e-6) {
        break;
      }
      t -= error / slope;
    }
    var lo = 0.0;
    var hi = 1.0;
    t = x;
    for (var i = 0; i < 40; i++) {
      final error = sampleX(t);
      if ((error - x).abs() < 1e-7) {
        break;
      }
      if (x > error) {
        lo = t;
      } else {
        hi = t;
      }
      t = (lo + hi) / 2;
    }
    return sampleY(t);
  };
}

final splashEaseOut = splashCubic(0.22, 1, 0.36, 1);
final splashEaseIO = splashCubic(0.65, 0, 0.35, 1);
final splashEaseCss = splashCubic(0.25, 0.1, 0.25, 1);
final splashEaseSheet = splashCubic(0.16, 1, 0.3, 1);

double splashClamp(double value, [double min = 0, double max = 1]) =>
    math.min(max, math.max(min, value));

double splashLerp(double a, double b, double t) => a + (b - a) * t;

double splashProg(double t, double start, double end) =>
    splashClamp((t - start) / (end - start));

/// Slight overshoot used by the badges and showcase cards.
double splashSpring(double progress) {
  if (progress <= 0) {
    return 0;
  }
  if (progress >= 1) {
    return 1;
  }
  const c = 1.35;
  final q = progress - 1;
  return 1 + (c + 1) * q * q * q + c * q * q;
}

/// Deterministic 0..1 value. Matches the canvas reference.
double splashRnd(num seed) {
  final x = math.sin(seed * 127.1 + 311.7) * 43758.5453;
  return x - x.floorToDouble();
}

/// One warm wave layer. [base] is the rest height in the 1080×1920 design.
class SplashWaveLayer {
  const SplashWaveLayer({
    required this.base,
    required this.amplitude,
    required this.shape,
    required this.alt,
  });

  final double base;
  final double amplitude;
  final List<double> shape;
  final List<double> alt;
}

const splashWaveLayers = <SplashWaveLayer>[
  SplashWaveLayer(
    base: 250,
    amplitude: 70,
    shape: [0.2, -0.9, 0.6, -0.3],
    alt: [0.9, 0.3, -0.8, 0.2],
  ),
  SplashWaveLayer(
    base: 330,
    amplitude: 80,
    shape: [-0.4, -0.6, 0.9, 0.1],
    alt: [0.3, -0.2, -0.9, 0.7],
  ),
  SplashWaveLayer(
    base: 415,
    amplitude: 85,
    shape: [0.1, -1.0, 0.5, 0.6],
    alt: [-0.6, 0.6, 0.4, -0.8],
  ),
  SplashWaveLayer(
    base: 500,
    amplitude: 90,
    shape: [-0.3, -0.8, 0.8, 0.2],
    alt: [0.6, 0.1, -0.9, 0.4],
  ),
  SplashWaveLayer(
    base: 590,
    amplitude: 95,
    shape: [0.3, -0.9, 0.4, 0.7],
    alt: [-0.4, 0.7, -0.2, -0.9],
  ),
];

const splashSheetA = (base: 760.0, pts: [40.0, 150.0, -150.0, -60.0]);
const splashSheetB = (base: 690.0, pts: [-70.0, -190.0, 150.0, 50.0]);

/// Four design-space Y values for a cubic wave, left to right.
List<double> splashWaveEdge({
  required double base,
  required double amplitude,
  required double phase,
  required List<double> shape,
}) {
  double sway(int k) => amplitude * math.sin(phase + k * 1.7);
  return [
    base + shape[0] * amplitude * 0.9 + sway(0) * 0.5,
    base + shape[1] * amplitude + sway(1),
    base + shape[2] * amplitude + sway(2),
    base + shape[3] * amplitude * 0.9 + sway(3) * 0.5,
  ];
}

/// How far the welcome copy has left, 0 at the hold and 1 after the morph.
double splashContentOut(double t) =>
    splashEaseCss(splashProg(t, SplashV4Timing.exitStart, 5.45));

/// Sheet shape blend, 0 on the welcome wave and 1 on the sign-in wave.
double splashSheetMorph(double t) => splashEaseIO(
  splashProg(t, SplashV4Timing.exitStart, SplashV4Timing.exitEnd),
);

/// Fade and slide for one welcome element.
class SplashStagger {
  const SplashStagger({required this.opacity, required this.dy});

  final double opacity;
  final double dy;

  static SplashStagger at(double t, double start, {double duration = 0.55}) {
    final out = splashContentOut(t);
    final progress = splashProg(t, start, start + duration);
    return SplashStagger(
      opacity:
          splashClamp(splashProg(t, start, start + duration * 0.7)) * (1 - out),
      dy: (1 - splashEaseOut(progress)) * 46 + out * -30,
    );
  }
}

/// Logo and wordmark placement in the 1080×1920 design.
class SplashV4Lockup {
  SplashV4Lockup({required this.t, required this.wordWidth});

  final double t;

  /// Width of `HOMIZI` at the centre font size.
  final double wordWidth;

  static const logoSide0 = 320.0;
  static const font0 = 112.0;
  static const gap0 = 52.0;
  static const headerScale = 0.40;
  static const designW = 1080.0;
  static const designH = 1920.0;

  double get wheelRadius => logoSide0 * HomiziLogoGeometry.ringOuter;

  double get _stopX => designW / 2;

  double get _lockLeft => (designW - (logoSide0 + gap0 + wordWidth)) / 2;

  double get _logoCx0 => _lockLeft + logoSide0 / 2;

  double get _logoCy0 => designH / 2;

  double get wordX0 => _lockLeft + logoSide0 + gap0;

  double get _logoSide1 => logoSide0 * headerScale;

  double get _font1 => font0 * headerScale;

  double get _logoCx1 => 72 + _logoSide1 / 2;

  double get _logoCy1 => 150 + _logoSide1 / 2;

  double get wordX1 => 72 + _logoSide1 + gap0 * headerScale;

  /// 0 at the centre lockup, 1 in the top-left header.
  double get move => splashEaseIO(
    splashProg(t, SplashV4Timing.sceneStart, SplashV4Timing.sceneEnd),
  );

  double get _roll => splashEaseOut(
    splashProg(t, SplashV4Timing.rollStart, SplashV4Timing.rollEnd),
  );

  double get wheelCenterX {
    var wheelX = splashLerp(-wheelRadius, _stopX, _roll);
    if (t > 1.13 && t < SplashV4Timing.glideStart) {
      final q = splashProg(t, 1.13, SplashV4Timing.glideStart);
      wheelX += math.sin(q * math.pi) * 9 * (1 - q);
    }
    if (t < SplashV4Timing.glideStart) {
      return wheelX;
    }
    final glide = splashEaseIO(
      splashProg(t, SplashV4Timing.glideStart, SplashV4Timing.glideEnd),
    );
    return splashLerp(_stopX, _logoCx0, glide);
  }

  /// Clockwise roll, upright once the wheel reaches the centre.
  double get wheelAngle {
    if (t >= SplashV4Timing.glideStart) {
      return 0;
    }
    return (wheelCenterX - _stopX) / wheelRadius;
  }

  double get logoCenterX => splashLerp(wheelCenterX, _logoCx1, move);

  double get logoCenterY => splashLerp(_logoCy0, _logoCy1, move);

  double get logoSide => splashLerp(logoSide0, _logoSide1, move);

  double get fontSize => splashLerp(font0, _font1, move);

  double get wordX {
    final reveal = splashEaseOut(
      splashProg(t, SplashV4Timing.glideStart, SplashV4Timing.glideEnd),
    );
    final startX = _stopX - wordWidth - 4;
    return splashLerp(splashLerp(startX, wordX0, reveal), wordX1, move);
  }

  /// Wordmark is hidden until it starts sliding out from behind the wheel.
  double get wordOpacity => t <= SplashV4Timing.glideStart ? 0 : lockOpacity;

  double get lockOpacity => 1 - splashEaseCss(splashProg(t, 5.0, 5.45));

  /// Orange disc behind the ring while the wordmark passes across the field.
  double get backingAlpha =>
      1 -
      splashEaseCss(
        splashProg(t, SplashV4Timing.glideEnd, SplashV4Timing.sceneStart),
      );

  bool get logoVisible => t >= SplashV4Timing.rollStart && lockOpacity > 0;

  static double letterSpacing(double fontSize) => fontSize * 2.8 / 18;
}

/// Maps the 1080×1920 design onto a viewport without stretching circles.
class SplashMap {
  const SplashMap(this.size);

  final Size size;

  static const designW = 1080.0;
  static const designH = 1920.0;

  bool get wide => size.width / size.height > designW / designH;

  /// Uniform scale for the logo, type, and cards.
  double get scale => wide ? size.height / designH : size.width / designW;

  /// Horizontal inset when the window is wider than the design.
  double get stageLeft => wide ? (size.width - designW * scale) / 2 : 0;

  /// Vertical scale for waves, the sheet, and the skyline.
  ///
  /// Tall phones stretch this so the sheet meets the bottom of the screen.
  /// Wide windows keep it uniform and centre the stage.
  double get bgSy => wide ? scale : size.height / designH;

  double x(double designX) => stageLeft + designX * scale;

  double y(double designY) => designY * bgSy;

  double u(double design) => design * scale;

  double bx(double designX) => designX / designW * size.width;

  double by(double designY) => y(designY);
}
