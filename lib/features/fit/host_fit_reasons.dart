import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/features/fit/factor_row.dart';
import 'package:homizi/features/fit/fit_reason.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/seeker_host_fit.dart';
import 'package:homizi/features/fit/why_this_match_sheet.dart';

/// A few plain lines under a seeker, for the owner: why this person fits the
/// owner's home (and the one thing to know if they do not). Every line is
/// built from the states and values `seeker_fit_reasons_for_host` returned.
/// Nothing is scored here. Tapping opens the full "Why this match" sheet.
class HostFitReasonBlock extends StatelessWidget {
  const HostFitReasonBlock({
    required this.fit,
    this.caption,
    this.maxFits = 2,
    super.key,
  });

  final FitResult fit;

  /// For example "For your home: Vastrapur flat". Null shows nothing extra.
  final String? caption;
  final int maxFits;

  @override
  Widget build(BuildContext context) {
    final lines = hostReasonLines(fit.factors);
    if (lines.fits.isEmpty && lines.concerns.isEmpty) {
      return const SizedBox.shrink();
    }
    final concern = lines.concerns.isEmpty ? null : lines.concerns.first;
    final isRule =
        concern?.startsWith("Doesn't meet one of your rules") ?? false;
    return InkWell(
      key: Key('host-fit-reasons-${fit.id}'),
      onTap: fit.hasScore ? () => showWhyThisMatch(context, fit) : null,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (caption != null && caption!.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  homiziText(context, caption!),
                  style: const TextStyle(
                    color: HomiziColors.muted,
                    fontSize: 12,
                  ),
                ),
              ),
            for (final line in lines.fits.take(maxFits))
              _Line(
                icon: Icons.check_circle,
                color: HomiziColors.success,
                text: line,
              ),
            if (concern != null)
              _Line(
                icon: isRule ? Icons.error_outline : Icons.info_outline,
                color: isRule ? HomiziColors.error : HomiziColors.warning,
                text: concern,
              ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              homiziText(context, text),
              style: const TextStyle(
                color: HomiziColors.ink,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// [HostFitReasonBlock] for a person the owner can see, read from
/// [seekerHostFitProvider]. Shows nothing until the database has a row. When
/// that row is for another of the owner's homes than [forListingId], the
/// lines are captioned with that home's name.
class HostFitReasonLines extends ConsumerWidget {
  const HostFitReasonLines({
    required this.userId,
    this.forListingId,
    this.showHomeCaption = false,
    this.maxFits = 2,
    super.key,
  });

  final String userId;
  final String? forListingId;
  final bool showHomeCaption;
  final int maxFits;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fit = ref.watch(seekerHostFitProvider(userId)).asData?.value;
    if (fit == null || !fit.result.hasScore) {
      return const SizedBox.shrink();
    }
    final only = (forListingId ?? '').trim();
    final other = only.isNotEmpty && only != fit.listingId;
    return HostFitReasonBlock(
      fit: fit.result,
      maxFits: maxFits,
      caption: (showHomeCaption || other) && fit.listingTitle.trim().isNotEmpty
          ? 'For your home: ${fit.listingTitle.trim()}'
          : null,
    );
  }
}

/// The owner's full card on a seeker's profile: the percent, the owner's own
/// rule miss if any, and one [FactorRow] per factor the database returned.
class HostFitCard extends StatelessWidget {
  const HostFitCard({required this.fit, super.key});

  final SeekerHostFit fit;

  @override
  Widget build(BuildContext context) {
    final result = fit.result;
    final theme = Theme.of(context);
    final rows = [
      for (final f in result.factors)
        if (f.state != 'gap') f,
      for (final f in result.factors)
        if (f.state == 'gap') f,
    ];
    return Container(
      key: const Key('host-fit-card'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: glassCardDecoration(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              '${result.score ?? 0}%  HOMIZI fits',
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontWeight: FontWeight.w800,
                color: HomiziColors.ink,
              ),
            ),
          ),
          if (fit.listingTitle.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                homiziText(
                  context,
                  'For your home: ${fit.listingTitle.trim()}',
                ),
                key: const Key('profile-fit-for-home'),
                style: const TextStyle(color: HomiziColors.muted),
              ),
            ),
          if (result.mustMissLine case final line?)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
              child: Text(
                homiziText(context, line),
                key: const Key('host-fit-rule-miss'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: HomiziColors.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          if (result.estimateNote case final note?)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
              child: Text(
                homiziText(context, note),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: HomiziColors.inkSoft,
                ),
              ),
            ),
          const SizedBox(height: 4),
          for (final factor in rows) FactorRow(factor: factor),
        ],
      ),
    );
  }
}
