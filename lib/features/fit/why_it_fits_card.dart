import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/features/fit/why_this_match_sheet.dart';
import 'package:homizi/ui/kit/homizi_page_dots.dart';

/// "Why it fits you" on a home: the same glow edge as the swipe card runs
/// round the card to the score, then up to four things it was matched on
/// fill their rings. A "Not a fit" line names the first miss.
class WhyItFitsCard extends ConsumerWidget {
  const WhyItFitsCard({
    required this.listingId,
    this.commuteMinutes,
    super.key,
  });

  final String listingId;

  /// The drive the "Commute to your office" card measured. When set, the
  /// commute tile shows this same number, so the page never says two times.
  final int? commuteMinutes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fit = watchListingFit(ref, listingId);
    if (fit == null || !fit.hasScore) {
      return ListingFitBadge(listingId: listingId, compact: false);
    }
    final shown = [
      for (final factor in fit.factors)
        if (factor.state == 'full' || factor.state == 'partial') factor,
    ].take(4).toList();
    FitFactor? miss;
    for (final factor in fit.factors) {
      if (factor.state == 'miss') {
        miss = factor;
        break;
      }
    }
    return GestureDetector(
      key: const Key('why-it-fits-card'),
      onTap: () => unawaited(showWhyThisMatch(context, fit)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: HomiziColors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
              color: HomiziColors.shadow,
              blurRadius: 24,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: MatchGlowEdge(score: fit.score!, radius: 22),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              homiziText(context, 'WHY IT FITS YOU'),
                              style: const TextStyle(
                                fontSize: 11,
                                letterSpacing: 1,
                                fontWeight: FontWeight.w800,
                                color: HomiziColors.brandRedOrange,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              homiziText(
                                context,
                                shown.isEmpty
                                    ? fit.summaryLine
                                    : 'Matched on ${shown.length} things you told us',
                              ),
                              style: const TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: HomiziColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        fit.percentLabel,
                        key: const Key('why-it-fits-score'),
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 32,
                          height: 1,
                          fontWeight: FontWeight.w800,
                          color: HomiziColors.ink,
                        ),
                      ),
                    ],
                  ),
                  if (shown.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 2.15,
                      children: [
                        for (var i = 0; i < shown.length; i++)
                          _FactorTile(
                            factor: shown[i],
                            order: i,
                            commuteMinutes: commuteMinutes,
                          ),
                      ],
                    ),
                  ],
                  if (miss != null) ...[
                    const SizedBox(height: 10),
                    _NotAFit(factor: miss),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FactorTile extends StatelessWidget {
  const _FactorTile({
    required this.factor,
    required this.order,
    this.commuteMinutes,
  });

  final FitFactor factor;
  final int order;
  final int? commuteMinutes;

  String get _theirs => fitTileValue(factor, commuteMinutes: commuteMinutes);

  double get _value {
    final credit = factor.credit;
    if (credit != null) return credit.clamp(0, 1).toDouble();
    return factor.state == 'full' ? 1 : 0.5;
  }

  @override
  Widget build(BuildContext context) {
    final still =
        MediaQuery.disableAnimationsOf(context) || !HomiziStoryBars.autoplay;
    return Container(
      key: Key('why-it-fits-${factor.key}'),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: HomiziColors.primaryTint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: still ? _value : 0, end: _value),
            duration: Duration(milliseconds: 1300 + order * 120),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) => CustomPaint(
              painter: _RingPainter(value),
              child: SizedBox.square(
                dimension: 42,
                child: Center(
                  child: Text(
                    '${(_value * 100).round()}%',
                    key: Key('why-it-fits-ring-${factor.key}'),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: HomiziColors.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      factorIcon(factor.key),
                      size: 13,
                      color: HomiziColors.brandRedOrange,
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        homiziText(context, factor.label),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: HomiziColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_theirs.trim().isNotEmpty)
                  Text(
                    homiziText(context, _theirs),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.25,
                      color: HomiziColors.muted,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value);

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(3);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = HomiziColors.white,
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..color = HomiziColors.logoOrange,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
}

class _NotAFit extends StatelessWidget {
  const _NotAFit({required this.factor});

  final FitFactor factor;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('why-it-fits-miss'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE8C9BE)),
      ),
      child: Row(
        children: [
          const Icon(Icons.close, size: 15, color: HomiziColors.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              homiziText(context, 'Not a fit: ${factor.label}'),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: HomiziColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The line under a "Why it fits you" tile. The commute tile uses the
/// minutes the office commute card measured, when it has them, so both
/// cards on the page show one commute.
String fitTileValue(FitFactor factor, {int? commuteMinutes}) {
  if (factor.key == 'commute' && commuteMinutes != null && commuteMinutes > 0) {
    return '$commuteMinutes min';
  }
  return factor.theirs;
}
