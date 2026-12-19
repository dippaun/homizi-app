import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/ui/kit/homizi_page_dots.dart';

/// Edge-to-edge HOMIZI banner on Home: a real building photo that zooms in
/// slowly behind a dark fade, the HOMIZI name, then "Find the best" with the
/// last word wiping out right to left and the next one writing in.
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
    height: 1.2,
    fontWeight: FontWeight.w800,
    color: HomiziColors.white,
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
    return SizedBox(
      key: const Key('home-tagline-banner'),
      height: 150,
      child: OverflowBox(
        minWidth: width,
        maxWidth: width,
        child: Semantics(
          label: homiziText(
            context,
            'HOMIZI. Find the best flat, flatmate, PG, room or villa.',
          ),
          excludeSemantics: true,
          child: ColoredBox(
            color: HomiziColors.ink,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedBuilder(
                  animation: _loop,
                  builder: (context, child) => Transform.scale(
                    // One slow zoom in and out over the whole word loop.
                    scale: 1.02 + 0.06 * math.sin(math.pi * _loop.value),
                    child: child,
                  ),
                  child: Image.asset(
                    'assets/images/real/exterior.webp',
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xB3172033), Color(0xE6172033)],
                    ),
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      homiziText(context, 'HOMIZI'),
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2.8,
                        color: HomiziColors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: AnimatedBuilder(
                          animation: _loop,
                          builder: (context, _) => _line(context, slot),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      homiziText(
                        context,
                        'Verified owners · zero brokerage · everything at HOMIZI',
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xBFFFFFFF),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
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
                    style: _lineStyle.copyWith(color: HomiziColors.logoOrange),
                  ),
                ),
              ),
              Container(
                width: 3,
                height: 24,
                margin: const EdgeInsets.only(left: 3),
                decoration: BoxDecoration(
                  color: HomiziColors.logoOrange,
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
