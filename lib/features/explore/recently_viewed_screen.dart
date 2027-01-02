import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/feed_time.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/explore/explore_gateway.dart';
import 'package:homizi/features/explore/explore_providers.dart';
import 'package:homizi/features/explore/recent_view_times.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_tenant.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';
import 'package:homizi/ui/kit/homizi_toast.dart';

/// Recently viewed (canvas RecentlyViewed and RecentlyViewedEmpty): a
/// title with Clear all, then the homes on a timeline rail, each with its
/// picture, price, match water circle and a save heart.
class RecentlyViewedScreen extends ConsumerWidget {
  const RecentlyViewedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(recentlyViewedProvider);
    final hasHomes = recent.asData?.value.isNotEmpty ?? false;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: recent.when(
          loading: () => const ListingListSkeleton(),
          error: (error, stackTrace) => ErrorState(
            title: 'Could not load viewed homes',
            message: '$error',
            onRetry: () => ref.invalidate(recentlyViewedProvider),
          ),
          data: (listings) => ListView(
            padding: const EdgeInsets.only(bottom: 110),
            children: [
              if (!hasHomes)
                HzPlainTitleBar(
                  title: 'Recently viewed',
                  onBack: () => HomiziBackButton.leave(context),
                )
              else
                HzTitleBar(
                  plain: 'Recently',
                  italic: 'viewed',
                  onBack: () => HomiziBackButton.leave(context),
                  trailing: hasHomes
                      ? OutlinedButton(
                          key: const Key('clear-recently-viewed'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            foregroundColor: Hz.ink,
                            side: const BorderSide(color: Hz.line),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () => unawaited(_clear(context, ref)),
                          child: Text(
                            homiziText(context, 'Clear all'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      : null,
                ),
              if (listings.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: HzEmptyPage(
                    key: const Key('recently-viewed-empty'),
                    art: 'bhk_2',
                    badge: 'Homes you open show here',
                    title: 'Nothing viewed',
                    italic: 'yet',
                    body:
                        'Homes you open show up here, so you can come back to them any time.',
                    steps: const [
                      ('glass_2bhk', 'Browse homes', 'Matched to you'),
                      ('home_master_room', 'Open a home', 'See the details'),
                      ('bhk_3', 'Come back', 'Right here'),
                    ],
                    cta: 'Browse homes',
                    ctaKey: const Key('recently-viewed-browse'),
                    onCta: () => context.go(RoutePaths.explore),
                    footnote: 'Clear the list any time',
                  ),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
                  child: Text(
                    homiziText(context, 'Homes you opened, newest first.'),
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
                ),
                ..._timeline(
                  context,
                  listings,
                  ref.watch(recentViewTimesProvider).asData?.value ??
                      const <String, RecentView>{},
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _clear(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(exploreGatewayProvider).clearRecentlyViewed();
      ref.invalidate(recentlyViewedProvider);
    } on ExploreFailure catch (error) {
      if (!context.mounted) {
        return;
      }
      showHomiziToast(
        context,
        homiziText(context, error.message),
        kind: HomiziToastKind.error,
      );
    }
  }
}

/// The rows under "Today", "This week" and "Earlier", newest first. A home
/// with no known view day keeps its place at the end with no time.
List<Widget> _timeline(
  BuildContext context,
  List<Listing> listings,
  Map<String, RecentView> views,
) {
  final now = DateTime.now();
  final indexed = [for (var i = 0; i < listings.length; i++) (i, listings[i])]
    ..sort((a, b) {
      final left = views[a.$2.id]?.when;
      final right = views[b.$2.id]?.when;
      if (left != null && right != null && left != right) {
        return right.compareTo(left);
      }
      if (left != null && right == null) {
        return -1;
      }
      if (left == null && right != null) {
        return 1;
      }
      return a.$1.compareTo(b.$1);
    });
  final rows = <Widget>[];
  ViewedGroup? group;
  for (var i = 0; i < indexed.length; i++) {
    final listing = indexed[i].$2;
    final view = views[listing.id];
    if (view != null) {
      final next = viewedGroup(view.when, now);
      if (next != group) {
        group = next;
        rows.add(
          _GroupHead(
            key: Key('recently-viewed-group-${next.name}'),
            label: switch (next) {
              ViewedGroup.today => 'Today',
              ViewedGroup.thisWeek => 'This week',
              ViewedGroup.earlier => 'Earlier',
            },
          ),
        );
      }
    }
    rows.add(
      _RecentRow(
        listing: listing,
        first: i == 0,
        last: i == indexed.length - 1,
        time: view == null
            ? null
            : view.at != null &&
                  viewedGroup(view.when, now) == ViewedGroup.today
            ? clockLabel(view.at!)
            : dayLabel(view.when, now),
        views: view?.views,
      ),
    );
  }
  return rows;
}

/// Canvas `.tl-g`: an orange dot on the rail and the group name.
class _GroupHead extends StatelessWidget {
  const _GroupHead({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 10, 20, 8),
      child: Row(
        children: [
          const SizedBox(
            width: 58,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.only(left: 43),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Hz.orange,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: Colors.white, spreadRadius: 4),
                    ],
                  ),
                  child: SizedBox(width: 12, height: 12),
                ),
              ),
            ),
          ),
          Text(
            homiziText(context, label),
            style: Hz.display.copyWith(fontSize: 15),
          ),
        ],
      ),
    );
  }
}

String _artFor(Listing l) {
  if (l.pg != null || l.propertyType == 'pg') {
    return 'role_pg';
  }
  if (l.propertyType.contains('room')) {
    return 'home_room';
  }
  if (const {'villa', 'independent_house', 'house'}.contains(l.propertyType)) {
    return 'role_owner';
  }
  return switch (l.bedrooms) {
    1 => 'bhk_1',
    3 => 'bhk_3',
    final b when b >= 4 => 'bhk_4',
    _ => 'bhk_2',
  };
}

class _RecentRow extends ConsumerWidget {
  const _RecentRow({
    required this.listing,
    required this.first,
    required this.last,
    this.time,
    this.views,
  });

