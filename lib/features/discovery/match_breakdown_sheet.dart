import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/match_score.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/matching/match_engine.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch6.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';

Future<void> showMatchBreakdown(
  BuildContext context, {
  required ListingMatch match,
}) {
  return showHomiziSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: HomiziColors.white,
    isScrollControlled: true,
    builder: (sheetContext) {
      return MatchBreakdownSheet(
        match: match,
        onEditPreferences: () {
          Navigator.of(sheetContext).pop();
          GoRouter.maybeOf(context)?.push(RoutePaths.priorities);
        },
        onFillGap: (focus) {
          Navigator.of(sheetContext).pop();
          GoRouter.maybeOf(
            context,
          )?.push('${RoutePaths.priorities}?focus=$focus');
        },
        onPersonalize: () {
          Navigator.of(sheetContext).pop();
          GoRouter.maybeOf(context)?.push(RoutePaths.personalize);
        },
      );
    },
  );
}

class MatchBreakdownSheet extends StatelessWidget {
  const MatchBreakdownSheet({
    required this.match,
    this.now,
    this.onEditPreferences,
    this.onFillGap,
    this.onPersonalize,
    super.key,
  });

  final ListingMatch match;

  /// Clock for the freshness line. Tests pass a fixed time.
  final DateTime? now;

  /// Opens the saved-preferences screen. The sheet closes first.
  final VoidCallback? onEditPreferences;

  /// Opens the priority field named by the focus query.
  final void Function(String focus)? onFillGap;

  /// Opens Personalize for every missing preference at once.
  final VoidCallback? onPersonalize;

  @override
  Widget build(BuildContext context) {
    final tone = matchTone(match.score);
    final computedAt = match.computedAt;
    final freshness = computedAt == null
        ? null
        : matchUpdatedLabel(computedAt, now ?? DateTime.now());
    return SafeArea(
      child: ListView(
        key: const Key('match-breakdown'),
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
        children: [
          Row(
            children: [
              HomiziWaterScore(percent: match.score, size: 62),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, 'Why this match'),
                      key: const Key('why-match-title'),
                      style: Hz.display.copyWith(fontSize: 20),
                    ),
                    Text(
                      homiziText(
                        context,
                        'Based on the answers you gave at sign-up',
                      ),
                      style: const TextStyle(fontSize: 13, color: Hz.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: tone.background,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  child: Text(
                    homiziText(context, match.label),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: tone.foreground,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              if (freshness != null)
                Text(
                  homiziText(context, freshness),
                  key: const Key('match-updated'),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Hz.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          if (match.missesMustHave)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                homiziText(
                  context,
                  'A must-have miss keeps this home out of the top band.',
                ),
                key: const Key('match-must-have-cap'),
                style: const TextStyle(
                  fontSize: 13,
                  color: HomiziColors.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          if (match.prompts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  key: const Key('match-gap-personalize'),
                  onTap: onPersonalize,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(6, 4, 14, 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1EB),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: const Color(0xFFF2B79F)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const HzArt('step_rules', size: 28),
                        const SizedBox(width: 6),
                        Text(
                          homiziText(context, 'Add your missing preferences'),
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFFB3330F),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),
          for (final factor in match.factors)
            _FactorRow(
              factor: factor,
              onFill: factor.focus == null || onFillGap == null
                  ? null
                  : () => onFillGap!(factor.focus!),
            ),
          if (match.preferencesUsed.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              homiziText(context, 'Preferences used'),
              key: const Key('match-preferences-title'),
              style: Hz.display.copyWith(fontSize: 15),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final line in match.preferencesUsed)
                  HzArtPill(
                    label: homiziText(context, line),
                    art: hzFactorArt(line),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              if (match.preferencesUsed.isNotEmpty) ...[
                Expanded(
                  child: HzSecondaryButton(
                    buttonKey: const Key('match-edit-preferences'),
                    label: 'Edit preferences',
                    onPressed: () => onEditPreferences?.call(),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: HzSecondaryButton(
                  buttonKey: const Key('match-got-it'),
                  label: 'Got it',
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FactorRow extends StatelessWidget {
  const _FactorRow({required this.factor, this.onFill});

  final MatchFactor factor;
  final VoidCallback? onFill;

  @override
  Widget build(BuildContext context) {
    final mark = factor.mark;
    final (icon, color) = switch (mark) {
      MatchMark.full => (Icons.check, HomiziColors.success),
      MatchMark.partial => (Icons.remove, HomiziColors.warning),
      MatchMark.gap => (Icons.add, HomiziColors.warning),
      MatchMark.miss => (Icons.close, HomiziColors.error),
    };
    final max = factor.maxPoints;
    final scored = max != null && max > 0;
    final points = scored
        ? '${factor.points}/$max'
        : (factor.points > 0 ? '+${factor.points}' : '');
    final fraction = mark == MatchMark.full
        ? 1.0
        : !scored
        ? (factor.points > 0 ? 1.0 : 0.0)
        : factor.points / max;
    return Material(
      color: mark == MatchMark.gap ? Hz.wash : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('match-row-${_slug(factor.label)}'),
        onTap: onFill,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Color(0xFFF0EBE6))),
          ),
          child: Row(
            children: [
              HzArt(hzFactorArt(factor.label), size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            homiziText(context, factor.label),
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: Hz.ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Icon(icon, color: color, size: 15),
                        const SizedBox(width: 4),
                        Text(
                          points,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      homiziText(context, factor.detail),
                      style: const TextStyle(fontSize: 12, color: Hz.muted),
                    ),
                    const SizedBox(height: 6),
                    AnimatedMatchBar(fraction: fraction, color: color),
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

class MatchBadge extends StatelessWidget {
  const MatchBadge({required this.match, required this.onTap, super.key});

  final ListingMatch match;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MatchScoreBlock(
          percent: match.score,
          line: match.summaryLine,
          estimated: match.estimated,
          onTap: onTap,
          onLine: match.prompts.isEmpty
              ? null
              : () => GoRouter.maybeOf(context)?.push(
                  '${RoutePaths.priorities}?focus=${match.prompts.first.focus}',
                ),
        ),
      ],
    );
  }
}

String _slug(String label) {
  return label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
}
