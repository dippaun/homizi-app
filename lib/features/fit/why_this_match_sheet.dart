import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/fit/factor_row.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/match_badge.dart';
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

/// [MatchBadge], then every factor sorted by weight.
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              homiziText(context, 'Why this match'),
              style: theme.textTheme.titleLarge?.copyWith(
                fontFamily: 'PlusJakartaSans',
                color: HomiziColors.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: MatchBadge(fit: fit),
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
        ],
      ),
    );
  }
}
