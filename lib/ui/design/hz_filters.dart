import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// Pieces of the canvas Filters board (Filters.dc.html), shared by the
/// home Filters page and the Roommate filter sheet.

/// A section title on the Filters board.
class HzFilterHead extends StatelessWidget {
  const HzFilterHead(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 10),
      child: Text(
        homiziText(context, text),
        style: Hz.display.copyWith(fontSize: 16),
      ),
    );
  }
}

/// A picture with its label; the picked one lifts with an orange glow, a
/// red label and an orange bar, or a tick for must-haves.
class HzArtPick extends StatelessWidget {
  const HzArtPick({
    super.key,
    required this.pickKey,
    required this.art,
    required this.label,
    required this.selected,
    required this.onTap,
    this.tick = false,
  });

  final Key pickKey;
  final String art;
  final String label;
  final bool selected;
  final bool tick;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: homiziText(context, label),
      excludeSemantics: true,
      child: GestureDetector(
        key: pickKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedScale(
                  scale: selected ? 1.08 : 1,
                  duration: const Duration(milliseconds: 250),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      boxShadow: selected
                          ? const [
                              BoxShadow(
                                color: Color(0x33F75620),
                                blurRadius: 18,
                                spreadRadius: -2,
                                offset: Offset(0, 8),
                              ),
                            ]
                          : null,
                    ),
                    child: HzArt(art, size: 46),
                  ),
                ),
                if (tick && selected)
                  Positioned(
                    right: -8,
                    top: -4,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: const BoxDecoration(
                        color: Hz.orange,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 11,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              homiziText(context, label),
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                height: 1.15,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? const Color(0xFFCC3015) : Hz.ink,
              ),
            ),
            if (!tick) ...[
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: selected ? 16 : 0,
                height: 3,
                decoration: BoxDecoration(
                  color: Hz.orange,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A Filters pill: white with a line, ink-filled when picked.
class HzPill extends StatelessWidget {
  const HzPill({
    super.key,
    required this.pillKey,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final Key pillKey;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        key: pillKey,
        onTap: onTap,
        child: Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? Hz.ink : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: on ? Hz.ink : Hz.line),
          ),
          child: Text(
            homiziText(context, label),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: on ? Colors.white : Hz.ink,
            ),
          ),
        ),
      ),
    );
  }
}
