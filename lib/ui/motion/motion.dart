import 'package:flutter/animation.dart';

/// Shared motion timings from the handoff animation guide.
abstract final class Motion {
  static const tap = Duration(milliseconds: 120);
  static const quick = Duration(milliseconds: 200);
  static const base = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 520);
  static const stagger = Duration(milliseconds: 60);

  static const enter = Cubic(0.2, 0.8, 0.2, 1);
  static const pop = Cubic(0.3, 1.4, 0.5, 1);

  static const rise = 12.0;
}
