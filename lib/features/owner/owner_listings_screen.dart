import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/owner/listing_stats_screen.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_view_weeks.dart';
import 'package:homizi/features/post_property/post_listing_path.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_refresh_indicator.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

/// Views per day over the last seven days of one home, oldest first, from
/// `get_my_listing_stats`. Empty when the stats did not load.
final ownerWeekDaysProvider = FutureProvider.autoDispose
    .family<List<int>, String>((ref, propertyId) async {
      try {
        final stats = await ref.watch(listingStatsProvider(propertyId).future);
        final days = stats.days;
        final week = days.length <= 7 ? days : days.sublist(days.length - 7);
        return [for (final day in week) day.views];
      } on Object {
        return const [];
      }
    });

/// My listings on the canvas: this week's views with a bar chart,
/// Live / Drafts / Rented and one card per home.
class OwnerListingsScreen extends ConsumerStatefulWidget {
  const OwnerListingsScreen({super.key});

  @override
  ConsumerState<OwnerListingsScreen> createState() =>
      _OwnerListingsScreenState();
}

class _OwnerListingsScreenState extends ConsumerState<OwnerListingsScreen> {
  var _tab = 0;

  /// Live, Drafts, Rented. A paused or expired home stays under Live with
  /// its own status tag, so it can be resumed or renewed.
  static int _bucket(OwnerListing row) => switch (row.chip) {
    'draft' || 'in_review' => 1,
    'rented' => 2,
    _ => 0,
  };

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RoutePaths.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final listings = ref.watch(ownerListingsProvider);
    final hasRows = listings.asData?.value.isNotEmpty ?? false;
    return Scaffold(
      key: const Key('owner-listings-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzOwnerTitle(
              plain: hasRows ? 'My' : 'My listings',
              italic: hasRows ? 'listings' : '',
              onBack: _back,
              trailing: HzIconButton(
                buttonKey: const Key('owner-listings-new'),
                icon: Icons.add,
                label: 'New listing',
                onPressed: () => context.push(postListingPathOf(context)),
              ),
            ),
            Expanded(
              child: listings.when(
                loading: () => const ListingListSkeleton(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                ),
                error: (error, _) => ListView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 110),
                  children: [
                    HzEmptyLine(
                      error is OwnerFailure
                          ? error.message
                          : 'Retry to read your listings.',
                      art: 'bhk_2',
                      title: 'Listings did not load',
                    ),
                    const SizedBox(height: 12),
                    HzCta(
                      label: 'Try again',
                      onPressed: () => ref.invalidate(ownerListingsProvider),
                    ),
                  ],
                ),
                data: (rows) => HomiziRefreshIndicator(
                  onRefresh: () async => ref.invalidate(ownerListingsProvider),
                  child: rows.isEmpty ? _empty(context) : _list(rows),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
      children: [
        HzOwnerEmpty(
          key: const Key('owner-listings-empty'),
          art: 'home_flat',
          orange: true,
          title: 'No homes listed',
          italic: 'yet',
          body:
              'Your listings, views and leads show up here once your first home goes live.',
          steps: const [
            ('step_rules', 'Add details', 'Rent, rooms, rules'),
            ('step_photo', 'Add photos', 'At least 5'),
            ('visit_yes', 'Go live', 'Meet tenants'),
          ],
          cta: 'List my first home',
          onCta: () => context.push(postListingPathOf(context)),
          footnote: 'Free to list · verified tenants only',
        ),
      ],
    );
  }

  Widget _list(List<OwnerListing> rows) {
    final counts = [0, 0, 0];
    for (final row in rows) {
      counts[_bucket(row)]++;
    }
    final shown = [
      for (final row in rows)
        if (_bucket(row) == _tab) row,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
      children: [
        _WeekBanner(rows: rows),
        const SizedBox(height: 16),
        HzOrangeSegments(
          keyPrefix: 'owner-listings-tab',
          labels: [
            'Live · ${counts[0]}',
            'Drafts · ${counts[1]}',
            'Rented · ${counts[2]}',
          ],
          selected: _tab,
          onSelected: (index) => setState(() => _tab = index),
        ),
        const SizedBox(height: 16),
        if (shown.isEmpty)
          switch (_tab) {
            1 => HzSoftEmpty(
              key: const Key('owner-listings-no-drafts'),
              art: 'step_photo',
              title: 'No drafts',
              body:
                  'If you start a listing and leave before it goes live, it waits here so you can finish it.',
              action: 'Start a new listing',
              onAction: () => context.push(postListingPathOf(context)),
            ),
            2 => const HzSoftEmpty(
              key: Key('owner-listings-no-rented'),
              art: 'visit_yes',
              title: 'Nothing rented yet',
              body:
                  'When you mark a home as rented, it moves here with your tenant and move-in date.',
            ),
            _ => const HzSoftEmpty(
              key: Key('owner-listings-no-live'),
              art: 'bhk_2',
              title: 'Nothing live right now',
              body: 'Finish a draft and it shows here once it goes live.',
            ),
          }
        else
          for (final listing in shown) ...[
            OwnerListingCard(
              listing: listing,
              style: OwnerCardStyle.myListings,
            ),
            const SizedBox(height: 14),
          ],
      ],
    );
  }
}

/// `.wk`: the orange "This week" banner with views and a seven-day chart.
class _WeekBanner extends ConsumerWidget {
  const _WeekBanner({required this.rows});

  final List<OwnerListing> rows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // This week's views from the server (my_listing_view_weeks). When that is
    // missing, the last seven days of each home's daily stats add up.
    final weekly = ref.watch(ownerViewWeeksProvider).asData?.value;
    final ids = [for (final row in rows) row.id];
    final week = weekly == null ? null : totalViewWeeks(weekly, ids);
    final perHome = [
      for (final id in ids) ref.watch(ownerWeekDaysProvider(id)).asData?.value,
    ];
    final bars = List<int>.filled(7, 0);
    var anyDays = false;
    for (final days in perHome) {
      if (days == null || days.isEmpty) {
        continue;
      }
      anyDays = true;
      final offset = 7 - days.length;
      for (var i = 0; i < days.length && i < 7; i++) {
        bars[(offset + i).clamp(0, 6)] += days[i];
      }
    }
    final views =
        week?.thisWeek ??
        (anyDays
            ? bars.fold<int>(0, (sum, value) => sum + value)
            : rows.fold<int>(0, (sum, row) => sum + row.views));
    final note = week == null ? '' : viewWeeksNote(week);
    return Container(
      key: const Key('owner-listings-week'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
          stops: [0, 0.45, 1],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x42D63E12),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      homiziText(context, 'This week'),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xEBFFFFFF),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '$views ${homiziText(context, 'views')}',
                  style: Hz.display.copyWith(fontSize: 28, color: Colors.white),
                ),
                if (note.isNotEmpty)
                  Text(
                    homiziText(context, note),
                    key: const Key('owner-listings-week-note'),
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xE0FFFFFF),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          HzMiniBars(
            values: anyDays ? bars : const [],
            height: 52,
            barWidth: 8,
            gap: 4,
            onDark: true,
          ),
        ],
      ),
    );
  }
}
