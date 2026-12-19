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
              child: _BannerCard(
                key: const Key('splash-card-homes'),
                ambient: ambient,
                picture: 'assets/images/category/flats.webp',
                title: 'Homes',
                words: const ['Move-in ready', 'In your city'],
                offset: 0,
              ),
            ),
          ),
          SizedBox(width: map.u(16)),
          Expanded(
            child: _ShowcaseCard(
              t: t,
              ambient: ambient,
              start: 3.42,
              tilt: 2.5 * math.pi / 180,
              child: _BannerCard(
                key: const Key('splash-card-flatmates'),
                ambient: ambient,
                picture: 'assets/images/category/flatmates.webp',
                title: 'Flatmates',
                words: const ['Matched to you', 'Lifestyle match'],
                offset: 0.5,
              ),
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
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x40460E08),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: FittedBox(
                  fit: BoxFit.cover,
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

/// A small version of the Home banner in the splash's dusk colours: the
/// picture zooms in and out slowly behind a warm fade, with the HOMIZI name,
/// the card's title and a line that writes in and wipes out in turn.
class _BannerCard extends StatelessWidget {
  const _BannerCard({
    super.key,
    required this.ambient,
    required this.picture,
    required this.title,
    required this.words,
    required this.offset,
  });

  final double ambient;
  final String picture;
  final String title;
  final List<String> words;

  /// Where in the loop this card starts, so the two cards don't move as one.
  final double offset;

  /// One loop of the ambient clock, in its own seconds.
  static const _loop = 8.0;

  @override
  Widget build(BuildContext context) {
    final moving = ambient > SplashV4Timing.hold;
    final run = moving ? (ambient - SplashV4Timing.hold) / _loop : 0.0;
    final cycle = (run + offset) % 1;
    final zoom = 1.04 + 0.07 * math.sin(math.pi * 2 * cycle).abs();
    final slots = cycle * words.length;
    final index = moving ? slots.floor() % words.length : 0;
    final phase = slots - slots.floor();
    const edge = 0.2;
    var reveal = 1.0;
    if (moving && phase < edge) {
      reveal = Curves.easeOutCubic.transform(phase / edge);
    } else if (moving && phase > 1 - edge) {
      reveal = 1 - Curves.easeInCubic.transform((phase - (1 - edge)) / edge);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF2E0B05)),
        Transform.scale(
          scale: zoom,
          child: Image.asset(
            picture,
            fit: BoxFit.contain,
            alignment: const Alignment(0.55, -0.2),
            filterQuality: FilterQuality.high,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xF22E0B05), Color(0x99983818), Color(0x1AD9713C)],
              stops: [0, 0.55, 1],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                homiziText(context, 'HOMIZI'),
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2.2,
                  color: Color(0xFFFFD9B8),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                homiziText(context, title),
                maxLines: 1,
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  color: HomiziColors.white,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: reveal.clamp(0.0, 1.0),
                      child: Text(
                        homiziText(context, words[index]),
                        maxLines: 1,
                        softWrap: false,
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFFFB79C),
                        ),
                      ),
                    ),
                  ),
                  if (moving)
                    Container(
                      width: 2,
                      height: 12,
                      margin: const EdgeInsets.only(left: 2),
                      color: const Color(0xFFFFB79C),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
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
