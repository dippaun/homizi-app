import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:homizi/core/brand/homizi_mark.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// The one HOMIZI loader.
///
/// The canvas has no loader board of its own, so this is the logo motion
/// from Splash.dc.html: the HOMIZI mark rolls like a wheel. It stands in for
/// every spinner in the app: page loads, button busy states, pull to
/// refresh and the web boot screen (web/index.html draws the same mark).
///
/// Orange on white by default. Pass [color] white on an orange button.
/// Reduced motion keeps the mark still.
class HomiziLoader extends StatefulWidget {
  const HomiziLoader({
    this.size = 44,
    this.color = HomiziColors.logoOrange,
    this.label,
    this.semanticsLabel = 'Loading',
    super.key,
  });

  /// Side of the mark. 16 to 20 inside a button, 40 to 64 on a page.
  final double size;
  final Color color;

  /// A line under the mark, such as "Loading your priorities".
  final String? label;
  final String semanticsLabel;

  @override
  State<HomiziLoader> createState() => _HomiziLoaderState();
}

class _HomiziLoaderState extends State<HomiziLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _roll = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still =
        MediaQuery.maybeDisableAnimationsOf(context) == true ||
        !TickerMode.valuesOf(context).enabled;
    if (still) {
      _roll.stop();
    } else if (!_roll.isAnimating) {
      _roll.repeat();
    }
  }

  @override
  void dispose() {
    _roll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mark = AnimatedBuilder(
      animation: _roll,
      builder: (context, child) {
        // One full turn a cycle, easing in and out like a wheel that
        // rolls, settles and rolls again.
        final turn = Curves.easeInOutCubic.transform(_roll.value);
        return Transform.rotate(angle: turn * math.pi * 2, child: child);
      },
      child: HomiziMark(size: widget.size, color: widget.color),
    );
    final label = widget.label;
    return Semantics(
      key: const Key('homizi-loader'),
      label: homiziText(context, widget.semanticsLabel),
      liveRegion: true,
      child: ExcludeSemantics(
        child: label == null
            ? SizedBox.square(dimension: widget.size, child: mark)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(dimension: widget.size, child: mark),
                  const SizedBox(height: 14),
                  Text(
                    homiziText(context, label),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                      color: HomiziColors.inkSoft,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// A full page that is still loading: the loader in the middle.
class HomiziLoadingPage extends StatelessWidget {
  const HomiziLoadingPage({this.label, super.key});

  final String? label;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HomiziColors.white,
      body: Center(child: HomiziLoader(size: 56, label: label)),
    );
  }
}
