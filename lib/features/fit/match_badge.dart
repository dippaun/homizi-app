import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/match_score.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/why_this_match_sheet.dart';

/// `82%` or `~82%` when the rules engine marked the score estimated.
///
/// The band colour comes from [HomiziColors]. A must-have miss replaces the
/// band name with "Misses a must-have".
class MatchBadge extends StatelessWidget {
  const MatchBadge({
    required this.fit,
    this.onTap,
    this.compact = false,
    this.badgeKey,
    this.ring = false,
    super.key,
  });

  final FitResult? fit;
  final VoidCallback? onTap;
  final bool compact;
  final Key? badgeKey;

  /// Round orange ring on dark glass, for a full-screen photo card.
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final shown = fit;
    if (shown == null || !shown.hasScore) {
      return const SizedBox.shrink();
    }
    if (ring) {
      return MatchRing(
        score: shown.score,
        label: shown.percentLabel,
        onTap: onTap,
        ringKey: badgeKey ?? const Key('match-badge'),
      );
    }
    final colors = fitBandColors(shown);
    final percent = shown.percentLabel;
    final band = shown.bandLabel;
    // The large badge draws a coloured ring and band name in the band's own
    // colour, so it sits on white. On the band colour both were invisible.
    final pill = Material(
      color: compact ? colors.background : HomiziColors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        key: badgeKey ?? const Key('match-badge'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 12,
            vertical: compact ? 6 : 8,
          ),
          child: compact
              ? _Copy(percent: percent, band: band, color: colors.foreground)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedMatchRing(
                      percent: shown.score,
                      label: percent,
                      size: 64,
                      labelKey: const Key('match-badge-percent'),
                    ),
                    const SizedBox(width: 10),
                    _Copy(
                      percent: percent,
                      band: band,
                      color: colors.ink,
                      hidePercent: true,
                    ),
                  ],
                ),
        ),
      ),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.92, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, scale, child) {
        final reduce = MediaQuery.disableAnimationsOf(context);
        return Transform.scale(scale: reduce ? 1 : scale, child: child);
      },
      child: pill,
    );
  }
}

/// The match score as a ring: an orange arc for the score on a faint track,
/// around a dark glass disc that reads "82%" over "MATCH". Sits on photos.
class MatchRing extends StatelessWidget {
  const MatchRing({
    required this.score,
    required this.label,
    this.onTap,
    this.ringKey,
    this.size = 68,
    super.key,
  });

  final int score;
  final String label;
  final VoidCallback? onTap;
  final Key? ringKey;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: '$label match',
      excludeSemantics: true,
      child: GestureDetector(
        key: ringKey,
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x47000000),
                blurRadius: 22,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: CustomPaint(
            painter: _RingPainter(score.clamp(0, 100) / 100),
            child: Center(
              child: Container(
                width: size - 10,
                height: size - 10,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xB8172033),
                ),
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      key: const Key('match-badge-percent'),
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontWeight: FontWeight.w800,
                        fontSize: size * 0.27,
                        height: 1,
                        color: HomiziColors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      homiziText(context, 'MATCH'),
                      style: const TextStyle(
                        fontSize: 9.5,
                        height: 1,
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.w700,
                        color: Color(0xD9FFFFFF),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction);

  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final track = Paint()..color = const Color(0x47FFFFFF);
    canvas.drawOval(rect, track);
    final arc = Paint()..color = HomiziColors.logoOrange;
    canvas.drawArc(rect, -1.5708, 6.28318 * fraction, true, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.fraction != fraction;
}

class _Copy extends StatelessWidget {
  const _Copy({
    required this.percent,
    required this.band,
    required this.color,
    this.hidePercent = false,
  });

  final String percent;
  final String band;
  final Color color;
  final bool hidePercent;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: 'PlusJakartaSans',
      color: color,
      fontWeight: FontWeight.w800,
      fontSize: hidePercent ? 13 : 13,
      height: 1.15,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!hidePercent)
          Text(
            homiziText(context, percent),
            key: const Key('match-badge-percent'),
            style: style,
          ),
        Text(
          homiziText(context, band),
          key: const Key('match-badge-band'),
          style: style.copyWith(
            fontSize: hidePercent ? 14 : 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// Home fit for [listingId]. Every card that shows this id reads the same row.
class ListingFitBadge extends ConsumerWidget {
  const ListingFitBadge({
    required this.listingId,
    this.compact = true,
    this.badgeKey,
    this.hideWithoutScore = false,
    this.ring = false,
    super.key,
  });

  final String listingId;
  final bool compact;
  final Key? badgeKey;

  /// Draws the score as a [MatchRing] for full-screen photo cards.
  final bool ring;

  /// Shows nothing until the server has a real score, instead of 0%.
  final bool hideWithoutScore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = watchListingFit(ref, listingId);
    if (hideWithoutScore && (loaded == null || !loaded.hasScore)) {
      return const SizedBox.shrink();
    }
    final fit = loaded != null && loaded.hasScore
        ? loaded
        : FitResult(
            id: listingId,
            kind: 'listing',
            score: 0,
            band: '',
            estimated: false,
            missesMust: false,
            factors: const [],
          );
    return MatchBadge(
      fit: fit,
      compact: compact,
      ring: ring,
      badgeKey: badgeKey ?? Key('match-badge-$listingId'),
      onTap: loaded == null || !loaded.hasScore
          ? null
          : () => showWhyThisMatch(context, loaded),
    );
  }
}

/// Flatmate fit for [userId]. The sheet shows this person's side only.
class FlatmateFitBadge extends ConsumerWidget {
  const FlatmateFitBadge({
    required this.userId,
    this.compact = true,
    this.badgeKey,
    this.hideWithoutScore = false,
    super.key,
  });

  final String userId;
  final bool compact;
  final Key? badgeKey;

  /// Shows nothing until the server has a real score, instead of 0%.
  final bool hideWithoutScore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = watchFlatmateFit(ref, userId);
    if (hideWithoutScore && (loaded == null || !loaded.hasScore)) {
      return const SizedBox.shrink();
    }
    final fit = loaded != null && loaded.hasScore
        ? loaded
        : FitResult(
            id: userId,
            kind: 'flatmate',
            score: 0,
            band: '',
            estimated: false,
            missesMust: false,
            factors: const [],
          );
    return MatchBadge(
      fit: fit,
      compact: compact,
      badgeKey: badgeKey ?? Key('match-badge-$userId'),
      onTap: loaded == null || !loaded.hasScore
          ? null
          : () => showWhyThisMatch(context, loaded),
    );
  }
}
