import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// `.chipr`: a white outlined pill; the chosen one is orange-washed, with
/// an optional orange count after the label.
class E2Chip extends StatelessWidget {
  const E2Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.chipKey,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final Key? chipKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        key: chipKey,
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFF1EB) : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? Hz.orange : Hz.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                homiziText(context, label),
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? const Color(0xFFB3330F) : Hz.ink,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Hz.orange,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// `.dot`: the small orange status dot.
class E2Dot extends StatelessWidget {
  const E2Dot({this.color = Hz.orange, super.key});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.18), spreadRadius: 4),
        ],
      ),
    );
  }
}

/// `.hero2`: the peach hero card with a dotted label, a title and art.
class E2Hero extends StatelessWidget {
  const E2Hero({
    required this.label,
    required this.child,
    this.art,
    this.artWidth = 84,
    this.artHeight = 84,
    this.dot = true,
    this.labelColor = const Color(0xFFB3330F),
    super.key,
  });

  final String label;
  final Widget child;
  final String? art;
  final double artWidth;
  final double artHeight;
  final bool dot;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFF6E4D9)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF6F1), Colors.white],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (dot) ...[
                      E2Dot(color: labelColor),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        homiziText(context, label).toUpperCase(),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                          color: labelColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                child,
              ],
            ),
          ),
          if (art != null) ...[
            const SizedBox(width: 12),
            SizedBox(
              width: artWidth,
              height: artHeight,
              child: HzArt(
                art!,
                size: artWidth > artHeight ? artWidth : artHeight,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// `.li`: a card row with a 56px picture, a bold title, a muted line and
/// a chevron (or [trailing]).
class E2Row extends StatelessWidget {
  const E2Row({
    required this.title,
    this.art,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.rowKey,
    this.strike = false,
    this.leading,
    super.key,
  });

  final String title;
  final String? art;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Key? rowKey;
  final bool strike;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: rowKey,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            ?leading,
            if (leading != null) const SizedBox(width: 12),
            if (art != null) ...[
              HzArt(art!, size: 56),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    homiziText(context, title),
                    style: Hz.display.copyWith(
                      fontSize: 15,
                      height: 1.3,
                      color: strike ? const Color(0xFF8A919E) : Hz.ink,
                      decoration: strike ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      homiziText(context, subtitle!),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12.5,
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
                        size: 20,
                        color: Color(0xFF9AA1AD),
                      )),
          ],
        ),
      ),
    );
  }
}

/// `.card` holding [E2Row]s split by thin lines.
class E2Card extends StatelessWidget {
  const E2Card({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: Hz.card(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: Color(0xFFF0EBE6),
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A status pill such as "Sent", "Booked" or "Done".
class E2Badge extends StatelessWidget {
  const E2Badge({
    required this.label,
    this.background = const Color(0xFFF2EEEA),
    this.color = Hz.muted,
    super.key,
  });

  final String label;
  final Color background;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        homiziText(context, label),
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// The canvas bottom bar: a white fade with the main button over it.
class E2BottomBar extends StatelessWidget {
  const E2BottomBar({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00FFFFFF), Colors.white],
          stops: [0, 0.3],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: child,
        ),
      ),
    );
  }
}

/// `.note`: a soft peach note with a small picture.
class E2Note extends StatelessWidget {
  const E2Note({required this.text, required this.art, super.key});

  final String text;
  final String art;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6F1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          HzArt(art, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              homiziText(context, text),
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                height: 1.5,
                color: Hz.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
