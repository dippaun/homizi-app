import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/match_score.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/why_this_match_sheet.dart';
import 'package:homizi/ui/kit/homizi_page_dots.dart';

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
        score: shown.score ?? 0,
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

/// The match score on a photo card: an orange tag that pops in once the
/// [MatchGlowEdge] has run round the card. Tapping it explains the score.
class MatchRing extends StatefulWidget {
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

  /// Kept for callers that sized the old ring. The tag sizes itself.
  final double size;

  @override
  State<MatchRing> createState() => _MatchRingState();
}

class _MatchRingState extends State<MatchRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
  );
  Timer? _delay;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || !HomiziStoryBars.autoplay) {
      _pop.value = 1;
    } else if (_delay == null && _pop.value == 0) {
      // The glow edge takes about two seconds to reach the score.
      _delay = Timer(MatchGlowEdge.runTime, () {
        if (mounted) _pop.forward();
      });
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tag = DecoratedBox(
      decoration: BoxDecoration(
        color: HomiziColors.logoOrange,
        borderRadius: BorderRadius.circular(99),
        boxShadow: const [BoxShadow(color: Color(0x59F75620), blurRadius: 12)],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 7, 10, 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.label,
              key: const Key('match-badge-percent'),
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontWeight: FontWeight.w800,
                fontSize: 16,
                height: 1,
                color: HomiziColors.white,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              homiziText(context, 'match'),
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontWeight: FontWeight.w800,
                fontSize: 16,
                height: 1,
                color: HomiziColors.white,
              ),
            ),
            if (widget.onTap != null) ...[
              const SizedBox(width: 6),
              const Icon(
                Icons.info_outline,
                size: 16,
                color: HomiziColors.white,
              ),
            ],
          ],
        ),
      ),
    );
    return Semantics(
      button: widget.onTap != null,
      label: '${widget.label} match',
      excludeSemantics: true,
      child: GestureDetector(
        key: widget.ringKey,
        onTap: widget.onTap,
        child: ScaleTransition(
          scale: Tween<double>(
            begin: 0.6,
            end: 1,
          ).animate(CurvedAnimation(parent: _pop, curve: Curves.easeOutBack)),
          alignment: Alignment.centerLeft,
          child: FadeTransition(opacity: _pop, child: tag),
        ),
      ),
    );
  }
}

/// An orange light that runs round the card's edge from the top left and
/// stops at [score] percent of the way, then breathes softly.
class MatchGlowEdge extends StatefulWidget {
  const MatchGlowEdge({required this.score, this.radius = 0, super.key});

  /// How long the light takes to reach the score.
  static const runTime = Duration(milliseconds: 2300);

  final int score;
  final double radius;

  @override
  State<MatchGlowEdge> createState() => _MatchGlowEdgeState();
}

class _MatchGlowEdgeState extends State<MatchGlowEdge>
    with TickerProviderStateMixin {
  late final AnimationController _run = AnimationController(
    vsync: this,
    duration: MatchGlowEdge.runTime,
  );
  bool _started = false;
  // Three soft pulses after the run, then the light holds still.
  late final AnimationController _breathe = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || !HomiziStoryBars.autoplay) {
      _run.value = 1;
      _breathe.stop();
    } else if (!_started) {
      _started = true;
      // Start after this frame, not while the tree is being built.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _run.forward().whenComplete(() {
          if (mounted) _breathe.forward();
        });
      });
    }
  }

  @override
  void dispose() {
    _run.dispose();
    _breathe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: Listenable.merge([_run, _breathe]),
          builder: (context, _) {
            final run = Curves.easeInOutCubic.transform(_run.value);
            final wave = 0.5 - 0.5 * math.cos(6 * math.pi * _breathe.value);
            return CustomPaint(
              key: const Key('match-glow-edge'),
              painter: _GlowEdgePainter(
                fraction: widget.score.clamp(0, 100) / 100 * run,
                halo: 1 - 0.55 * wave,
                radius: widget.radius,
              ),
              child: const SizedBox.expand(),
            );
          },
        ),
      ),
    );
  }
}

class _GlowEdgePainter extends CustomPainter {
  _GlowEdgePainter({
    required this.fraction,
    required this.halo,
    required this.radius,
  });

  final double fraction;
  final double halo;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(3);
    final r = Radius.circular(radius == 0 ? 0 : radius - 3);
    // Start at the top-left corner and run clockwise.
    final path = Path()
      ..moveTo(rect.left + r.x, rect.top)
      ..lineTo(rect.right - r.x, rect.top)
      ..arcToPoint(Offset(rect.right, rect.top + r.y), radius: r)
      ..lineTo(rect.right, rect.bottom - r.y)
      ..arcToPoint(Offset(rect.right - r.x, rect.bottom), radius: r)
      ..lineTo(rect.left + r.x, rect.bottom)
      ..arcToPoint(Offset(rect.left, rect.bottom - r.y), radius: r)
      ..lineTo(rect.left, rect.top + r.y)
      ..arcToPoint(Offset(rect.left + r.x, rect.top), radius: r);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0x14F75620),
    );
    if (fraction <= 0) return;
    final metric = path.computeMetrics().first;
    final lit = metric.extractPath(0, metric.length * fraction);
    canvas.drawPath(
      lit,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..color = HomiziColors.logoOrange.withValues(alpha: 0.2 * halo)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(
      lit,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        // A soft peach line, lighter than the brand orange (Dec 19).
        ..color = const Color(0xD9FF9A70),
    );
  }

  @override
  bool shouldRepaint(_GlowEdgePainter old) =>
      old.fraction != fraction || old.halo != halo || old.radius != radius;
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
    this.ring = false,
    super.key,
  });

  final String userId;
  final bool compact;
  final Key? badgeKey;

  /// The orange "82% match" tag, as on the home swipe cards.
  final bool ring;

  /// Shows nothing until the server has a real score, instead of 0%.
  final bool hideWithoutScore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = watchFlatmateFit(ref, userId);
    if (ring && (loaded == null || !loaded.hasScore)) {
      return SizedBox.shrink(key: badgeKey ?? Key('match-badge-$userId'));
    }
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
      ring: ring,
      badgeKey: badgeKey ?? Key('match-badge-$userId'),
      onTap: loaded == null || !loaded.hasScore
          ? null
          : () => showWhyThisMatch(context, loaded),
    );
  }
}

/// The [MatchGlowEdge] for flatmate [userId], once the server has a score.
class FlatmateFitGlow extends ConsumerWidget {
  const FlatmateFitGlow({required this.userId, this.radius = 0, super.key});

  final String userId;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fit = watchFlatmateFit(ref, userId);
    if (fit == null || !fit.hasScore) {
      return const SizedBox.shrink();
    }
    return MatchGlowEdge(
      key: ValueKey('glow-$userId-${fit.score}'),
      score: fit.score ?? 0,
      radius: radius,
    );
  }
}

/// The [MatchGlowEdge] for [listingId], once the server has a score.
class ListingFitGlow extends ConsumerWidget {
  const ListingFitGlow({required this.listingId, this.radius = 0, super.key});

  final String listingId;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fit = watchListingFit(ref, listingId);
    if (fit == null || !fit.hasScore) {
      return const SizedBox.shrink();
    }
    return MatchGlowEdge(
      key: ValueKey('glow-$listingId-${fit.score}'),
      score: fit.score ?? 0,
      radius: radius,
    );
  }
}