  final Listing listing;
  final bool first;
  final bool last;

  /// "10:42" today, else "Tue" or "12 Dec". Null when the day is unknown.
  final String? time;

  /// Opens in all, from listing_views. Shown only above one.
  final int? views;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The one server score (flat_fit), as on every other screen.
    final score = watchListingFit(ref, listing.id)?.score;
    final saved = ref.watch(
      discoveryProvider.select((s) => s.savedIds.contains(listing.id)),
    );
    final place = [
      listing.locality,
      formatInr(listing.rentInr),
    ].where((part) => part.trim().isNotEmpty).join(' · ');
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 58,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Positioned(
                  left: time == null ? null : 48,
                  top: first ? 20 : 0,
                  bottom: last ? null : 0,
                  height: last ? 20 : null,
                  child: Container(width: 2, color: const Color(0xFFE9E2DC)),
                ),
                if (time != null)
                  Positioned(
                    left: 0,
                    top: 14,
                    width: 40,
                    child: Text(
                      homiziText(context, time!),
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF9AA1AE),
                      ),
                    ),
                  ),
                Positioned(
                  top: 16,
                  left: time == null ? null : 44,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: first ? Hz.orange : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: first ? Hz.orange : const Color(0xFFCFC6BE),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 0, 20, 12),
              child: DecoratedBox(
                decoration: Hz.card(radius: 18),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: Key('listing-card-${listing.id}'),
                    onTap: () => context.push(RoutePaths.listing(listing.id)),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 10, 10, 10),
                      child: Row(
                        children: [
                          HzArt(_artFor(listing), size: 70),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  listing.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Hz.display.copyWith(fontSize: 14.5),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  place,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Hz.muted,
                                  ),
                                ),
                                if (listing.city.trim().isNotEmpty)
                                  Text(
                                    listing.city,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: Hz.muted,
                                    ),
                                  ),
                                if ((views ?? 0) > 1)
                                  Container(
                                    margin: const EdgeInsets.only(top: 4),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFF5F0),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      homiziText(
                                        context,
                                        'Viewed $views times',
                                      ),
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFB3330F),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (score != null)
                                HomiziWaterScore(percent: score, size: 44),
                              const SizedBox(height: 6),
                              Semantics(
                                button: true,
                                label: homiziText(
                                  context,
                                  saved ? 'Saved' : 'Save',
                                ),
                                excludeSemantics: true,
                                child: GestureDetector(
                                  key: Key('recent-save-${listing.id}'),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => unawaited(
                                    ref
                                        .read(discoveryProvider.notifier)
                                        .toggleSave(listing.id),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      saved
                                          ? Icons.favorite
                                          : Icons.favorite_border,
                                      size: 18,
                                      color: saved ? Hz.orange : Hz.muted,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
