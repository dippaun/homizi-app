import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/ui/kit/homizi_page_dots.dart';

/// The colour a percentage is shown in: red below 50, orange from 50 to 69,
/// yellow from 70 to 79 and green from 80.
Color waterScoreColor(int percent) {
  if (percent >= 80) return HomiziColors.success;
  if (percent >= 70) return HomiziColors.brandGolden;
  if (percent >= 50) return HomiziColors.logoOrange;
  return HomiziColors.brandVermilion;
}

/// The colour of the number inside the circle. White sits on red, orange and
/// green water; yellow water takes ink, never white. Below 50 the number sits
/// above the water, on the light tint, so it takes the band colour.
Color waterScoreTextColor(int percent) {
  if (percent < 50) return HomiziColors.brandDeepRed;
  if (percent >= 70 && percent < 80) return HomiziColors.ink;
  return HomiziColors.white;
}

/// A percentage drawn as a borderless circle that fills with moving water up
/// to [percent], coloured by [waterScoreColor]. The number counts up as the
/// water rises. With reduced motion the circle shows filled and still.
class HomiziWaterScore extends StatefulWidget {
  const HomiziWaterScore({
    required this.percent,
    this.size = 72,
    this.label,
    this.labelKey,
    this.caption,
    super.key,
  });

  /// 0 to 100. Null shows a dash on an empty circle.
  final int? percent;
  final double size;

  /// Replaces the counted percent, for example `~82%`.
  final String? label;
  final Key? labelKey;

  /// A small word under the number, such as "fit".
  final String? caption;

  @override
  State<HomiziWaterScore> createState() => _HomiziWaterScoreState();
}

class _HomiziWaterScoreState extends State<HomiziWaterScore>
    with TickerProviderStateMixin {
  late final AnimationController _rise = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still =
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled ||
        !HomiziStoryBars.autoplay;
    if (still) {
      _still = true;
      _rise.value = 1;
      _wave.stop();
    } else if (!_rise.isAnimating && _rise.value == 0) {
      _still = false;
      _rise.forward();
      _wave.repeat();
    }
  }

  @override
  void didUpdateWidget(HomiziWaterScore oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.percent != widget.percent && !_still) {
      _rise.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _rise.dispose();
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.percent?.clamp(0, 100);
    final color = value == null ? HomiziColors.muted : waterScoreColor(value);
    final textColor = value == null
        ? HomiziColors.muted
        : waterScoreTextColor(value);
    final onWater = textColor == HomiziColors.white;
    return Semantics(
      label: value == null ? 'No score yet' : '$value percent',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: Listenable.merge([_rise, _wave]),
        builder: (context, _) {
          final t = Curves.easeOutCubic.transform(_rise.value);
          final shown = value == null ? null : (value * t).round();
          return SizedBox.square(
            dimension: widget.size,
            child: CustomPaint(
              painter: _WaterPainter(
                level: value == null ? 0 : value / 100 * t,
                phase: _wave.value * math.pi * 2,
                color: color,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.label ?? (shown == null ? '—' : '$shown%'),
                      key: widget.labelKey,
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontWeight: FontWeight.w800,
                        fontSize: widget.size * 0.26,
                        height: 1,
                        color: textColor,
                        shadows: onWater
                            ? [
                                Shadow(
                                  color: Color.lerp(
                                    color,
                                    HomiziColors.ink,
                                    0.6,
                                  )!.withValues(alpha: 0.55),
                                  blurRadius: 3,
                                  offset: const Offset(0, 1),
                                ),
                              ]
                            : null,
                      ),
                    ),
                    if (widget.caption != null)
                      Text(
                        widget.caption!,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                          fontSize: widget.size * 0.13,
                          height: 1.3,
                          color: textColor,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WaterPainter extends CustomPainter {
  _WaterPainter({
    required this.level,
    required this.phase,
    required this.color,
  });

  /// 0 to 1: how high the water stands.
  final double level;

  /// Wave offset in radians.
  final double phase;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final circle = Path()..addOval(rect);
    final light = Color.lerp(color, HomiziColors.white, 0.9)!;
    final lighter = Color.lerp(color, HomiziColors.white, 0.97)!;
    canvas.drawShadow(circle, color.withValues(alpha: 0.5), 4, false);
    canvas.drawPath(
      circle,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.36, -0.48),
          radius: 0.95,
          colors: [lighter, light],
        ).createShader(rect),
    );
    if (level <= 0) return;
    canvas.save();
    canvas.clipPath(circle);
    final top = size.height * (1 - level);
    final amp = size.height * 0.035;
    Path wave(double shift, double lift) {
      final path = Path()..moveTo(0, size.height);
      for (var x = 0.0; x <= size.width; x += 2) {
        final y =
            top +
            lift +
            math.sin(x / size.width * math.pi * 2 + phase + shift) * amp;
        path.lineTo(x, y);
      }
      return path
        ..lineTo(size.width, size.height)
        ..close();
    }

    canvas.drawPath(
      wave(math.pi * 0.7, -amp * 0.6),
      Paint()..color = Color.lerp(color, HomiziColors.white, 0.45)!,
    );
    canvas.drawPath(
      wave(0, 0),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(color, HomiziColors.white, 0.12)!,
            color,
            Color.lerp(color, HomiziColors.ink, 0.22)!,
          ],
          stops: const [0, 0.5, 1],
        ).createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WaterPainter oldDelegate) {
    return oldDelegate.level != level ||
        oldDelegate.phase != phase ||
        oldDelegate.color != color;
  }
}
