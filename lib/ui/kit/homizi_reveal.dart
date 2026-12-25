import 'package:flutter/material.dart';
import 'package:homizi/ui/motion/motion.dart';

/// Content that has just loaded: it fades in and rises a few pixels, once.
/// Use it where a skeleton gives way to real rows, so nothing pops in.
/// Reduced motion shows the content at once.
class HomiziReveal extends StatelessWidget {
  const HomiziReveal({required this.child, super.key});

  final Widget child;

  /// Never fully clear, so the page does not blink white between the
  /// skeleton and the rows.
  static const _from = 0.2;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: still ? 1 : _from, end: 1),
      duration: still ? Duration.zero : Motion.base,
      curve: Motion.enter,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * Motion.rise),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// `frameBuilder` for online photos: the photo fades in over the tint behind
/// it. A photo already in memory shows at once.
Widget homiziPhotoFade(
  BuildContext context,
  Widget child,
  int? frame,
  bool wasSynchronouslyLoaded,
) {
  if (wasSynchronouslyLoaded || MediaQuery.disableAnimationsOf(context)) {
    return child;
  }
  return AnimatedOpacity(
    opacity: frame == null ? 0 : 1,
    duration: Motion.base,
    curve: Curves.easeOut,
    child: child,
  );
}

/// Decode width for a photo drawn [logical] pixels wide, so a small tile
/// does not hold a camera-size picture in memory while the list scrolls.
int homiziPhotoCacheWidth(BuildContext context, double logical) {
  return (logical * MediaQuery.devicePixelRatioOf(context)).round().clamp(
    48,
    1280,
  );
}
