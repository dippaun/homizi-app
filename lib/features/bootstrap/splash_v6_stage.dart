import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/bootstrap/splash_v4_math.dart';

/// Timing of the v6 splash, in seconds.
///
/// The logo wheel rolls in on orange, the word slides out, the sky deepens
/// from burnt orange to bright orange while the lockup glides up, a white
/// wave rises, and the welcome copy, the four features and the two choices
/// arrive in order.
abstract final class SplashV6Timing {
  static const rollStart = 0.15;
  static const rollEnd = 1.05;
  static const glideStart = 1.1;
  static const glideEnd = 1.6;
  static const wordStart = 1.2;
  static const wordEnd = 1.75;
  static const skyStart = 1.75;
  static const skyEnd = 2.7;
  static const waveStart = 2.0;
  static const waveEnd = 2.95;
  static const embersStart = 2.3;
  static const pillsStart = 2.75;
  static const headlineStart = 2.95;
  static const sublineStart = 3.2;
  static const featuresStart = 3.45;
  static const featureGap = 0.16;
  static const buttonsStart = 4.35;
  static const sheenStart = 4.9;
  static const sheenEnd = 5.6;

  /// Settled frame used for reduced motion and widget tests.
  static const settled = 6.5;
}

/// Sky stops from the approved splash: deep burnt orange at the top,
/// brightening to orange where the wave meets it.
const splashV6SkyStops = <double>[0, .12, .24, .32, .37, 1];
const splashV6SkyColors = <Color>[
  Color(0xFFA0280A),
  Color(0xFFC83812),
  Color(0xFFF0501E),
  Color(0xFFFA703A),
  Color(0xFFFF8C5C),
  Color(0xFFFF8C5C),
];

/// Share of the screen height where the wave settles.
const splashV6WaveTop = 0.335;

/// Features shown under the wave, each with a studio picture.
class SplashV6Feature {
  const SplashV6Feature(this.asset, this.title, this.line, [this.match]);

  final String asset;
  final String title;
  final String line;
  final int? match;
}

const splashV6Features = <SplashV6Feature>[
  SplashV6Feature(
    'assets/images/choice/glass_2bhk.webp',
    'Homes that match',
    'A match % on every home',
    96,
  ),
  SplashV6Feature(
    'assets/images/choice/glass_flatmates_men.webp',
    'Flatmates like you',
    'Matched on how you live',
    92,
  ),
  SplashV6Feature(
    'assets/images/choice/glass_room.webp',
    'Post a home easily',
    'Photos room by room, live fast',
  ),
  SplashV6Feature(
    'assets/images/choice/home_house.webp',
    'Homi House',
    'Your group, rent split fairly',
  ),
];

double _clamp(double v) => v.clamp(0.0, 1.0);
double splashV6Progress(double t, double a, double b) =>
    _clamp((t - a) / (b - a));
double _easeOut(double p) => 1 - math.pow(1 - _clamp(p), 3).toDouble();
double _easeInOut(double p) {
  final x = _clamp(p);
  return x < .5 ? 4 * x * x * x : 1 - math.pow(-2 * x + 2, 3) / 2;
}

double _spring(double p) {
  if (p <= 0) {
    return 0;
  }
  if (p >= 1) {
    return 1;
  }
  const c = 1.5;
  final q = p - 1;
  return 1 + (c + 1) * q * q * q + c * q * q;
}

/// Match badge value while it counts up.
int splashV6BadgeValue(double t, double start, int target) {
  final v = (target * _easeOut(splashV6Progress(t, start, start + .9))).round();
  return math.max(1, v);
}

/// Plays the v6 splash, then leaves the welcome choices tappable.
///
/// Reduced motion and widget tests open on the settled frame so sign-in
/// stays one tap away.
class SplashV6Stage extends StatefulWidget {
  const SplashV6Stage({
    super.key,
    required this.onGetStarted,
    required this.onHasAccount,
    required this.restoring,
    this.error,
  });

