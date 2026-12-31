import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/owner/owner_top_seekers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';

final listingStatsProvider = FutureProvider.autoDispose
    .family<ListingStats, String>((ref, propertyId) {
      return ref.watch(ownerGatewayProvider).stats(propertyId);
    });

/// The newest leads on one home, for "Happening now". Empty when they did
/// not load.
final listingLeadsProvider = FutureProvider.autoDispose
    .family<List<OwnerLead>, String>((ref, propertyId) async {
      try {
        final leads = await ref.watch(ownerGatewayProvider).leads(propertyId);
        return [...leads]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      } on Object {
        return const [];
      }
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
                loading: () => const StatsSkeleton(),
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
          HzOwnerEmpty(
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
          _Highlights(propertyId: widget.propertyId, data: data),
          _Happening(propertyId: widget.propertyId),
          Row(
            children: [
              Expanded(
                child: _CountTile(value: '${data.saves}', label: 'saves'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _CountTile(
                  value: '${data.interests}',
                  label: 'interests',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _CountTile(
                  value: '${data.visitRequests}',
                  label: 'visit requests',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: _BestFitTile(propertyId: widget.propertyId)),
            ],
          ),
        ],
      ],
    );
  }
}

/// The top server fit among seekers for the owner's homes
/// (`ownerTopSeekersProvider`), or null before any seeker is scored.
int? _bestFit(WidgetRef ref) {
  final rows = ref.watch(ownerTopSeekersProvider).asData?.value ?? const [];
  return rows.isEmpty ? null : rows.first.score;
}

/// "94% Best fit · top seeker" and "3 visit requests · Reply today".
class _Highlights extends ConsumerWidget {
  const _Highlights({required this.propertyId, required this.data});

  final String propertyId;
  final ListingStats data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final best = _bestFit(ref);
    final requests = data.visitRequests;
    if (best == null && requests == 0) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (best != null)
          Expanded(
            child: InkWell(
                    key: const Key('listing-stats-best'),
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => context.push(RoutePaths.hostTopMatches),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: Hz.card(radius: 18),
                      child: Row(
                        children: [
                          HomiziWaterScore(percent: best, size: 52),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  homiziText(context, 'Best fit'),
                                  style: Hz.display.copyWith(
                                    fontSize: 14,
                                    letterSpacing: 0,
                                  ),
                                ),
                                Text(
                                  homiziText(context, 'top seeker'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Hz.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
          if (best != null && requests > 0) const SizedBox(width: 12),
          if (requests > 0)
          Expanded(
            child: InkWell(
                    key: const Key('listing-stats-requests'),
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => context.push(RoutePaths.hostVisits),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: Hz.card(radius: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '$requests',
                                  style: Hz.display.copyWith(fontSize: 24),
                                ),
                              ),
                              const HzArt('visit_yes', size: 34),
                            ],
                          ),
                          Text(
                            homiziText(context, 'visit requests'),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Hz.muted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFE6A23C),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                homiziText(context, 'Reply today'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF9A6700),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// "Happening now": the newest leads on this home, each with its action.
class _Happening extends ConsumerWidget {
  const _Happening({required this.propertyId});

  final String propertyId;

  static String _ago(DateTime at) {
    final gap = DateTime.now().difference(at);
    if (gap.inMinutes < 60) {
      return '${gap.inMinutes.clamp(1, 59)}m';
    }
    if (gap.inHours < 24) {
      return '${gap.inHours}h';
    }
    return '${gap.inDays}d';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leads =
        ref.watch(listingLeadsProvider(propertyId)).asData?.value ?? const [];
    if (leads.isEmpty) {
      return const SizedBox.shrink();
    }
    final dayAgo = DateTime.now().subtract(const Duration(days: 1));
    final fresh = leads.first.createdAt.isAfter(dayAgo);
    return Padding(
      key: const Key('listing-stats-happening'),
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: homiziText(context, 'Happening'),
                        style: Hz.display.copyWith(fontSize: 18),
                      ),
                      TextSpan(
                        text: ' ${homiziText(context, 'now')}',
                        style: Hz.serif.copyWith(fontSize: 18),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFF1E9E50),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                homiziText(context, 'Live'),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E6B3A),
                ),
              ),
            ],
          ),
          if (fresh) ...[
            const SizedBox(height: 8),
            const Align(
              alignment: Alignment.centerLeft,
              child: HzTintPill(label: 'New just now', tone: 'ok'),
            ),
          ],
          for (var i = 0; i < leads.length && i < 3; i++) ...[
            const SizedBox(height: 10),
            _HappeningRow(
              lead: leads[i],
              ago: _ago(leads[i].createdAt),
              highlight: i == 0 && fresh,
            ),
          ],
        ],
      ),
    );
  }
}

