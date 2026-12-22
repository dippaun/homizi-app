import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';

/// Tokens and parts of the Dec 2026 canvas design, so rebuilt screens match
/// it exactly. Values are the design's CSS: ink #172033, muted #5B6475,
/// line #E2DCD6, accent #D63E12, logo orange #F75620.
abstract final class Hz {
  static const ink = Color(0xFF172033);
  static const muted = Color(0xFF5B6475);
  static const line = Color(0xFFE2DCD6);
  static const accent = Color(0xFFD63E12);
  static const orange = Color(0xFFF75620);
  static const wash = Color(0xFFFFF6F1);
  static const danger = Color(0xFFB42318);
  static const dangerWash = Color(0xFFFDECEC);

  /// `.lbl`: 11.5px bold capitals with wide spacing.
  static const label = TextStyle(
    fontFamily: 'Inter',
    fontSize: 11.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.92,
    color: muted,
  );

  /// `.sf`: Fraunces italic in the accent colour.
  static const serif = TextStyle(
    fontFamily: 'Fraunces',
    fontStyle: FontStyle.italic,
    fontWeight: FontWeight.w600,
    fontVariations: [FontVariation('wght', 600)],
    letterSpacing: -0.3,
    color: accent,
  );

  /// Upright Fraunces, for names on profile pages.
  static const serifName = TextStyle(
    fontFamily: 'Fraunces',
    fontWeight: FontWeight.w500,
    fontVariations: [FontVariation('wght', 500)],
    letterSpacing: -0.6,
    color: ink,
  );

  /// `.d`: Plus Jakarta Sans display.
  static const display = TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
    color: ink,
  );

  /// `.card`: white, 20px corners, two soft shadows.
  static BoxDecoration card({double radius = 20}) => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(radius),
    boxShadow: const [
      BoxShadow(color: Color(0x0F172033), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(
        color: Color(0x12172033),
        blurRadius: 28,
        offset: Offset(0, 10),
      ),
    ],
  );
}

/// `.art`: a HOMIZI picture with its soft drop shadow and no box behind it.
class HzArt extends StatelessWidget {
  const HzArt(this.name, {this.size = 44, super.key});

  /// File name under assets/images/choice, without `.webp`.
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Color(0x14172033),
              blurRadius: 10,
              offset: Offset(0, 8),
              spreadRadius: -6,
            ),
          ],
        ),
        child: Image.asset(
          'assets/images/choice/$name.webp',
          fit: BoxFit.contain,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// `.ib`: the round white back button with a soft shadow.
class HzBackButton extends StatelessWidget {
  const HzBackButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: homiziText(context, 'Back'),
      child: GestureDetector(
        onTap: onPressed,
        child: Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x1A172033),
                blurRadius: 12,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(Icons.chevron_left_rounded, color: Hz.ink),
        ),
      ),
    );
  }
}

/// A section label (`.lbl`) above a card.
class HzSectionLabel extends StatelessWidget {
  const HzSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Text(homiziText(context, text).toUpperCase(), style: Hz.label),
    );
  }
}

/// A white card holding rows, with a hairline between them.
class HzCardList extends StatelessWidget {
  const HzCardList({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: Hz.card(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    thickness: 1,
                    indent: 72,
                    endIndent: 16,
                    color: Color(0xFFF0ECE8),
                  ),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One row: picture, title over a muted line, and a chevron or a switch.
class HzRow extends StatelessWidget {
  const HzRow({
    required this.title,
    this.art,
    this.leading,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.titleColor = Hz.ink,
    this.rowKey,
    super.key,
  });

  final String title;
  final String? art;
  final Widget? leading;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color titleColor;
  final Key? rowKey;

  @override
  Widget build(BuildContext context) {
    final lead = leading ?? (art == null ? null : HzArt(art!));
    return InkWell(
      key: rowKey,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(
            children: [
              if (lead != null) ...[lead, const SizedBox(width: 14)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      homiziText(context, title),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: titleColor,
                      ),
                    ),
                    if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        homiziText(context, subtitle!),
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          height: 1.35,
                          color: Hz.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing ??
                  (onTap == null
                      ? const SizedBox.shrink()
                      : const Icon(
                          Icons.chevron_right_rounded,
                          size: 22,
                          color: Color(0xFF9AA1AD),
                        )),
            ],
          ),
        ),
      ),
    );
  }
}

/// The design's orange switch.
class HzSwitch extends StatelessWidget {
  const HzSwitch({required this.value, required this.onChanged, super.key});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Switch(
      value: value,
      onChanged: onChanged,
      activeThumbColor: Colors.white,
      activeTrackColor: Hz.accent,
      inactiveThumbColor: Colors.white,
      inactiveTrackColor: const Color(0xFFE2DCD6),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    );
  }
}
