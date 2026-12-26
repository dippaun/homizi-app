import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// The soft orange glow under a picked picture, made from the picture's own
/// shape. A box shadow here would show as a coloured square, because the
/// studio pictures have a see-through background.
class PictureGlow extends StatelessWidget {
  const PictureGlow({required this.show, required this.child, super.key});

  final bool show;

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
          child: show ? _Glow(child: child) : const SizedBox.shrink(),
        ),
        child,
      ],
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Opacity(
          opacity: 0.4,
          child: Transform.translate(
            offset: const Offset(0, 8),
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
              child: ColorFiltered(
                colorFilter: const ColorFilter.mode(
                  HomiziColors.logoOrange,
                  BlendMode.srcIn,
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
