import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// Parts of the Dec 2026 partner sign-up and permission canvas pages.

/// `.pt`: round back button, the orange "STEP 1 OF 3 · LABEL" line and one
/// bar per step. With [total] zero only the label shows.
class HzStepHeader extends StatelessWidget {
  const HzStepHeader({
    required this.onBack,
    required this.label,
    this.step = 0,
    this.total = 0,
    this.backKey,
    super.key,
  });

  final VoidCallback onBack;
  final String label;

  /// Zero-based index of the current step.
  final int step;
  final int total;
  final Key? backKey;

  @override
  Widget build(BuildContext context) {
    final text = total > 0
        ? '${homiziText(context, 'Step')} ${step + 1} '
              '${homiziText(context, 'of')} $total · '
              '${homiziText(context, label)}'
        : homiziText(context, label);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Row(
        children: [
          KeyedSubtree(
            key: backKey,
            child: HzBackButton(onPressed: onBack),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Hz.label.copyWith(color: const Color(0xFFB3330F)),
                ),
                if (total > 0) ...[
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      for (var i = 0; i < total; i++) ...[
                        if (i > 0) const SizedBox(width: 5),
                        Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            height: 4,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(9),
                              gradient: i <= step
                                  ? const LinearGradient(
                                      colors: [Hz.orange, Hz.accent],
                                    )
                                  : null,
                              color: i <= step ? null : const Color(0xFFF0E6DF),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A display headline with one italic orange Fraunces part:
/// "Verify your *mobile*", "Show homes *near you*?".
class HzHeadline extends StatelessWidget {
  const HzHeadline({
    required this.plain,
    required this.italic,
    this.tail = '',
    this.size = 26,
    this.center = false,
    this.color = Hz.ink,
    this.italicColor = Hz.accent,
    super.key,
  });

  final String plain;
  final String italic;
  final String tail;
  final double size;
  final bool center;
  final Color color;
  final Color italicColor;

  @override
  Widget build(BuildContext context) {
    final lead = homiziText(context, plain);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: lead.isEmpty ? '' : '$lead '),
          TextSpan(
            text: homiziText(context, italic),
            style: Hz.serif.copyWith(
              fontSize: size * 1.04,
              color: italicColor,
            ),
          ),
          if (tail.isNotEmpty) TextSpan(text: tail),
        ],
      ),
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: Hz.display.copyWith(fontSize: size, height: 1.15, color: color),
    );
  }
}

/// `.sh`: a bold section title with a muted note on the right.
class HzSectionHead extends StatelessWidget {
  const HzSectionHead(this.title, {this.note, super.key});

  final String title;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 26, 0, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              homiziText(context, title),
              style: Hz.display.copyWith(fontSize: 17),
            ),
          ),
          if (note != null)
            Text(
              homiziText(context, note!),
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF7A8396),
              ),
            ),
        ],
      ),
    );
  }
}

/// A small grey tag such as "Seeker briefs" on a partner type card.
class HzTag extends StatelessWidget {
  const HzTag(this.text, {this.strong = false, super.key});

  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: strong ? Colors.white : const Color(0xFFF6F1ED),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        homiziText(context, text),
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: strong ? const Color(0xFFB3330F) : const Color(0xFF4A5262),
        ),
      ),
    );
  }
}

/// `.sec`: the 54px white outline button under a main button.
class HzOutlineButton extends StatelessWidget {
  const HzOutlineButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: GestureDetector(
        key: buttonKey,
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Opacity(
          opacity: onPressed == null ? 0.6 : 1,
          child: Container(
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Hz.line, width: 1.5),
            ),
            child: Text(
              homiziText(context, label),
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Hz.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A plain bold text button, as "Pick an area instead".
class HzTextButton extends StatelessWidget {
  const HzTextButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      key: buttonKey,
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: Hz.ink,
        minimumSize: const Size.fromHeight(44),
      ),
      child: Text(
        homiziText(context, label),
        style: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
