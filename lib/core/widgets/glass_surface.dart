import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/homizi_colors.dart';

/// Frosted glass panel used by the full-screen design.
///
/// Blurs whatever sits behind it (a photo or [WarmMeshBackground]), adds a
/// light sheen across the top-left, a bright edge that fades between
/// corners, and a soft shadow. Text inside stays ink.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.radius = 28,
    this.padding = EdgeInsets.zero,
    this.strength = GlassStrength.strong,
    this.blur = 26,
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
    final BorderRadius corners = BorderRadius.circular(radius);
    final Color fill = switch (strength) {
      GlassStrength.strong => HomiziColors.glassStrong,
      GlassStrength.medium => HomiziColors.glassMid,
      GlassStrength.soft => HomiziColors.glassSoft,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: shadow
            ? const <BoxShadow>[
                BoxShadow(
                  color: HomiziColors.glassShadow,
                  blurRadius: 40,
                  offset: Offset(0, 18),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: CustomPaint(
            foregroundPainter: _GlassEdgePainter(radius: radius),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: corners,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    Color.alphaBlend(HomiziColors.glassSoft, fill),
                    fill,
                    fill.withValues(alpha: fill.a * 0.8),
                  ],
                  stops: const <double>[0, 0.45, 1],
                ),
              ),
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// How much white the glass carries. [strong] keeps small ink text readable
/// over any photo; [soft] is for round buttons and chips.
enum GlassStrength { strong, medium, soft }

class _GlassEdgePainter extends CustomPainter {
  _GlassEdgePainter({required this.radius});

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final RRect outline = RRect.fromRectAndRadius(
      rect.deflate(0.6),
      Radius.circular(radius),
    );
    final Paint edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          HomiziColors.glassEdge,
          HomiziColors.glassEdgeFaint,
          HomiziColors.glassEdge,
        ],
        stops: <double>[0, 0.45, 1],
      ).createShader(rect);
    canvas.drawRRect(outline, edge);
  }

  @override
  bool shouldRepaint(_GlassEdgePainter old) => old.radius != radius;
}

/// Round glass button for icons over photos (back, save, share, chat).
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = 48,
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
      child: SizedBox.square(
        dimension: size,
        child: GlassSurface(
          radius: size / 2,
          strength: GlassStrength.medium,
          blur: 18,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: Center(
                child: Icon(icon, size: size * 0.42, color: color),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Still, warm background (peach to blush to lilac) with soft colour pools,
/// so glass has something to show through on screens without a photo.
class WarmMeshBackground extends StatelessWidget {
  const WarmMeshBackground({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            HomiziColors.meshPeach,
            HomiziColors.meshApricot,
            HomiziColors.meshBlush,
            HomiziColors.meshLilac,
          ],
          stops: <double>[0, 0.35, 0.65, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.passthrough,
        children: <Widget>[
          const Positioned(
            right: -120,
            top: -100,
            child: _Pool(color: HomiziColors.logoOrange, size: 300),
          ),
          const Positioned(
            left: -140,
            top: 360,
            child: _Pool(color: HomiziColors.homiziPurple, size: 300),
          ),
          ?child,
        ],
      ),
    );
  }
}

class _Pool extends StatelessWidget {
  const _Pool({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: <Color>[
              color.withValues(alpha: 0.28),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}

/// Light glass for cards that sit on [WarmMeshBackground] across the app.
/// No backdrop blur (the background is still), so long lists stay smooth.
BoxDecoration glassCardDecoration({double radius = 20}) {
  return BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    gradient: const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[
        HomiziColors.glassEdge,
        HomiziColors.glassStrong,
        HomiziColors.glassMid,
      ],
      stops: <double>[0, 0.4, 1],
    ),
    border: Border.all(color: HomiziColors.glassEdge),
    boxShadow: const <BoxShadow>[
      BoxShadow(
        color: HomiziColors.glassShadowSoft,
        blurRadius: 24,
        offset: Offset(0, 10),
      ),
    ],
  );
}
