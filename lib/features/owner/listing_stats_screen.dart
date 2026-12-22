import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/owner/listing_stats_chart.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';

final listingStatsProvider = FutureProvider.autoDispose
    .family<ListingStats, String>((ref, propertyId) {
      return ref.watch(ownerGatewayProvider).stats(propertyId);
    });

class ListingStatsScreen extends ConsumerStatefulWidget {
  const ListingStatsScreen({required this.propertyId, super.key});

  final String propertyId;

  @override
  ConsumerState<ListingStatsScreen> createState() => _ListingStatsScreenState();
}

class _ListingStatsScreenState extends ConsumerState<ListingStatsScreen> {
  var _days = 7;

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(listingStatsProvider(widget.propertyId));
    final listings = ref.watch(ownerListingsProvider);
    OwnerListing? listing;
    for (final row in listings.asData?.value ?? const <OwnerListing>[]) {
      if (row.id == widget.propertyId) {
        listing = row;
      }
    }
    final title = listing?.title.trim() ?? '';
    return Scaffold(
      key: const Key('listing-stats-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
              child: Row(
                children: [
                  HzBackButton(onPressed: () => handoffLeave(context)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homiziText(context, 'Listing performance'),
                          style: Hz.display.copyWith(fontSize: 21),
                        ),
                        if (title.isNotEmpty)
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Hz.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: stats.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stack) => Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      HzEmptyLine(
                        error is OwnerFailure
                            ? error.message
                            : 'Stats did not load.',
                        art: 'step_photo',
                      ),
                      const SizedBox(height: 12),
                      HzCta(
                        label: 'Try again',
                        onPressed: () => ref.invalidate(
                          listingStatsProvider(widget.propertyId),
                        ),
                      ),
                    ],
                  ),
                ),
                data: (data) => _body(data, listing),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(ListingStats data, OwnerListing? listing) {
    final window = trailingDays(data.days, _days);
    final views = data.viewsFor(_days);
    // Nothing has happened on this home yet: say so plainly instead
    // of an empty chart.
    final quiet =
        views == 0 &&
        data.saves == 0 &&
        data.interests == 0 &&
        data.visitRequests == 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
      children: [
        HzSegments(
          keyPrefix: 'listing-stats-range',
          labels: const ['7 days', '30 days'],
          selected: _days == 30 ? 1 : 0,
          onSelected: (index) => setState(() => _days = index == 1 ? 30 : 7),
        ),
        const SizedBox(height: 14),
        _ViewsCard(
          views: views,
          days: _days,
          window: window,
          chip: listing?.chip,
          change: viewsChangePercent(views, data.previousViews(_days)),
        ),
        const SizedBox(height: 14),
        if (quiet)
          HzEmptyPage(
            key: const Key('listing-stats-empty'),
            art: 'step_photo',
            badge: 'Live, waiting for views',
            title: 'No views',
            italic: 'yet',
            body:
                'Views, saves and leads show up here as tenants find your home. Good photos bring the first views fastest.',
            steps: const [
              ('step_photo', 'More photos', 'Every room'),
              ('scene_chat', 'Share it', 'With your circle'),
              ('live_any', 'See matches', 'Tenants for you'),
            ],
            cta: 'Add photos',
            onCta: () => context.push(
              '${RoutePaths.listingEditor}?id=${widget.propertyId}&photos=1',
            ),
            footnote: 'Numbers update every hour',
          )
        else ...[
          _Funnel(data: data, views: views),
          const SizedBox(height: 14),
          if (data.interestsFor(_days).any((count) => count > 0)) ...[
            _InterestsCard(
              counts: data.interestsFor(_days),
              days: trailingDays(data.days, _days),
            ),
            const SizedBox(height: 14),
          ],
          Container(
            padding: const EdgeInsets.all(14),
            decoration: Hz.card(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, 'Views by day'),
                  style: Hz.display.copyWith(fontSize: 16, letterSpacing: 0),
                ),
                const SizedBox(height: 10),
                ListingStatsChart(days: window),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _CountTile(value: data.saves, label: 'saves'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _CountTile(value: data.interests, label: 'interests'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _CountTile(
                  value: data.visitRequests,
                  label: 'visit requests',
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(child: SizedBox.shrink()),
            ],
          ),
        ],
      ],
    );
  }
}

/// Change against the window before, in whole percent. Null when the
/// earlier window is unknown or had no views, so nothing is made up.
int? viewsChangePercent(int views, int? previous) {
  if (previous == null || previous <= 0) {
    return null;
  }
  return ((views - previous) * 100 / previous).round();
}

