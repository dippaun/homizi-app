import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/ui/kit/homizi_page_dots.dart';

/// HOMIZI banner on Home (canvas Home.dc.html): an orange sky with the
/// HOMIZI name and "Find a home. Find your people.", soft waves into the
/// white page, a picture for the current word, "Find the best" with the
/// word writing in and wiping out, and three promise pills.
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
    fontSize: 23,
    height: 28 / 23,
    letterSpacing: -0.6,
    fontWeight: FontWeight.w800,
    color: HomiziColors.ink,
  );

  /// One picture per word, in the same order as [HomiziTaglineBanner.words].
  static const _pictures = [
    'role_home',
    'hero_flatmates_roof',
    'role_pg',
    'home_master_room',
    'role_owner',
  ];

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return SizedBox(
      key: const Key('home-tagline-banner'),
      height: 236,
      child: OverflowBox(
        minWidth: width,
        maxWidth: width,
        child: AnimatedBuilder(
          animation: _loop,
          builder: (context, _) {
            const words = HomiziTaglineBanner.words;
            final t = _loop.value * words.length;
            final index = t.floor() % words.length;
            return Stack(
              children: [
                const Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: 150,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFFA0280A),
                          Color(0xFFC83812),
                          Color(0xFFF0501E),
                          Color(0xFFFA703A),
                          Color(0xFFFF8C5C),
                        ],
                        stops: [0, 0.32, 0.64, 0.84, 1],
                      ),
                    ),
                  ),
                ),
                const Positioned.fill(
                  child: CustomPaint(painter: _WavePainter()),
                ),
                Positioned(
                  right: 16,
                  top: 30,
                  width: 135,
                  height: 126,
                  child: ExcludeSemantics(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 600),
                      child: Image.asset(
                        'assets/images/choice/${_pictures[index]}.webp',
                        key: ValueKey(index),
                        fit: BoxFit.contain,
                        alignment: Alignment.bottomCenter,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 20,
                  top: 18,
                  child: Text(
                    homiziText(context, 'HOMIZI'),
                    style: const TextStyle(
                      fontFamily: 'Fraunces',
                      fontSize: 17,
                      height: 1,
                      letterSpacing: 3,
                      fontWeight: FontWeight.w700,
                      color: HomiziColors.white,
                    ),
                  ),
                ),
                Positioned(
                  left: 20,
                  top: 44,
                  width: 190,
                  child: Semantics(
                    label: homiziText(
                      context,
                      'HOMIZI. Find a home. Find your people.',
                    ),
                    excludeSemantics: true,
                    child: Text(
                      '${homiziText(context, 'Find a home.')}\n'
                      '${homiziText(context, 'Find your people.')}',
                      style: _heroLine,
                    ),
                  ),
                ),
                Positioned(
                  left: 20,
                  top: 128,
                  right: 170,
                  child: Semantics(
                    label: homiziText(
                      context,
                      'Find the best flat, flatmate, PG, room or villa.',
                    ),
                    excludeSemantics: true,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topLeft,
                      child: _line(context),
                    ),
                  ),
                ),
                const Positioned(
                  left: 20,
                  right: 12,
                  bottom: 16,
                  child: _PromiseChips(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _line(BuildContext context) {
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(homiziText(context, 'Find the best'), style: _lineStyle),
        Row(
          mainAxisSize: MainAxisSize.min,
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
              margin: const EdgeInsets.only(left: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFF75620),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The three promise pills along the bottom of the banner.
class _PromiseChips extends StatelessWidget {
  const _PromiseChips();

  @override
  Widget build(BuildContext context) {
    Widget pill(String label, {bool tick = false}) => Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0EA),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tick) ...[
            Container(
              width: 14,
              height: 14,
              decoration: const BoxDecoration(
                color: Color(0xFFF75620),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 10,
                color: HomiziColors.white,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            homiziText(context, label),
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFFF75620),
            ),
          ),
        ],
      ),
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          pill('Verified listings', tick: true),
          const SizedBox(width: 6),
          pill('Smart match'),
          const SizedBox(width: 6),
          pill('Move-in ready'),
        ],
      ),
    );
  }
}

/// The canvas hero lines: Fraunces italic in white.
const _heroLine = TextStyle(
  fontFamily: 'Fraunces',
  fontSize: 15.5,
  height: 1.3,
  fontStyle: FontStyle.italic,
  fontWeight: FontWeight.w500,
  fontVariations: [FontVariation('wght', 500)],
  color: Color(0xF2FFFFFF),
);

/// The canvas waves where the orange sky meets the white page.
class _WavePainter extends CustomPainter {
  const _WavePainter();

  /// One wave: [base] and [amp] in a 240-high box, [phase] in turns.
  Path _wave(Size size, double base, double amp, double phase) {
    final k = size.height / 240;
    final path = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= size.width + 4; x += 4) {
      final turn = x / size.width + phase;
      path.lineTo(x, (base + amp * math.sin(turn * 2 * math.pi)) * k);
    }
    return path
      ..lineTo(size.width, size.height)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawPath(
        _wave(size, 102, 10, 0.75),
        Paint()..color = const Color(0x59FFECE2),
      )
      ..drawPath(
        _wave(size, 109, 11.6, 0.1),
        Paint()
          ..color = const Color(0x3D5A1905)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      )
      ..drawPath(
        _wave(size, 115, 11.6, 0.1),
        Paint()..color = HomiziColors.white,
      );
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) => false;
}