class _HappeningRow extends StatelessWidget {
  const _HappeningRow({
    required this.lead,
    required this.ago,
    required this.highlight,
  });

  final OwnerLead lead;
  final String ago;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final visit = lead.kind == 'visit';
    final action = visit ? 'Accept' : 'Reply';
    return Container(
      key: Key('listing-stats-lead-${lead.id}'),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: Hz.card(radius: 18).copyWith(
        border: highlight
            ? Border.all(color: const Color(0xFFF2B79F), width: 1.5)
            : null,
      ),
      child: Row(
        children: [
          HzArt(visit ? 'visit_yes' : 'live_any', size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(
                    context,
                    visit
                        ? '${lead.nameLabel} asked to visit'
                        : '${lead.nameLabel} showed interest',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Hz.display.copyWith(fontSize: 14, letterSpacing: 0),
                ),
                Text(
                  homiziText(context, ownerLeadStatusLabel(lead.status)),
                  style: const TextStyle(fontSize: 12, color: Hz.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                ago,
                style: const TextStyle(fontSize: 11.5, color: Hz.muted),
              ),
              const SizedBox(height: 4),
              GestureDetector(
                onTap: () => context.push(
                  visit ? RoutePaths.hostVisits : RoutePaths.hostLeads,
                ),
                child: Container(
                  height: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: highlight ? Hz.accent : const Color(0xFFFFF1EB),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    homiziText(context, action),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: highlight ? Colors.white : const Color(0xFFB3330F),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "94% best Fit": the top seeker's fit as a water circle.
class _BestFitTile extends ConsumerWidget {
  const _BestFitTile({required this.propertyId});

  final String propertyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final best = _bestFit(ref);
    if (best == null) {
      return const SizedBox.shrink();
    }
    return Container(
      key: const Key('listing-stats-best-fit'),
      padding: const EdgeInsets.all(14),
      decoration: Hz.card(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HomiziWaterScore(percent: best, size: 52),
          const SizedBox(height: 6),
          Text(
            homiziText(context, 'best Fit'),
            style: const TextStyle(fontSize: 13, color: Hz.muted),
          ),
        ],
      ),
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

/// The last day with the most views, where the "44 views" bubble sits.
int _peakIndex(List<DayCount> window, int peak) {
  for (var i = window.length - 1; i >= 0; i--) {
    if (window[i].views == peak) {
      return i;
    }
  }
  return -1;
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
      key: const Key('listing-stats-chart'),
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
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: chip == 'live'
                                    ? const Color(0xFF1E9E50)
                                    : const Color(0xFFB0872F),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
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
                          ],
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
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x33FFFFFF),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${change! >= 0 ? '▲' : '▼'} ${change!.abs()}% '
                          '${homiziText(context, days == 7 ? 'vs last week' : 'vs the 30 days before')}',
                          key: const Key('listing-stats-change'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const HzArt('glass_pg', size: 96),
            ],
          ),
          if (window.isNotEmpty && peak > 0) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 150,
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
                            if (window.length <= 10 &&
                                window[i].views == peak &&
                                i == _peakIndex(window, peak))
                              SizedBox(
                                height: 26,
                                child: OverflowBox(
                                  maxWidth: 90,
                                  child: Container(
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  '${window[i].views} ${homiziText(context, 'views')}',
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.visible,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: Hz.accent,
                                  ),
                                ),
                              ),
                                ),
                              ),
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

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: Hz.card(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: Hz.display.copyWith(fontSize: 24)),
          Text(
            homiziText(context, label),
            style: const TextStyle(fontSize: 13, color: Hz.muted),
          ),
        ],
      ),
    );
  }
}
