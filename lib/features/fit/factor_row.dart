import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/match_score.dart';
import 'package:homizi/features/fit/fit_reason.dart';
import 'package:homizi/features/fit/fit_result.dart';

/// One rules-engine factor: what you want, what they have, and the state.
class FactorRow extends StatelessWidget {
  const FactorRow({required this.factor, super.key});

  final FitFactor factor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gap = isGapFactor(factor);
    final tone = _tone(gap ? 'gap' : factor.state);
    final fraction = switch (factor.state) {
      'full' => 1.0,
      'partial' => (factor.credit ?? 0.5).clamp(0.0, 1.0),
      _ => 0.0,
    };
    final reason = gap ? null : friendlyReason(factor);
    final mineGap = gap && _notAnswered(factor.mine);
    final theirsGap = gap && _notAnswered(factor.theirs);
    return Padding(
      key: Key('factor-row-${factor.key}'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(factorIcon(factor.key), color: tone, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      homiziText(context, factor.label),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontFamily: 'PlusJakartaSans',
                        color: HomiziColors.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (factor.host && factor.hostRule)
                      _Pill(
                        key: Key('factor-rule-${factor.key}'),
                        text: 'Your rule',
                        color: HomiziColors.error,
                        wash: HomiziColors.errorWash,
                      ),
                    if (factor.must)
                      _Pill(
                        key: Key('factor-must-${factor.key}'),
                        text: 'Must-have',
                        color: HomiziColors.error,
                        wash: HomiziColors.errorWash,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                if (gap)
                  Text(
                    homiziText(
                      context,
                      gapReason(
                        factor,
                        mineMissing: mineGap,
                        theirsMissing: theirsGap,
                      ),
                    ),
                    key: Key('factor-reason-${factor.key}'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: HomiziColors.muted,
                      fontStyle: FontStyle.italic,
                    ),
                  )
                else if (reason != null)
                  Text(
                    homiziText(context, reason),
                    key: Key('factor-reason-${factor.key}'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: HomiziColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else if (factor.host)
                  Text(
                    homiziText(context, switch (factor.state) {
                      'full' => 'A good fit for your home',
                      'partial' => 'Part of what they want',
                      _ => 'Not what they want',
                    }),
                    key: Key('factor-reason-${factor.key}'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: HomiziColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else ...[
                  Text(
                    homiziText(context, 'You want ${factor.mine}'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: HomiziColors.inkSoft,
                    ),
                  ),
                  Text(
                    homiziText(context, 'They have ${factor.theirs}'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: HomiziColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (factor.inferred)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      homiziText(
                        context,
                        'Based on your own habits, since you left this open',
                      ),
                      key: Key('factor-inferred-${factor.key}'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: HomiziColors.inkSoft,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (factor.learnedLine case final line?)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      homiziText(context, line),
                      key: Key('factor-learned-${factor.key}'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: HomiziColors.brandDeepRed,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (!gap) ...[
                  const SizedBox(height: 6),
                  AnimatedMatchBar(fraction: fraction, color: tone),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          _StateMark(factor: factor, color: tone),
        ],
      ),
    );
  }
}

class _StateMark extends StatelessWidget {
  const _StateMark({required this.factor, required this.color});

  final FitFactor factor;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (isGapFactor(factor)) {
      return Text(
        homiziText(context, 'Not counted'),
        key: Key('factor-state-${factor.key}'),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: HomiziColors.muted,
          fontWeight: FontWeight.w700,
        ),
      );
    }
    final icon = switch (factor.state) {
      'full' => Icons.check_circle,
      'partial' => Icons.contrast,
      _ => Icons.cancel,
    };
    final tip = switch (factor.state) {
      'full' => 'Full',
      'partial' => 'Partial',
      _ => 'Miss',
    };
    return Icon(
      icon,
      key: Key('factor-state-${factor.key}'),
      color: color,
      size: 22,
      semanticLabel: tip,
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    required this.color,
    required this.wash,
    super.key,
  });

  final String text;
  final Color color;
  final Color wash;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: wash,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          homiziText(context, text),
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w800,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}

/// The app's marker for a value the person never gave (see fitValueText).
const String _notAnsweredText = 'Not answered';

bool _notAnswered(String value) => value.trim() == _notAnsweredText;

/// A row is a gap, never a tick, when the server says so or when either
/// side is shown as "Not answered".
bool isGapFactor(FitFactor factor) =>
    factor.state == 'gap' ||
    (!factor.host &&
        (_notAnswered(factor.mine) || _notAnswered(factor.theirs)));

Color _tone(String state) {
  return switch (state) {
    'full' => HomiziColors.success,
    'partial' => HomiziColors.warning,
    'miss' => HomiziColors.error,
    _ => HomiziColors.muted,
  };
}
