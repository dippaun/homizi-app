import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// Titled block for a single scrolling page.
///
/// The header carries an icon and a count. An empty block keeps a short line
/// so the section stays on the page.
class SplitSection extends StatelessWidget {
  const SplitSection({
    required this.sectionKey,
    required this.icon,
    required this.title,
    required this.count,
    required this.tint,
    required this.accent,
    required this.emptyLine,
    required this.children,
    super.key,
  });

  final Key sectionKey;
  final IconData icon;
  final String title;
  final int count;
  final Color tint;
  final Color accent;
  final String emptyLine;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: sectionKey,
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // UI kit: a quiet label and count above the block, no tinted
          // pill. [icon], [tint] and [accent] stay for callers.
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    homiziText(context, title),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      color: HomiziColors.ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: HomiziColors.field,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    child: Text(
                      '$count',
                      style: const TextStyle(
                        color: HomiziColors.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (children.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
              child: Text(
                homiziText(context, emptyLine),
                style: const TextStyle(color: HomiziColors.muted, height: 1.4),
              ),
            )
          else
            ...children,
        ],
      ),
    );
  }
}
