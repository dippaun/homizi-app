import 'package:flutter/widgets.dart';

/// Tap and click motion tokens used across HOMIZI.
///
/// Values follow the computed CSS transitions measured on a large Indian
/// rental site's category and product pages (Dec 2026 study): colour and
/// background changes run 150 ms ease, chip and toggle fills 200 ms ease,
/// drawers and sheets slide 250 ms ease, overlays fade 200 ms ease, and page
/// content moves 300 ms ease. No ripple, no shadow lift.
///
/// Every duration collapses to zero when the platform asks for reduced
/// motion; read them through [HomiziMotion.of].
abstract final class HomiziMotion {
  /// CSS `ease`, the curve behind every measured transition.
  static const Curve ease = Curves.ease;

  /// Button and row press or release: colour and background, CSS 0.15s ease.
  static const Duration press = Duration(milliseconds: 150);

  /// Chip select, toggle fill and tab colour: CSS 0.2s ease.
  static const Duration select = Duration(milliseconds: 200);

  /// Overlay, backdrop and content crossfade: CSS opacity 0.2s ease.
  static const Duration fade = Duration(milliseconds: 200);

  /// Bottom sheet or drawer opening: CSS transform 0.25s ease.
  static const Duration sheetIn = Duration(milliseconds: 250);

  /// Bottom sheet closing, a touch quicker than opening.
  static const Duration sheetOut = Duration(milliseconds: 200);

  /// Card tap to detail and other page moves: CSS all 0.3s ease.
  static const Duration page = Duration(milliseconds: 300);

  /// Gentle press feedback on touch cards, rows and chips. The web pages
  /// rely on hover colour only; a phone has no hover, so cards dip 3%.
  static const double pressScale = 0.97;

  /// [duration], or zero when reduced motion is on.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

/// Slots for designer-made animations (splash or logo motion, looping
/// illustrations). They stay empty until those assets exist; each caller
/// falls back to the plain built-in view when a slot is null.
abstract final class HomiziMotionHooks {
  /// Replaces the generic loading view when a screen has no skeleton.
  static WidgetBuilder? loading;

  /// Shown above empty-state text, for example a looping illustration.
  static WidgetBuilder? emptyIllustration;
}
