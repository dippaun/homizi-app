import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/fit/factor_row.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/ui/design/hz_batch6.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';

Future<void> showWhyThisMatch(BuildContext context, FitResult fit) {
  return showHomiziSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: HomiziColors.white,
    isScrollControlled: true,
    builder: (context) => WhyThisMatchSheet(fit: fit),
  );
}

/// The fit circle and title, then every factor sorted by weight.
///
/// A flatmate sheet shows your side only. Their wishes stay on the server.
class WhyThisMatchSheet extends StatelessWidget {
  const WhyThisMatchSheet({required this.fit, super.key});

  final FitResult fit;

  @override
  Widget build(BuildContext context) {
    final factors = [...fit.factors]
      ..sort((a, b) {
        final byWeight = b.weight.compareTo(a.weight);
        if (byWeight != 0) {
          return byWeight;
        }
        return a.key.compareTo(b.key);
      });
    final theme = Theme.of(context);
    return SafeArea(
      child: ListView(
        key: const Key('why-this-match'),
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        children: [
          // Canvas SheetMatch: the fit circle, "Why this fits you" and
          // where the score comes from.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              key: const Key('why-this-match-head'),
              children: [
                HomiziWaterScore(percent: fit.score, size: 52),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, 'Why this fits you'),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontFamily: 'PlusJakartaSans',
                          color: HomiziColors.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (!fit.host && !fit.flatmate)
                        Text(
                          homiziText(
                            context,
                            'Based on the answers you gave at sign-up',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: HomiziColors.inkSoft,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (fit.mustMissLine case final line?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                homiziText(context, line),
                key: const Key('why-must-miss'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: HomiziColors.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          if (fit.estimateNote case final note?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                homiziText(context, note),
                key: const Key('why-estimate-note'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: HomiziColors.inkSoft,
                ),
              ),
            ),
          if (fit.host)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                homiziText(
                  context,
                  'Based on what they asked for. Their private details stay private.',
                ),
                key: const Key('why-host-private'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: HomiziColors.inkSoft,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (fit.flatmate)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                homiziText(
                  context,
                  'Based on what you asked for. Their own wishes stay private.',
                ),
                key: const Key('why-flatmate-private'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: HomiziColors.inkSoft,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          for (final factor in factors) FactorRow(factor: factor),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: HzSecondaryButton(
              buttonKey: const Key('why-this-match-done'),
              label: 'Got it',
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ],
      ),
    );
  }
}
