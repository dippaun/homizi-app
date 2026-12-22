import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// `.lbl2`: the small grey capital label above a canvas section.
class HzPgLabel extends StatelessWidget {
  const HzPgLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        homiziText(context, text).toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          color: Color(0xFF7A8396),
        ),
      ),
    );
  }
}

/// `.cp`: a 38px pill with an optional small picture. Peach when picked.
class HzArtChip extends StatelessWidget {
  const HzArtChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.art,
    this.filled = false,
    super.key,
  });

  final String label;
  final String? art;
  final bool selected;
  final VoidCallback onTap;

  /// `.ck .cp`: a soft cream pill with no line.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final Color background;
    final Color? border;
    if (selected) {
      background = const Color(0xFFFFF1EB);
      border = filled ? null : const Color(0xFFF2B79F);
    } else {
      background = filled ? const Color(0xFFFAF6F2) : Colors.white;
      border = filled ? null : const Color(0xFFEFE4DA);
    }
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          height: 38,
          padding: EdgeInsets.only(left: art == null ? 14 : 6, right: 13),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(99),
            border: border == null
                ? null
                : Border.all(color: border, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (art != null) ...[
                HzArt(art!, size: 28),
                const SizedBox(width: 6),
              ],
              Text(
                homiziText(context, label),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? const Color(0xFFB3330F) : Hz.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.pk2`: a cream tile with a picture and a label, peach with a tick
/// when picked.
class HzArtTile extends StatelessWidget {
  const HzArtTile({
    required this.art,
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String art;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 9),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFF1EB) : const Color(0xFFFAF6F2),
            borderRadius: BorderRadius.circular(18),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x1FD63E12),
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: AnimatedScale(
                      scale: selected ? 1.1 : 1,
                      duration: const Duration(milliseconds: 400),
                      child: HzArt(art, size: 48),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    homiziText(context, label),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Hz.ink,
                    ),
                  ),
                ],
              ),
              if (selected)
                Positioned(
                  right: 2,
                  top: -4,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: const BoxDecoration(
                      color: Hz.accent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check,
                      size: 12,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.prv2`: the gradient preview card with the PG picture.
class HzPgPreview extends StatelessWidget {
  const HzPgPreview({
    required this.title,
    required this.line,
    this.footnote = '',
    super.key,
  });

  final String title;
  final String line;
  final String footnote;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(24));
    return Container(
      decoration: const BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
          stops: [0, 0.45, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x42D63E12),
            blurRadius: 30,
            offset: Offset(0, 14),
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
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const SizedBox(
                width: 104,
                height: 92,
                child: HzArt('role_pg', size: 92),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, 'Preview').toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: Color(0xD9FFFFFF),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Hz.display.copyWith(
                        fontSize: 18,
                        color: Colors.white,
                      ),
                    ),
                    if (line.isNotEmpty)
                      Text(
                        line,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xEBFFFFFF),
                        ),
                      ),
                    if (footnote.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        footnote,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xD9FFFFFF),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
