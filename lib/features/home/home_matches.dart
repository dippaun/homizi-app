import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing_sort.dart';
import 'package:homizi/features/discovery/listing_card.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/matching/homizi_ai_loader.dart';
import 'package:homizi/features/ranking/deck_rank.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

/// Match-sorted homes on the hub. Recent searches and recent areas stay off
/// this page; they are not built here.
class HomeMatches extends ConsumerWidget {
  const HomeMatches({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(locatedListingsProvider);
    final scores = watchListingOrder(ref, [for (final row in listings) row.id]);
    final fits = <String, FitResult?>{
      for (final row in listings) row.id: watchListingFit(ref, row.id),
    };
    final loading = ref.watch(discoveryProvider).loading && listings.isEmpty;
    if (loading) {
      return const Padding(
        padding: EdgeInsets.only(top: 16),
        child: SizedBox(
          height: 300,
          child: ListingListSkeleton(count: 1, padding: EdgeInsets.zero),
        ),
      );
    }
    if (!loading && listings.isEmpty) {
      return const SizedBox.shrink();
    }
    final ordered = sortListings(
      listings,
      ListingSort.bestMatch,
      matchScores: scores,
    );
    final best = [
      for (final listing in ordered)
        if (fits[listing.id]?.band == 'great') listing,
    ];
    final rest = [
      for (final listing in ordered)
        if (fits[listing.id]?.band != 'great') listing,
    ].take(4).toList();
    if (best.isEmpty && rest.isEmpty) {
      return const SizedBox.shrink();
    }
    return HomiziAiMatchGate(
      loading: loading,
      kind: HomiziAiKind.homes,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (best.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              homiziText(context, 'Best matches for you'),
              key: const Key('home-best-matches'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: HomiziColors.ink,
              ),
            ),
            const SizedBox(height: 16),
            for (final listing in best) ...[
              ListingCard(listing: listing),
              const SizedBox(height: 16),
            ],
          ],
          if (rest.isNotEmpty) ...[
            Text(
              homiziText(context, 'More homes'),
              key: const Key('home-more-matches'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: HomiziColors.ink,
              ),
            ),
            const SizedBox(height: 16),
            for (final listing in rest) ...[
              ListingCard(listing: listing),
              const SizedBox(height: 16),
            ],
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('home-see-all-homes'),
              onPressed: () => context.go(RoutePaths.explore),
              child: Text(homiziText(context, 'See all homes')),
            ),
          ),
        ],
      ),
    );
  }
}
