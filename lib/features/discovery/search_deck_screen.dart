import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/account_prompt.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_error_boundary.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/admin/official_posts.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/flats_swipe_deck.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/home/home_listing_deck.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Search tab. The city, magnifier, and Filters sit in the app bar.
/// The swipe card fills everything between that bar and the bottom nav.
class SearchDeckScreen extends ConsumerWidget {
  const SearchDeckScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(signedInProvider);
    final located = ref.watch(locatedListingsProvider);
    final listings = homeSwipeListings(
      located,
      scores: watchListingScores(ref, [for (final row in located) row.id]),
    );
    // Same two empty states #250 used on Home. Liked, saved or skipped
    // same-city homes leave the deck; other cities are never included.
    final seenAll = orderListingsByCity(
      ref.watch(discoveryProvider).listings,
      ref.watch(feedCityProvider),
    ).isNotEmpty;
    final empty = seenAll
        ? EmptyState(
            key: const Key('search-deck-seen-all'),
            title: 'You have seen every home in your city',
            message:
                'Homes you liked or saved are in Likes. New homes in your city show up here with your match %.',
            actionLabel: 'Open Likes',
            onAction: () => context.go(RoutePaths.likes),
          )
        : const EmptyState(
            key: Key('search-deck-empty-city'),
            title: 'No homes in your city yet',
            message:
                'New homes in your city show up here with your match %. Post what you are looking for so owners and brokers can find you.',
          );
    return Scaffold(
      key: const Key('search-deck-screen'),
      backgroundColor: HomiziColors.soft,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: HomiziColors.white,
        surfaceTintColor: HomiziColors.white,
        elevation: 0,
        titleSpacing: 12,
        title: const _SearchHeader(),
        actions: [if (signedIn) const _NotifyButton()],
      ),
      body: HomiziErrorBoundary(
        child: Column(
          children: [
            const OfficialPostsStrip(
              padding: EdgeInsets.fromLTRB(12, 8, 12, 0),
              max: 1,
            ),
            Expanded(
              child: FlatsSwipeDeck(
                listings: listings,
                returnPath: RoutePaths.explore,
                padding: EdgeInsets.zero,
                showHint: false,
                empty: empty,
                cardKey: const Key('search-deck-card'),
                surfaceKey: const Key('search-deck-surface'),
                hintKey: const Key('search-deck-hint'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotifyButton extends ConsumerWidget {
  const _NotifyButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      key: const Key('search-deck-notifications'),
      tooltip: homiziText(context, 'Notifications'),
      style: minTouchIconStyle(),
      onPressed: () => openAccountPath(
        context,
        ref.read(sessionProvider),
        RoutePaths.notifications,
      ),
      icon: const Icon(Icons.notifications_outlined),
    );
  }
}

class _SearchHeader extends ConsumerWidget {
  const _SearchHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final city = ref.watch(feedCityProvider).trim();
    return Row(
      children: [
        Expanded(
          child: Text(
            homiziText(
              context,
              city.isEmpty ? 'Homes for you' : 'Homes in $city',
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: HomiziColors.ink,
            ),
          ),
        ),
        IconButton(
          key: const Key('deep-search'),
          tooltip: homiziText(context, 'Deep search'),
          onPressed: () => context.push(RoutePaths.deepSearch),
          icon: const Icon(Icons.search, color: HomiziColors.ink),
        ),
        HandoffPill(
          label: homiziText(context, 'Filters'),
          icon: Icons.tune,
          onTap: () => context.push(RoutePaths.searchStart),
        ),
      ],
    );
  }
}