  final VoidCallback onGetStarted;
  final VoidCallback onHasAccount;
  final bool restoring;
  final String? error;

  @override
  State<SplashV6Stage> createState() => _SplashV6StageState();
}

class _SplashV6StageState extends State<SplashV6Stage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  var _t = SplashV6Timing.settled;
  var _play = false;
  var _armed = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      if (!mounted) {
        return;
      }
      setState(() => _t = elapsed.inMicroseconds / 1e6);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final play = _allowsMotion(context);
    if (_armed && play == _play) {
      return;
    }
    _armed = true;
    _play = play;
    if (!play) {
      if (_ticker.isActive) {
        _ticker.stop();
      }
      _t = SplashV6Timing.settled;
      return;
    }
    _t = 0;
    if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  bool _allowsMotion(BuildContext context) {
    final tests = WidgetsBinding.instance.runtimeType.toString().contains(
      'Test',
    );
    if (tests) {
      return false;
    }
    return TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    final ready = t >= SplashV6Timing.buttonsStart + .2 || !_play;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        final waveTop = h * splashV6WaveTop;
        final columnW = math.min(w, 430.0) - 48;
        final bottom = 12 + MediaQuery.paddingOf(context).bottom;
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: SplashV6Painter(
                    t: t,
                    wordmark: homiziText(context, 'HOMIZI'),
                  ),
                ),
              ),
            ),
            // The painted lockup has no text in the tree; this keeps it
            // readable by screen readers and findable in tests.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: waveTop,
              child: const Semantics(
                key: Key('splash-wordmark'),
                label: 'HOMIZI',
                header: true,
                child: SizedBox.expand(),
              ),
            ),
            Positioned(
              left: (w - columnW) / 2,
              width: math.max(0, columnW),
              top: waveTop + 34,
              bottom: bottom,
              child: IgnorePointer(
                ignoring: !ready,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: math.max(120, columnW),
                    child: _Welcome(
                      t: t,
                      restoring: widget.restoring,
                      error: widget.error,
                      onGetStarted: widget.onGetStarted,
                      onHasAccount: widget.onHasAccount,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({
    required this.t,
    required this.restoring,
    required this.onGetStarted,
    required this.onHasAccount,
    this.error,
  });

  final double t;
  final bool restoring;
  final String? error;
  final VoidCallback onGetStarted;
  final VoidCallback onHasAccount;

  Widget _rise(double start, Widget child, {double dy = 14}) {
    final p = _easeOut(splashV6Progress(t, start, start + .45));
    return Opacity(
      opacity: p,
      child: Transform.translate(offset: Offset(0, (1 - p) * dy), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (var i = 0; i < splashFeaturePills.length; i++)
              _rise(
                SplashV6Timing.pillsStart + i * .1,
                _Pill(
                  label: homiziText(context, splashFeaturePills[i]),
                  checked: i == 0,
                ),
                dy: 10,
              ),
          ],
        ),
        const SizedBox(height: 12),
        _rise(
          SplashV6Timing.headlineStart,
          Semantics(
            label: homiziText(context, 'Find a home. Find your people.'),
            child: const _Headline(),
          ),
        ),
        const SizedBox(height: 10),
        _rise(
          SplashV6Timing.sublineStart,
          Text(
            homiziText(
              context,
              'Homes and flatmates matched to how you live, in your city.',
            ),
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              height: 20 / 14,
              color: HomiziColors.muted,
            ),
          ),
        ),
        const SizedBox(height: 18),
        _Features(t: t),
        const SizedBox(height: 14),
        _rise(
          SplashV6Timing.buttonsStart,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (restoring)
                const _Restoring()
              else ...[
                FilledButton(
                  key: const Key('splash-sign-in'),
                  onPressed: onGetStarted,
                  style: FilledButton.styleFrom(
                    backgroundColor: HomiziColors.primary,
                    foregroundColor: HomiziColors.white,
                    minimumSize: const Size.fromHeight(52),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(homiziText(context, 'Get started')),
                  ),
                ),
                const SizedBox(height: 4),
                TextButton(
                  key: const Key('splash-has-account'),
                  onPressed: onHasAccount,
                  style: TextButton.styleFrom(
                    foregroundColor: HomiziColors.ink,
                    minimumSize: const Size.fromHeight(44),
                    textStyle: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      homiziText(context, 'I already have an account'),
                    ),
                  ),
                ),
              ],
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: HomiziColors.ink, fontSize: 14),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontFamily: 'PlusJakartaSans',
      fontSize: 29,
      height: 34 / 29,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.6,
      color: HomiziColors.ink,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(homiziText(context, 'Find a home.'), style: style),
        Text(homiziText(context, 'Find your people.'), style: style),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.checked});

  final String label;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: HomiziColors.primaryTint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (checked) ...[
            Container(
              width: 14,
              height: 14,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: HomiziColors.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check,
                size: 10,
                color: HomiziColors.white,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            maxLines: 1,
            style: const TextStyle(
              fontFamily: 'Inter',
              color: HomiziColors.primary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _Features extends StatelessWidget {
  const _Features({required this.t});

  final double t;

  @override
  Widget build(BuildContext context) {
    Widget cell(int i) {
      final f = splashV6Features[i];
      final start =
          SplashV6Timing.featuresStart + i * SplashV6Timing.featureGap;
      final p = _spring(splashV6Progress(t, start, start + .6));
      final a = splashV6Progress(t, start, start + .3);
      final drift =
          math.sin(t * 1.6 + start * 4) *
          2 *
          splashV6Progress(t, start + .6, start + 1.2);
      return Opacity(
        opacity: a,
        child: Transform.translate(
          offset: Offset(0, (1 - p) * 24 + drift),
          child: SizedBox(
            height: 114,
            child: Column(
              children: [
                SizedBox(
                  height: 66,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.bottomCenter,
                    children: [
                      Positioned(
                        bottom: 0,
                        child: Container(
                          width: 70,
                          height: 8,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(99),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x2E172033),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Image.asset(
                        f.asset,
                        height: 66,
                        width: 120,
                        fit: BoxFit.contain,
                        alignment: Alignment.bottomCenter,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                      if (f.match != null && t > start + .4)
                        Positioned(
                          right: 0,
                          top: 0,
                          child: _Badge(
                            value: splashV6BadgeValue(t, start + .4, f.match!),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  homiziText(context, f.title),
                  maxLines: 1,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: HomiziColors.ink,
                  ),
                ),
                Text(
                  homiziText(context, f.line),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: HomiziColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: cell(0)),
            const SizedBox(width: 14),
            Expanded(child: cell(1)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: cell(2)),
            const SizedBox(width: 14),
            Expanded(child: cell(3)),
          ],
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      padding: const EdgeInsets.only(left: 7, right: 9),
      decoration: BoxDecoration(
        color: HomiziColors.white,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: HomiziColors.logoOrange, width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: HomiziColors.logoOrange,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            '$value% match',
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: HomiziColors.primary,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _Restoring extends StatelessWidget {
  const _Restoring();

  @override
  Widget build(BuildContext context) {
    return const Column(
      key: Key('splash-restoring'),
      children: [
        SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: HomiziColors.primary,
          ),
        ),
        SizedBox(height: 14),
        Text('Signing you back in…', style: TextStyle(color: HomiziColors.ink)),
      ],
    );
  }
}

/// Paints the sky, embers, wave and the HOMIZI lockup for time [t].
class SplashV6Painter extends CustomPainter {
  SplashV6Painter({required this.t, required this.wordmark});

  final double t;
  final String wordmark;

  static double _rnd(int i) {
    final x = math.sin(i * 127.1 + 311.7) * 43758.5453;
    return x - x.floorToDouble();
  }

  Path _wave(Size s, double base, double amp, double ph, double ph2) {
    final p = Path()..moveTo(0, s.height + 2);
    for (var x = 0.0; x <= s.width + 4; x += 4) {
      final u = x / s.width;
      p.lineTo(
        x,
        base +
            amp * math.sin(u * math.pi * 1.15 + ph) +
            amp * .35 * math.sin(u * math.pi * 2.6 + ph2),
      );
    }
    return p
      ..lineTo(s.width, s.height + 2)
      ..close();
  }

  void _wheel(Canvas c, Offset o, double side, double angle) {
    c
      ..save()
      ..translate(o.dx, o.dy)
      ..rotate(angle);
    final stroke = side * .075;
    c.drawCircle(
      Offset.zero,
      side * .46 - stroke / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = HomiziColors.white,
    );
    final k = side * .2;
    final g = side * .06;
    final sp = k * 2 + g;
    for (var r = 0; r < 2; r++) {
      for (var q = 0; q < 2; q++) {
        final x = -sp / 2 + q * (k + g);
        final y = -sp / 2 + r * (k + g);
        c
          ..drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x, y, k, k),
              Radius.circular(k * .25),
            ),
            Paint()..color = HomiziColors.white,
          )
          ..drawCircle(
            Offset(x + k / 2, y + k / 2),
            k * .17,
            Paint()..color = HomiziColors.logoOrange,
          );
      }
    }
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final u = math.min(math.min(w, 480) / 390, h / 844);
    final full = Offset.zero & size;

    // Orange field, then the sky deepens into the approved gradient.
    canvas.drawRect(full, Paint()..color = HomiziColors.logoOrange);
    final sky = _easeInOut(
      splashV6Progress(t, SplashV6Timing.skyStart, SplashV6Timing.skyEnd),
    );
    if (sky > 0) {
      canvas.drawRect(
        full,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              for (final c in splashV6SkyColors) c.withValues(alpha: sky),
            ],
            stops: splashV6SkyStops,
          ).createShader(full),
      );
    }

    // Embers drifting up through the sky.
    final embers = _easeOut(
      splashV6Progress(
        t,
        SplashV6Timing.embersStart,
        SplashV6Timing.embersStart + .9,
      ),
    );
    if (embers > 0) {
      final dot = Paint();
      for (var i = 0; i < 64; i++) {
        final ex = _rnd(i + 1);
        final ey = _rnd(i + 101) * .6;
        final er = .6 + _rnd(i + 201) * 1.2;
        final ea = .15 + _rnd(i + 301) * .4;
        final es = .004 + _rnd(i + 401) * .012;
        final ep = _rnd(i + 501) * 6.28;
        final y = ((ey - es * t * 3) % .34 + .34) % .34;
        final x = ex + .01 * math.sin(t * .8 + ep);
        final tw = .55 + .45 * math.sin(t * 2.2 + ep);
        final a = ea * tw * embers * (y > .03 ? 1 : y / .03);
        dot.color = const Color(0xFFFFECE0).withValues(alpha: _clamp(a));
        canvas.drawCircle(Offset(x * w, y * h), er * u, dot);
      }
    }

    // The white wave rises with a soft spring and keeps swaying.
    final wp = splashV6Progress(
      t,
      SplashV6Timing.waveStart,
      SplashV6Timing.waveEnd,
    );
    final rise = wp < 1 ? _spring(wp) : 1.0;
    if (rise > 0) {
      final base = h - (h - splashV6WaveTop * h) * rise;
      final ph = t * .9;
      final amp = (22 + 5 * math.sin(t * .7)) * u;
      canvas
        ..drawPath(
          _wave(size, base - 16 * u, amp * .9, ph + 1.3, ph * 1.3 + .5),
          Paint()..color = const Color(0x59FFECE2),
        )
        ..drawPath(
          _wave(size, base - 6 * u, amp, ph - .2, ph * 1.1),
          Paint()
            ..color = const Color(0x3D5A1905)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * u),
        )
        ..drawPath(
          _wave(size, base, amp, ph - .2, ph * 1.1),
          Paint()..color = HomiziColors.white,
        );
    }

    // Lockup: the wheel rolls in spinning, glides aside, the word slides
    // out from behind it, then the pair glides up above the wave.
    final mv = _easeInOut(
      splashV6Progress(t, SplashV6Timing.skyStart, SplashV6Timing.skyEnd - .05),
    );
    final scale = 1.35 + (1 - 1.35) * mv;
    final side = 50 * u * scale;
    final fs = 26 * u * scale;
    final ls = 7 * u * scale;
    final gap = 16 * u * scale;
    final letters = <TextPainter>[
      for (final ch in wordmark.characters)
        TextPainter(
          text: TextSpan(
            text: ch,
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: fs,
              fontWeight: FontWeight.w800,
              color: HomiziColors.white,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    final wordW =
        letters.fold<double>(0, (a, p) => a + p.width) +
        ls * (letters.length - 1);
    final total = side + gap + wordW;
    final cy = (h * .5) * (1 - mv) + (h * .237) * mv;
    final roll = _easeOut(
      splashV6Progress(t, SplashV6Timing.rollStart, SplashV6Timing.rollEnd),
    );
    final glide = _easeInOut(
      splashV6Progress(t, SplashV6Timing.glideStart, SplashV6Timing.glideEnd),
    );
    final centre = w / 2;
    final lockX = w / 2 - total / 2 + side / 2;
    var cx = -side + (centre + side) * roll;
    cx = cx * (1 - glide) + lockX * glide;
    final angle = glide <= 0 ? (cx - centre) / (side * .46) : 0.0;
    if (t > SplashV6Timing.rollStart) {
      _wheel(canvas, Offset(cx, cy), side, angle);
    }
    final reveal = _easeOut(
      splashV6Progress(t, SplashV6Timing.wordStart, SplashV6Timing.wordEnd),
    );
    if (reveal > 0) {
      final left = lockX + side / 2 + 2;
      final layer = Rect.fromLTRB(left, cy - fs, w, cy + fs);
      canvas
        ..save()
        ..clipRect(layer)
        ..saveLayer(
          layer,
          Paint()..color = Color.fromRGBO(255, 255, 255, reveal),
        );
      var x = lockX + side / 2 + gap - (1 - reveal) * wordW * .5;
      for (final p in letters) {
        p.paint(canvas, Offset(x, cy - p.height / 2));
        x += p.width + ls;
      }
      final sheen = splashV6Progress(
        t,
        SplashV6Timing.sheenStart,
        SplashV6Timing.sheenEnd,
      );
      if (sheen > 0 && sheen < 1) {
        final bx = lockX - 40 * u + (total + 100 * u) * _easeInOut(sheen);
        canvas.drawRect(
          layer,
          Paint()
            ..blendMode = BlendMode.srcATop
            ..shader = LinearGradient(
              colors: const [
                Color(0x00FFD6B4),
                Color(0xE6FFD6B4),
                Color(0x00FFD6B4),
              ],
            ).createShader(Rect.fromLTRB(bx - 34 * u, 0, bx + 24 * u, 1)),
        );
      }
      canvas
        ..restore()
        ..restore();
    }

    for (final p in letters) {
      p.dispose();
    }

    // Short fade in from orange at the very start.
    final fade = 1 - _easeOut(splashV6Progress(t, 0, .25));
    if (fade > 0) {
      canvas.drawRect(
        full,
        Paint()..color = HomiziColors.logoOrange.withValues(alpha: fade),
      );
    }
  }

  @override
  bool shouldRepaint(SplashV6Painter old) =>
      old.t != t || old.wordmark != wordmark;
}
