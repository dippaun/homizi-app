import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/ui/kit/homizi_page_dots.dart';

/// HOMIZI banner on Home: an edge-to-edge orange band with the HOMIZI name,
/// "Find a home. Find your people." and the HOMIZI homes picture over a soft
/// wave, then "Find the best" on the page with the last word wiping out and
/// the next one writing in, and three promise chips.
class HomiziTaglineBanner extends StatefulWidget {
  const HomiziTaglineBanner({super.key});

  /// The words that follow "Find the best", in order.
  static const words = ['flat', 'flatmate', 'PG', 'room', 'villa'];

  /// How long each word stays, wipe included.
  static const perWord = Duration(milliseconds: 6400);

  @override
  State<HomiziTaglineBanner> createState() => _HomiziTaglineBannerState();
}

class _HomiziTaglineBannerState extends State<HomiziTaglineBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: HomiziTaglineBanner.perWord * HomiziTaglineBanner.words.length,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still =
        MediaQuery.disableAnimationsOf(context) || !HomiziStoryBars.autoplay;
    if (still) {
      _loop.stop();
      _loop.value = 0;
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  static const _lineStyle = TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 26,
    height: 1.2,
    fontWeight: FontWeight.w800,
    color: HomiziColors.ink,
  );

  double _widest(BuildContext context) {
    var widest = 0.0;
    for (final word in HomiziTaglineBanner.words) {
      final painter = TextPainter(
        text: TextSpan(text: homiziText(context, word), style: _lineStyle),
        textDirection: Directionality.of(context),
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return widest;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final slot = _widest(context) + 1;
    return Column(
      key: const Key('home-tagline-banner'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 150,
          child: OverflowBox(
            minWidth: width,
            maxWidth: width,
            child: Semantics(
              label: homiziText(
                context,
                'HOMIZI. Find a home. Find your people.',
              ),
              excludeSemantics: true,
              child: const _WaveHero(),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
          label: homiziText(
            context,
            'Find the best flat, flatmate, PG, room or villa.',
          ),
          excludeSemantics: true,
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: AnimatedBuilder(
                animation: _loop,
                builder: (context, _) => _line(context, slot),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final chip in const [
              'Verified listings',
              'Smart match',
              'Move-in ready',
            ])
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: HomiziColors.primaryTint,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  homiziText(context, chip),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: HomiziColors.primary,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _line(BuildContext context, double slot) {
    const words = HomiziTaglineBanner.words;
    final t = _loop.value * words.length;
    final index = t.floor() % words.length;
    final phase = t - t.floor();
    // Writes in over the first 18%, wipes out over the last 18%.
    const edge = 0.18;
    double reveal;
    if (!_loop.isAnimating) {
      reveal = 1;
    } else if (phase < edge) {
      reveal = Curves.easeOutCubic.transform(phase / edge);
    } else if (phase > 1 - edge) {
      reveal = 1 - Curves.easeInCubic.transform((phase - (1 - edge)) / edge);
    } else {
      reveal = 1;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(homiziText(context, 'Find the best '), style: _lineStyle),
        SizedBox(
          width: slot + 6,
          child: Row(
            children: [
              ClipRect(
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: reveal,
                  child: Text(
                    homiziText(context, words[index]),
                    key: const Key('home-tagline-word'),
                    style: _lineStyle.copyWith(color: HomiziColors.primary),
                  ),
                ),
              ),
              Container(
                width: 3,
                height: 24,
                margin: const EdgeInsets.only(left: 3),
                decoration: BoxDecoration(
                  color: HomiziColors.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The orange band: warm gradient, HOMIZI name and line on the left, the
/// HOMIZI homes picture on the right, and a white wave along the bottom.
class _WaveHero extends StatelessWidget {
  const _WaveHero();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
              stops: [0, 0.45, 1],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.topLeft,
              radius: 1.1,
              colors: [Color(0x73FFB79C), Color(0x00FFB79C)],
            ),
          ),
        ),
        Positioned(
          right: 8,
          top: 6,
          bottom: 18,
          child: Image.asset(
            'assets/images/choice/splash_homes.webp',
            width: 150,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const SizedBox(width: 150),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 170, 30),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  homiziText(context, 'HOMIZI'),
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                    color: HomiziColors.white,
                  ),
                ),
                const SizedBox(height: 10),
                Text(homiziText(context, 'Find a home.'), style: _heroLine),
                Text(
                  homiziText(context, 'Find your people.'),
                  style: _heroLine,
                ),
              ],
            ),
          ),
        ),
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 28,
          child: CustomPaint(painter: _WavePainter()),
        ),
      ],
    );
  }
}

/// The canvas hero lines: Fraunces italic in white.
const _heroLine = TextStyle(
  fontFamily: 'Fraunces',
  fontSize: 19,
  height: 1.3,
  fontStyle: FontStyle.italic,
  fontWeight: FontWeight.w500,
  fontVariations: [FontVariation('wght', 500)],
  color: HomiziColors.white,
);

/// The soft wave where the orange band meets the page.
class _WavePainter extends CustomPainter {
  const _WavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final back = Path()
      ..moveTo(0, h * 0.55)
      ..cubicTo(w * 0.25, h * 0.05, w * 0.5, h * 0.95, w * 0.75, h * 0.35)
      ..cubicTo(w * 0.88, h * 0.05, w * 0.95, h * 0.2, w, h * 0.3)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(back, Paint()..color = const Color(0x40FFFFFF));
    final front = Path()
      ..moveTo(0, h * 0.8)
      ..cubicTo(w * 0.3, h * 0.35, w * 0.6, h * 1.05, w, h * 0.55)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(front, Paint()..color = HomiziColors.soft);
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) => false;
}
