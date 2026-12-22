import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// Sign-up parts of the Dec 2026 canvas: the gradient button with no arrow,
/// the step bars, the outlined back button and the round role tick.

/// `.btn.pri`: 54px deep orange gradient button. Dimmed and inert while busy.
class HzSignupButton extends StatelessWidget {
  const HzSignupButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.busy = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(16));
    final enabled = onPressed != null && !busy;
    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        key: buttonKey,
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onPressed : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: enabled ? 1 : 0.6,
          child: Container(
            height: 54,
            decoration: const BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFE04A1A),
                  Color(0xFFD63E12),
                  Color(0xFFA82F0C),
                ],
                stops: [0, 0.45, 1],
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x42D63E12),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                borderRadius: radius,
                gradient: RadialGradient(
                  center: Alignment.topLeft,
                  radius: 1.2,
                  colors: [Color(0x73FFB79C), Color(0x00FFB79C)],
                  stops: [0, 0.55],
                ),
              ),
              child: Center(
                child: busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        homiziText(context, label),
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `.ib` with a hairline border and no shadow, as on the sign-up steps.
class HzOutlineBack extends StatelessWidget {
  const HzOutlineBack({required this.onPressed, this.buttonKey, super.key});

  final VoidCallback? onPressed;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: homiziText(context, 'Back'),
      child: GestureDetector(
        key: buttonKey,
        onTap: onPressed,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFECE6E0)),
          ),
          child: const Icon(Icons.chevron_left_rounded, color: Hz.ink),
        ),
      ),
    );
  }
}

/// The 4px step bars: done steps orange, the rest warm grey.
class HzStepBars extends StatelessWidget {
  const HzStepBars({required this.count, required this.done, super.key});

  final int count;
  final int done;

  @override
  Widget build(BuildContext context) {
    final total = count < 1 ? 1 : count;
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 4,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                color: i < done ? Hz.orange : const Color(0xFFE8E2DC),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// `.tick`: a 24px ring that fills orange with a white check when chosen.
class HzTick extends StatelessWidget {
  const HzTick({required this.selected, super.key});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? Hz.orange : Colors.transparent,
        border: Border.all(
          color: selected ? Hz.orange : const Color(0xFFD8D1CA),
          width: 2,
        ),
      ),
      child: selected
          ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
          : null,
    );
  }
}

/// The canvas picture choice: the art lifts and glows orange when chosen.
class HzGlowArt extends StatelessWidget {
  const HzGlowArt({
    required this.asset,
    required this.selected,
    required this.width,
    required this.height,
    super.key,
  });

  /// Full asset path.
  final String asset;
  final bool selected;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutBack,
      scale: selected ? 1.1 : 1,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutBack,
        offset: Offset(0, selected ? -0.06 : 0),
        child: DecoratedBox(
          decoration: BoxDecoration(
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x40F75620),
                      blurRadius: 26,
                      offset: Offset(0, 10),
                      spreadRadius: -8,
                    ),
                  ]
                : const [],
          ),
          child: Image.asset(
            asset,
            width: width,
            height: height,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => SizedBox(width: width, height: height),
          ),
        ),
      ),
    );
  }
}