String _weekday(DateTime day) {
  const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  return letters[day.weekday - 1];
}

/// The orange views card with white bars, as on the canvas.
class _ViewsCard extends StatelessWidget {
  const _ViewsCard({
    required this.views,
    required this.days,
    required this.window,
    required this.chip,
    this.change,
  });

  final int views;
  final int days;
  final List<DayCount> window;
  final String? chip;

  /// Percent change against the window before. Null hides the line.
  final int? change;

  @override
  Widget build(BuildContext context) {
    final peak = window.fold<int>(
      0,
      (max, day) => day.views > max ? day.views : max,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE85A26), Color(0xFFD63E12), Color(0xFFB8350D)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33D63E12),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (chip != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          homiziText(
                            context,
                            ownerChipLabel(chip!),
                          ).toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: Color(0xFF1E7A43),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '$views',
                            style: Hz.display.copyWith(
                              fontSize: 40,
                              color: Colors.white,
                            ),
                          ),
                          TextSpan(
                            text:
                                '  ${homiziText(context, days == 7 ? 'views this week' : 'views in 30 days')}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (change != null)
                      Text(
                        '${change! >= 0 ? '▲' : '▼'} ${change!.abs()}% '
                        '${homiziText(context, days == 7 ? 'vs last week' : 'vs the 30 days before')}',
                        key: const Key('listing-stats-change'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                  ],
                ),
              ),
              const HzArt('home_flat', size: 86),
            ],
          ),
          if (window.isNotEmpty && peak > 0) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 120,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < window.length; i++)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: window.length > 10 ? 1 : 4,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            HandoffGrow(
                              delay: Duration(milliseconds: 40 * i),
                              child: Container(
                                height: 4 + 90 * (window[i].views / peak),
                                decoration: BoxDecoration(
                                  color: i == window.length - 1
                                      ? Colors.white
                                      : const Color(0x55FFFFFF),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                            if (window.length <= 10) ...[
                              const SizedBox(height: 6),
                              Text(
                                _weekday(window[i].day),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "From view to visit": each step with its share of the step before.
class _Funnel extends StatelessWidget {
  const _Funnel({required this.data, required this.views});

  final ListingStats data;
  final int views;

  @override
  Widget build(BuildContext context) {
    final steps = [
      ('Saved', data.saves, views, 'of viewers'),
      ('Showed interest', data.interests, data.saves, 'of savers'),
      ('Asked to visit', data.visitRequests, data.interests, 'of interested'),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            homiziText(context, 'From view to visit'),
            style: Hz.display.copyWith(fontSize: 17, letterSpacing: 0),
          ),
          for (final (label, count, base, of) in steps) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${homiziText(context, label)} · $count',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Hz.ink,
                    ),
                  ),
                ),
                if (base > 0)
                  Text(
                    '${(100 * count / base).round().clamp(0, 100)}% ${homiziText(context, of)}',
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: base > 0 ? (count / base).clamp(0, 1).toDouble() : 0,
                minHeight: 8,
                color: Hz.accent,
                backgroundColor: const Color(0xFFF1ECE8),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CountTile extends StatelessWidget {
  const _CountTile({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: Hz.card(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value', style: Hz.display.copyWith(fontSize: 24)),
          Text(
            homiziText(context, label),
            style: const TextStyle(fontSize: 13, color: Hz.muted),
          ),
        ],
      ),
    );
  }
}

/// Interests by day: one small bar a day, from the server's daily rows.
class _InterestsCard extends StatelessWidget {
  const _InterestsCard({required this.counts, required this.days});

  final List<int> counts;
  final List<DayCount> days;

  @override
  Widget build(BuildContext context) {
    final peak = counts.fold<int>(0, (max, n) => n > max ? n : max);
    final total = counts.fold<int>(0, (sum, n) => sum + n);
    return Container(
      key: const Key('listing-stats-interests'),
      padding: const EdgeInsets.all(14),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${homiziText(context, 'Interests by day')} · $total',
            style: Hz.display.copyWith(fontSize: 16, letterSpacing: 0),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 70,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < counts.length; i++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: counts.length > 10 ? 1 : 4,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            height: peak == 0 ? 2 : 2 + 44 * counts[i] / peak,
                            decoration: BoxDecoration(
                              color: counts[i] > 0 ? Hz.accent : Hz.line,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6),
                              ),
                            ),
                          ),
                          if (counts.length <= 10 && i < days.length) ...[
                            const SizedBox(height: 4),
                            Text(
                              _weekday(days[i].day),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Hz.muted,
                              ),
                            ),
                          ],
                        ],
                      ),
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
