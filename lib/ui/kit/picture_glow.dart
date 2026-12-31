import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// The soft orange glow under a picked picture, made from the picture's own
/// shape. A box shadow here would show as a coloured square, because the
/// studio pictures have a see-through background.
class PictureGlow extends StatelessWidget {
  const PictureGlow({
    required this.show,
    required this.child,
    this.color = HomiziColors.logoOrange,
    this.opacity = 0.4,
    this.blur = 7,
    this.drop = 8,
    super.key,
  });

  final bool show;
  final Color color;
  final double opacity;

  /// How soft the edge is, as a blur sigma (half a CSS blur radius).
  final double blur;

  /// How far below the picture it sits.
  final double drop;

  /// The picture. It is drawn a second time as the glow, so give a key to
  /// this widget and not to the picture.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: show ? _glow() : const SizedBox.shrink(),
        ),
        child,
      ],
    );
  }

  Widget _glow() {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(0, drop),
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
              child: ColorFiltered(
                colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
