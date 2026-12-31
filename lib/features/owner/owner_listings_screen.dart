import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_view_weeks.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

/// My listings on the canvas: views across homes, Live / Drafts / Past and
/// one card per home with its actions.
class OwnerListingsScreen extends ConsumerStatefulWidget {
  const OwnerListingsScreen({super.key});

  @override
  ConsumerState<OwnerListingsScreen> createState() =>
      _OwnerListingsScreenState();
}

class _OwnerListingsScreenState extends ConsumerState<OwnerListingsScreen> {
  var _tab = 0;

  static int _bucket(OwnerListing row) => switch (row.chip) {
    'live' => 0,
    'draft' || 'in_review' => 1,
    _ => 2,
  };

  @override
  Widget build(BuildContext context) {
    final listings = ref.watch(ownerListingsProvider);
    return Scaffold(
      key: const Key('owner-listings-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzTitleBar(
              plain: 'My',
              italic: 'listings',
              onBack: null,
              trailing: HzIconButton(
                buttonKey: const Key('owner-listings-new'),
                icon: Icons.add,
                label: 'New listing',
                onPressed: () => context.push(RoutePaths.postProperty),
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
                data: (rows) => RefreshIndicator(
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
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
      children: [
        HzEmptyPage(
          key: const Key('owner-listings-empty'),
          art: 'bhk_3',
          badge: 'Tenants searching now',
          title: 'No homes listed',
          italic: 'yet',
          body:
              'Your listings, views and leads show up here once your first home goes live.',
          steps: const [
            ('step_rules', 'Add details', 'Rent, rooms, rules'),
            ('step_photo', 'Add photos', 'At least 5'),
            ('scene_verified', 'Go live', 'Meet tenants'),
          ],
          cta: 'List my first home',
          onCta: () => context.push(RoutePaths.postProperty),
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
    final views = rows.fold<int>(0, (sum, row) => sum + row.views);
    // This week's views from the server (my_listing_view_weeks). Null keeps
    // the all-time total.
    final weekly = ref.watch(ownerViewWeeksProvider).asData?.value;
    final week = weekly == null
        ? null
        : totalViewWeeks(weekly, [for (final row in rows) row.id]);
    final shown = [
      for (final row in rows)
        if (_bucket(row) == _tab) row,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
      children: [
        _ViewsBanner(views: views, homes: rows.length, week: week),
        const SizedBox(height: 16),
        HzSegments(
          keyPrefix: 'owner-listings-tab',
          labels: const ['Live', 'Drafts', 'Past'],
          counts: counts,
          selected: _tab,
          onSelected: (index) => setState(() => _tab = index),
        ),
        const SizedBox(height: 16),
        if (shown.isEmpty)
          const HzEmptyLine('Nothing here right now.', art: 'bhk_2')
        else
          for (final listing in shown) ...[
            OwnerListingCard(listing: listing),
            const SizedBox(height: 16),
          ],
      ],
    );
  }
}

class _ViewsBanner extends StatelessWidget {
  const _ViewsBanner({required this.views, required this.homes, this.week});

  final int views;
  final int homes;

  /// Views this week and last week. Null shows the all-time total.
  final ViewWeeks? week;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE85A26), Color(0xFFD63E12), Color(0xFFB8350D)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33D63E12),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(
                    context,
                    week != null
                        ? (homes == 1
                              ? 'This week'
                              : 'This week, across $homes homes')
                        : homes == 1
                        ? 'Your home'
                        : 'Across $homes homes',
                  ),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xE6FFFFFF),
                  ),
                ),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${week?.thisWeek ?? views} ',
                        style: Hz.display.copyWith(
                          fontSize: 32,
                          color: Colors.white,
                        ),
                      ),
                      TextSpan(
                        text: homiziText(context, 'views'),
                        style: Hz.display.copyWith(
                          fontSize: 22,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                if (week != null && viewWeeksNote(week!).isNotEmpty)
                  Text(
                    homiziText(context, viewWeeksNote(week!)),
                    key: const Key('owner-listings-week-note'),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xE6FFFFFF),
                    ),
                  ),
              ],
            ),
          ),
          const HzArt('home_flat', size: 76),
        ],
      ),
    );
  }
}
