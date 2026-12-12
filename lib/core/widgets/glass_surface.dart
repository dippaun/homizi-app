import 'package:flutter/material.dart';

import '../theme/homizi_colors.dart';

/// White card from the UI kit: hairline edge and a soft layered shadow.
///
/// The name comes from the earlier glass design. [strength] and [blur] are
/// kept so older callers compile; the card is solid white now.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.radius = 22,
    this.padding = EdgeInsets.zero,
    this.strength = GlassStrength.strong,
    this.blur = 0,
    this.shadow = true,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final GlassStrength strength;
  final double blur;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: kitCardDecoration(radius: radius, shadow: shadow),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Kept for older callers. Every strength is the same white card.
enum GlassStrength { strong, medium, soft }

/// Round white button for icons over photos (back, share).
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = 44,
    this.color = HomiziColors.ink,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: SizedBox.square(
          dimension: size,
          child: Material(
            color: HomiziColors.white,
            shape: const CircleBorder(
              side: BorderSide(color: HomiziColors.hairline),
            ),
            elevation: 2,
            shadowColor: HomiziColors.glassShadow,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: Center(
                child: Icon(icon, size: size * 0.45, color: color),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The plain warm off-white page from the UI kit.
class WarmMeshBackground extends StatelessWidget {
  const WarmMeshBackground({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    // A Material, not a ColoredBox, so list tiles on the page keep their
    // ink splashes.
    return Material(
      color: HomiziColors.soft,
      child: child ?? const SizedBox.expand(),
    );
  }
}

/// White card with a hairline edge and a two-layer soft shadow.
BoxDecoration kitCardDecoration({double radius = 22, bool shadow = true}) {
  return BoxDecoration(
    color: HomiziColors.white,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: HomiziColors.hairline),
    boxShadow: shadow
        ? const <BoxShadow>[
            BoxShadow(
              color: HomiziColors.glassShadowSoft,
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
            BoxShadow(
              color: HomiziColors.glassShadowSoft,
              blurRadius: 24,
              spreadRadius: -6,
              offset: Offset(0, 8),
            ),
          ]
        : null,
  );
}

/// Older name for [kitCardDecoration].
BoxDecoration glassCardDecoration({double radius = 20}) =>
    kitCardDecoration(radius: radius);
