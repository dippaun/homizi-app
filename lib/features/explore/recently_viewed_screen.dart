import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/listing_match_providers.dart';
import 'package:homizi/features/explore/explore_gateway.dart';
import 'package:homizi/features/explore/explore_providers.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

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
          loading: () => const LoadingState(message: 'Opening viewed homes…'),
          error: (error, stackTrace) => ErrorState(
            title: 'Could not load viewed homes',
            message: '$error',
            onRetry: () => ref.invalidate(recentlyViewedProvider),
          ),
          data: (listings) => ListView(
            padding: const EdgeInsets.only(bottom: 110),
            children: [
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
                    art: 'glass_2bhk',
                    badge: 'Homes you open show here',
                    title: 'Nothing viewed',
                    italic: 'yet',
                    body:
                        'Homes you open show up here, so you can come back to them any time.',
                    steps: const [
                      ('bhk_2', 'Browse homes', 'Matched to you'),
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
                for (var i = 0; i < listings.length; i++)
                  _RecentRow(
                    listing: listings[i],
                    first: i == 0,
                    last: i == listings.length - 1,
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(homiziText(context, error.message))),
      );
    }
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
  });

  final Listing listing;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final match = ref.watch(listingScorerProvider)(listing);
    final fit = watchListingFit(ref, listing.id);
    final score = fit?.score ?? (match.showBadge ? match.score : null);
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
                  top: first ? 20 : 0,
                  bottom: last ? null : 0,
                  height: last ? 20 : null,
                  child: Container(width: 2, color: const Color(0xFFE9E2DC)),
                ),
                Positioned(
                  top: 16,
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
