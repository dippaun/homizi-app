import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// A "− 6 +" counter, as the canvas Add another PG "Size" rows.
///
/// [value] is null until the owner picks a number; the row then shows a dash
/// so nothing looks answered that was not.
class HzCountStepper extends StatelessWidget {
  const HzCountStepper({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.keyPrefix,
    this.min = 1,
    this.max = 50,
    this.start = 1,
    super.key,
  });

  final String label;
  final int? value;
  final ValueChanged<int> onChanged;
  final String keyPrefix;
  final int min;
  final int max;

  /// The first number a tap on + picks when nothing is set yet.
  final int start;

  @override
  Widget build(BuildContext context) {
    final current = value;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              homiziText(context, label),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Hz.ink,
              ),
            ),
          ),
          _StepButton(
            key: Key('$keyPrefix-minus'),
            icon: Icons.remove,
            onTap: current != null && current > min
                ? () => onChanged(current - 1)
                : null,
          ),
          SizedBox(
            width: 44,
            child: Text(
              current == null ? '–' : '$current',
              key: Key('$keyPrefix-value'),
              textAlign: TextAlign.center,
              style: Hz.display.copyWith(fontSize: 18),
            ),
          ),
          _StepButton(
            key: Key('$keyPrefix-plus'),
            icon: Icons.add,
            onTap: current == null
                ? () => onChanged(start)
                : (current < max ? () => onChanged(current + 1) : null),
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap, super.key});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return Semantics(
      button: true,
      enabled: on,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: on ? Hz.accent : Hz.line),
            color: Colors.white,
          ),
          child: Icon(icon, size: 18, color: on ? Hz.accent : Hz.muted),
        ),
      ),
    );
  }
}

/// "Fits you" / "Clashes" line under a house rule, from the server fit.
class HzRuleFitLine extends StatelessWidget {
  const HzRuleFitLine({required this.state, this.why, super.key});

  /// `full`, `partial` or `miss`.
  final String state;
  final String? why;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (state) {
      'full' => ('Fits you', const Color(0xFF16794A)),
      'partial' => ('Partly fits', const Color(0xFFB7791F)),
      _ => ('Clashes', Hz.accent),
    };
    final reason = why?.trim() ?? '';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          homiziText(context, label),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        if (reason.isNotEmpty)
          Text(
            homiziText(context, reason),
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, height: 1.3, color: Hz.muted),
          ),
      ],
    );
  }
}

/// A house rule card as the canvas ListingMore: picture, rule, who set it,
/// and, when the server fit knows, whether it fits the viewer.
class HzRuleFitCard extends StatelessWidget {
  const HzRuleFitCard({
    required this.art,
    required this.title,
    this.subtitle,
    this.state,
    this.why,
    super.key,
  });

  final String art;
  final String title;
  final String? subtitle;

  /// `full`, `partial` or `miss` from flat_fit. Null shows no fit line.
  final String? state;
  final String? why;

  @override
  Widget build(BuildContext context) {
    final line = subtitle;
    final fit = state;
    return Container(
      width: 132,
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: fit == 'miss' ? const Color(0x66D63E12) : Hz.line,
        ),
      ),
      child: Column(
        children: [
          HzArt(art, size: 60),
          const SizedBox(height: 6),
          Text(
            homiziText(context, title),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: Hz.ink,
              height: 1.25,
            ),
          ),
          if (line != null) ...[
            const SizedBox(height: 2),
            Text(
              homiziText(context, line),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Hz.muted),
            ),
          ],
          if (fit != null) ...[
            const SizedBox(height: 6),
            HzRuleFitLine(state: fit, why: why),
          ],
        ],
      ),
    );
  }
}
