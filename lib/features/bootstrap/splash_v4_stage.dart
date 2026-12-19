import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/bootstrap/splash_v4_math.dart';
import 'package:homizi/features/bootstrap/splash_v4_painter.dart';

/// Plays the approved v4 splash, then leaves the welcome choices tappable.
///
/// Reduced motion, and widget tests, open on the settled sheet so sign-in
/// stays one tap away. A tap plays the S-wave morph, then opens the existing
/// auth route. Signed-in sessions never wait here: the router still sends
/// them home.
class SplashV4Stage extends StatefulWidget {
  const SplashV4Stage({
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
  State<SplashV4Stage> createState() => _SplashV4StageState();
}

class _SplashV4StageState extends State<SplashV4Stage>
    with TickerProviderStateMixin {
  late final AnimationController _intro;
  late final AnimationController _ambient;
  late final AnimationController _exit;
  var _play = false;
  var _armed = false;
  var _leaving = false;
  var _exitAmbient = SplashV4Timing.hold;
  VoidCallback? _afterExit;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4700),
    );
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );
    _exit = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    );
    _intro.addStatusListener((status) {
      if (status == AnimationStatus.completed &&
          mounted &&
          _play &&
          !_leaving) {
        _ambient.repeat();
      }
    });
    _exit.addStatusListener((status) {
      if (status != AnimationStatus.completed || !mounted) {
        return;
      }
      final next = _afterExit;
      _afterExit = null;
      next?.call();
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
      _intro.stop();
      _ambient.stop();
      return;
    }
    if (!_intro.isAnimating && _intro.value == 0 && !_leaving) {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _ambient.dispose();
    _exit.dispose();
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

  double get _t {
    if (!_play) {
      return SplashV4Timing.hold;
    }
    if (_leaving) {
      return splashLerp(
        SplashV4Timing.hold,
        SplashV4Timing.exitEnd,
        _exit.value,
      );
    }
    if (_intro.value < 1) {
      return _intro.value * SplashV4Timing.hold;
    }
    return SplashV4Timing.hold;
  }

  double get _ambientNow {
    if (!_play) {
      return SplashV4Timing.hold;
    }
    if (_leaving) {
      return _exitAmbient + (_t - SplashV4Timing.hold);
    }
    if (_intro.value < 1) {
      return _intro.value * SplashV4Timing.hold;
    }
    return SplashV4Timing.hold + _ambient.value * 8;
  }

  void _choose(VoidCallback action) {
    if (_leaving) {
      return;
    }
    if (!_play) {
      _leaving = true;
      action();
      return;
    }
    _leaving = true;
    _afterExit = action;
    _exitAmbient = _ambientNow;
    _ambient.stop();
    _exit.forward();
  }

  double _wordWidth(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
        text: 'HOMIZI',
        style: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontWeight: FontWeight.w800,
          fontSize: SplashV4Lockup.font0,
          letterSpacing: SplashV4Lockup.letterSpacing(SplashV4Lockup.font0),
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: TextScaler.noScaling,
    )..layout();
    return painter.width;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_intro, _ambient, _exit]),
      builder: (context, _) {
        final t = _t;
        final ambient = _ambientNow;
        final map = SplashMap(MediaQuery.sizeOf(context));
        final lockup = SplashV4Lockup(t: t, wordWidth: _wordWidth(context));
        final ready = SplashStagger.at(t, 3.42).opacity > 0.8 && !_leaving;
        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: SplashV4Painter(t: t, ambient: ambient),
              ),
            ),
            _MatchBadge(map: map, t: t, ambient: ambient),
            _KeyBadge(map: map, t: t, ambient: ambient),
            _WelcomeColumn(
              map: map,
              t: t,
              ambient: ambient,
              enabled: ready,
              restoring: widget.restoring,
              error: widget.error,
              onGetStarted: () => _choose(widget.onGetStarted),
              onHasAccount: () => _choose(widget.onHasAccount),
            ),
            _Wordmark(map: map, lockup: lockup),
            if (lockup.logoVisible) _Wheel(map: map, lockup: lockup),
          ],
        );
      },
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.map, required this.lockup});

  final SplashMap map;
  final SplashV4Lockup lockup;

  @override
  Widget build(BuildContext context) {
    final font = map.u(lockup.fontSize);
    final cut = map.x(lockup.logoCenterX);
    final top = _clearedTop(
      context,
      map.y(lockup.logoCenterY) - font * 0.55,
      map,
    );
    return IgnorePointer(
      child: ClipRect(
        clipper: _EmergeClipper(cut),
        child: Stack(
          children: [
            Positioned(
              left: map.x(lockup.wordX),
              top: top,
              child: Opacity(
                opacity: lockup.wordOpacity.clamp(0, 1),
                child: Text(
                  'HOMIZI',
                  key: const Key('splash-wordmark'),
                  semanticsLabel: 'HOMIZI',
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontWeight: FontWeight.w800,
                    fontSize: font,
                    height: 1,
                    letterSpacing: SplashV4Lockup.letterSpacing(font),
                    color: HomiziColors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Wheel extends StatelessWidget {
  const _Wheel({required this.map, required this.lockup});

  final SplashMap map;
  final SplashV4Lockup lockup;

  @override
  Widget build(BuildContext context) {
    final side = map.u(lockup.logoSide);
    final top = _clearedTop(context, map.y(lockup.logoCenterY) - side / 2, map);
    return Positioned(
      left: map.x(lockup.logoCenterX) - side / 2,
      top: top,
      child: IgnorePointer(
        child: Opacity(
          opacity: lockup.lockOpacity.clamp(0, 1),
          child: Transform.rotate(
            angle: lockup.wheelAngle * (1 - lockup.move),
            child: CustomPaint(
              size: Size.square(side),
              painter: SplashWheelPainter(backingAlpha: lockup.backingAlpha),
            ),
          ),
        ),
      ),
    );
  }
}

double _clearedTop(BuildContext context, double top, SplashMap map) {
  final safe = MediaQuery.paddingOf(context).top + 4;
  if (top >= safe) {
    return top;
  }
  // Only nudge the header lockup. The wheel at centre is already clear.
  if (top > map.size.height * 0.3) {
    return top;
  }
  return safe;
}

class _EmergeClipper extends CustomClipper<Rect> {
  const _EmergeClipper(this.cutX);

  final double cutX;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(cutX, -400, size.width + 40, size.height + 400);

  @override
  bool shouldReclip(covariant _EmergeClipper oldClipper) =>
      oldClipper.cutX != cutX;
}

class _WelcomeColumn extends StatelessWidget {
  const _WelcomeColumn({
    required this.map,
    required this.t,
    required this.ambient,
    required this.enabled,
    required this.restoring,
    required this.onGetStarted,
    required this.onHasAccount,
    this.error,
  });

  final SplashMap map;
  final double t;
  final double ambient;
  final bool enabled;
  final bool restoring;
  final String? error;
  final VoidCallback onGetStarted;
  final VoidCallback onHasAccount;

  @override
  Widget build(BuildContext context) {
    final gutter = map.u(66);
    final columnW = SplashMap.designW * map.scale - gutter * 2;
    final bottom = 12 + MediaQuery.paddingOf(context).bottom;
    return Positioned(
      left: map.stageLeft + gutter,
      width: math.max(0, columnW),
      top: map.y(940),
      bottom: 0,
      child: IgnorePointer(
        ignoring: !enabled,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: math.max(120, columnW),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _slide(SplashStagger.at(t, 3), const _PillRow()),
                  SizedBox(height: map.u(28)),
                  _slide(SplashStagger.at(t, 3.14), const _Headline()),
                  SizedBox(height: map.u(18)),
                  _slide(SplashStagger.at(t, 3.28), const _Subline()),
                  SizedBox(height: map.u(18)),
                  _Cards(map: map, t: t, ambient: ambient),
                  SizedBox(height: map.u(16)),
                  _slide(
                    SplashStagger.at(t, 3.42),
                    restoring
                        ? const _Restoring()
                        : _PrimaryButton(onPressed: onGetStarted),
                  ),
                  if (!restoring) ...[
                    SizedBox(height: map.u(12)),
                    _slide(
                      SplashStagger.at(t, 3.54),
                      _SecondaryButton(onPressed: onHasAccount),
                    ),
                  ],
                  if (error != null) ...[
                    SizedBox(height: map.u(12)),
                    Text(
                      error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: HomiziColors.ink,
                        fontSize: map.u(32),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _slide(SplashStagger stagger, Widget child) {
    return Opacity(
      opacity: stagger.opacity.clamp(0, 1),
      child: Transform.translate(
        offset: Offset(0, map.u(stagger.dy)),
        child: child,
      ),
    );
  }
}

class _PillRow extends StatelessWidget {
  const _PillRow();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final label in splashFeaturePills)
          _FeaturePill(
            label: homiziText(context, label),
            checked: label == splashFeaturePills.first,
          ),
      ],
    );
  }
}

class _FeaturePill extends StatelessWidget {
  const _FeaturePill({required this.label, required this.checked});

  final String label;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: HomiziColors.primaryTint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (checked) ...[
            Container(
              width: 18,
              height: 18,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: HomiziColors.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check,
                size: 12,
                color: HomiziColors.white,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                color: HomiziColors.primary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontFamily: 'PlusJakartaSans',
      fontSize: 34,
      height: 1.05,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.8,
      color: HomiziColors.ink,
    );
    return Semantics(
      label: homiziText(context, 'Find a home. Find your people.'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(homiziText(context, 'Find a home.'), style: style),
          Text(homiziText(context, 'Find your people.'), style: style),
        ],
      ),
    );
  }
}

class _Subline extends StatelessWidget {
  const _Subline();

  @override
  Widget build(BuildContext context) {
    return Text(
      homiziText(
        context,
        'Homes and flatmates matched to how you live, in your city.',
      ),
      style: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 15.5,
        height: 1.35,
        color: HomiziColors.muted,
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      key: const Key('splash-sign-in'),
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: HomiziColors.primary,
        foregroundColor: HomiziColors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(homiziText(context, 'Get started')),
      ),
    );
  }
}

class _SecondaryButton extends StatelessWidget {
  const _SecondaryButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      key: const Key('splash-has-account'),
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: HomiziColors.ink,
        backgroundColor: HomiziColors.soft,
        minimumSize: const Size.fromHeight(52),
        side: const BorderSide(color: Color(0xFFE2DCD5)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(homiziText(context, 'I already have an account')),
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

class _Cards extends StatelessWidget {
  const _Cards({required this.map, required this.t, required this.ambient});

  final SplashMap map;
  final double t;
  final double ambient;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: map.u(250),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _ShowcaseCard(
              t: t,
              ambient: ambient,
              start: 3.30,
              tilt: -2.5 * math.pi / 180,
              child: _HomesCard(t: t, ambient: ambient, start: 3.30),
            ),
          ),
          SizedBox(width: map.u(16)),
          Expanded(
            child: _ShowcaseCard(
              t: t,
              ambient: ambient,
              start: 3.42,
              tilt: 2.5 * math.pi / 180,
              child: _FlatmatesCard(t: t, start: 3.42),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShowcaseCard extends StatelessWidget {
  const _ShowcaseCard({
    required this.t,
    required this.ambient,
    required this.start,
    required this.tilt,
    required this.child,
  });

  final double t;
  final double ambient;
  final double start;
  final double tilt;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final progress = splashProg(t, start, start + 0.70);
    final sprung = splashSpring(progress);
    final opacity =
        splashClamp(splashProg(t, start, start + 0.35)) *
        (1 - splashEaseCss(splashProg(t, 4.95, 5.22)));
    final breathe =
        math.sin(ambient * 1.5 + start) *
        3 *
        splashClamp((progress - 0.6) / 0.4);
    return Opacity(
      opacity: opacity.clamp(0, 1),
      child: Transform.translate(
        offset: Offset(0, (1 - sprung) * 36 + breathe),
        child: Transform.rotate(
          angle: tilt * sprung,
          child: Transform.scale(
            scale: splashLerp(0.92, 1, sprung),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: HomiziColors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: HomiziColors.line),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x24171A21),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(width: 210, height: 116, child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HomesCard extends StatelessWidget {
  const _HomesCard({
    required this.t,
    required this.ambient,
    required this.start,
  });

  final double t;
  final double ambient;
  final double start;

  @override
  Widget build(BuildContext context) {
    final light = splashProg(t, start + 0.35, start + 1.25);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) {
                return const LinearGradient(
                  colors: [
                    Color(0x00FFFFFF),
                    Color(0xFFFFFFFF),
                    Color(0xFFFFFFFF),
                  ],
                  stops: [0, 0.16, 1],
                ).createShader(rect);
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/images/category/flats.webp',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                  CustomPaint(
                    painter: _WindowGlowPainter(light: light, time: ambient),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  homiziText(context, 'Homes'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: HomiziColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  homiziText(context, 'Move-in ready'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: HomiziColors.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  homiziText(context, 'In your city'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    color: HomiziColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Window centres on the 240×217 flats artwork, with the face they sit on.
const _flatWindows = <(double, double, bool)>[
  (64, 47, true),
  (82, 44, true),
  (63, 69, true),
  (81, 66, true),
  (63, 91, true),
  (81, 88, true),
  (62, 113, true),
  (80, 110, true),
  (62, 134, true),
  (80, 131, true),
  (107, 60, false),
  (132, 66, false),
  (107, 82, false),
  (132, 88, false),
  (107, 104, false),
  (132, 110, false),
  (107, 126, false),
  (132, 132, false),
];

class _WindowGlowPainter extends CustomPainter {
  const _WindowGlowPainter({required this.light, required this.time});

  final double light;
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    if (light <= 0 || size.isEmpty) {
      return;
    }
    const artW = 240.0;
    const artH = 217.0;
    final fit = math.min(size.width / artW, size.height / artH);
    final left = (size.width - artW * fit) / 2;
    final top = (size.height - artH * fit) / 2;
    for (var i = 0; i < _flatWindows.length; i++) {
      if (i % 6 == 4) {
        continue;
      }
      final window = _flatWindows[i];
      final on = splashEaseCss(
        splashProg(light, (i % 7) * 0.07, (i % 7) * 0.07 + 0.42),
      );
      if (on <= 0) {
        continue;
      }
      final pulse = 0.72 + 0.28 * math.sin(time * 2.1 + i * 1.3);
      final center = Offset(left + window.$1 * fit, top + window.$2 * fit);
      final radius = (window.$3 ? 7.5 : 8.5) * fit * 2.2;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Color.fromRGBO(255, 214, 110, 0.9 * on * pulse),
              const Color(0x00FFAA3C),
            ],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WindowGlowPainter oldDelegate) {
    return oldDelegate.light != light || oldDelegate.time != time;
  }
}

class _FlatmatesCard extends StatelessWidget {
  const _FlatmatesCard({required this.t, required this.start});

  final double t;
  final double start;

  @override
  Widget build(BuildContext context) {
    final sweep = splashEaseOut(splashProg(t, start + 0.30, start + 1.35));
    final percent = (96 * sweep).round();
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 8, 8),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: CustomPaint(
              painter: _MatchRingPainter(sweep: sweep),
              child: Center(
                child: Text(
                  '$percent%',
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: HomiziColors.ink,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  homiziText(context, 'Flatmates'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: HomiziColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  homiziText(context, 'Matched to you'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: HomiziColors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  homiziText(context, 'Lifestyle match'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    color: HomiziColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchRingPainter extends CustomPainter {
  const _MatchRingPainter({required this.sweep});

  final double sweep;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 4;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = HomiziColors.field;
    canvas.drawCircle(center, radius, track);
    if (sweep <= 0) {
      return;
    }
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..shader = const LinearGradient(
        colors: [HomiziColors.logoOrange, HomiziColors.brandGolden],
      ).createShader(Offset.zero & size);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep * 0.96 * math.pi * 2,
      false,
      arc,
    );
    _person(canvas, center + const Offset(-8, 2), 10, HomiziColors.primary);
    _person(canvas, center + const Offset(8, 2), 10, HomiziColors.brandDarkRed);
  }

  void _person(Canvas canvas, Offset center, double s, Color color) {
    final paint = Paint()..color = color;
    canvas.drawCircle(center + Offset(0, -s * 0.35), s * 0.28, paint);
    final path = Path()
      ..moveTo(center.dx - s * 0.46, center.dy + s * 0.45)
      ..quadraticBezierTo(
        center.dx - s * 0.46,
        center.dy - s * 0.05,
        center.dx,
        center.dy - s * 0.05,
      )
      ..quadraticBezierTo(
        center.dx + s * 0.46,
        center.dy - s * 0.05,
        center.dx + s * 0.46,
        center.dy + s * 0.45,
      )
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _MatchRingPainter oldDelegate) {
    return oldDelegate.sweep != sweep;
  }
}

class _MatchBadge extends StatelessWidget {
  const _MatchBadge({
    required this.map,
    required this.t,
    required this.ambient,
  });

  final SplashMap map;
  final double t;
  final double ambient;

  @override
  Widget build(BuildContext context) {
    final progress = splashProg(t, 2.70, 3.45);
    if (progress <= 0) {
      return const SizedBox.shrink();
    }
    final sprung = splashSpring(progress);
    final out = splashEaseCss(splashProg(t, 5, 5.45));
    final opacity = splashClamp(splashProg(t, 2.70, 3.05)) * (1 - out);
    final bob = math.sin(ambient * 1.6) * map.u(7);
    final cx = map.x(806);
    final cy =
        map.y(318 + (1 - sprung) * 40) +
        bob -
        map.u(splashSheetMorph(t) * 18 + out * 90);
    final width = math.min(map.u(372), map.size.width - 24);
    final height = math.max(32.0, map.u(72));
    final left = (cx - width / 2)
        .clamp(12.0, math.max(12.0, map.size.width - width - 12))
        .toDouble();
    return Positioned(
      left: left,
      top: cy - height / 2,
      width: width,
      height: height,
      child: IgnorePointer(
        child: Opacity(
          opacity: opacity.clamp(0, 1),
          child: Transform.scale(
            scale: splashLerp(0.86, 1, sprung),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: HomiziColors.white,
                borderRadius: BorderRadius.circular(height),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x52601606),
                    blurRadius: 16,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _Pair(),
                      const SizedBox(width: 8),
                      Text(
                        homiziText(context, '94% match'),
                        style: TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontWeight: FontWeight.w800,
                          fontSize: math.max(13, map.u(32)),
                          color: HomiziColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Pair extends StatelessWidget {
  const _Pair();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 36,
      height: 28,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            child: _Avatar(
              color: HomiziColors.primary,
              fill: HomiziColors.primaryTint,
            ),
          ),
          Positioned(
            left: 14,
            child: _Avatar(
              color: HomiziColors.brandDarkRed,
              fill: Color(0xFFFFE3D6),
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.color, required this.fill});

  final Color color;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      child: Icon(Icons.person, size: 14, color: color),
    );
  }
}

class _KeyBadge extends StatelessWidget {
  const _KeyBadge({required this.map, required this.t, required this.ambient});

  final SplashMap map;
  final double t;
  final double ambient;

  @override
  Widget build(BuildContext context) {
    final progress = splashProg(t, 2.95, 3.65);
    if (progress <= 0) {
      return const SizedBox.shrink();
    }
    final sprung = splashSpring(progress);
    final out = splashEaseCss(splashProg(t, 5.05, 5.50));
    final opacity = splashClamp(splashProg(t, 2.95, 3.30)) * (1 - out);
    final dx = math.sin(ambient * 1.1) * map.u(10);
    final dy = math.cos(ambient * 1.4) * map.u(9);
    final cx = map.x(944) + dx;
    final cy =
        map.y(478) +
        dy +
        map.u((1 - sprung) * 30) -
        map.u(splashSheetMorph(t) * 30 + out * 90);
    final side = map.u(84);
    return Positioned(
      left: cx - side / 2,
      top: cy - side / 2,
      width: side,
      height: side,
      child: IgnorePointer(
        child: Opacity(
          opacity: opacity.clamp(0, 1),
          child: Transform.rotate(
            angle: math.sin(ambient * 0.9) * 0.10 - 0.12,
            child: Transform.scale(
              scale: splashLerp(0.8, 1, sprung),
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  color: HomiziColors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x52601606),
                      blurRadius: 14,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.vpn_key_outlined,
                  color: HomiziColors.logoOrange,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
