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
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/flats_swipe_deck.dart';
import 'package:homizi/features/home/home_kit.dart';
import 'package:homizi/features/home/home_listing_deck.dart';
import 'package:homizi/features/ranking/deck_rank.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Search tab. The city, magnifier, and Filters sit in the app bar.
/// Results show as a list of kit cards (B2); a List / Swipe switch opens
/// the swipe deck for one home at a time.
class SearchDeckScreen extends ConsumerStatefulWidget {
  const SearchDeckScreen({super.key});

  @override
  ConsumerState<SearchDeckScreen> createState() => _SearchDeckScreenState();
}

class _SearchDeckScreenState extends ConsumerState<SearchDeckScreen> {
  // Results open on the full-screen swipe deck (Deep, 19 Dec 2026). The
  // List / Swipe switch on top changes to the list.
  bool _swipe = true;

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(signedInProvider);
    final located = ref.watch(locatedListingsProvider);
    final listings = homeSwipeListings(
      located,
      scores: watchListingOrder(ref, [for (final row in located) row.id]),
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
            animation: HomiziAnim.emptyListings,
            message:
                'New homes in your city show up here with your match %. Post what you are looking for so owners and brokers can find you.',
          );
    if (_swipe && listings.isNotEmpty) {
      return _fullScreenDeck(context, listings, empty);
    }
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
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      homiziText(
                        context,
                        listings.isEmpty
                            ? 'No homes yet'
                            : '${listings.length} homes for you',
                      ),
                      key: const Key('search-count'),
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 26,
                        letterSpacing: -0.6,
                        fontWeight: FontWeight.w800,
                        color: HomiziColors.ink,
                      ),
                    ),
                  ),
                  _ModeSwitch(
                    swipe: _swipe,
                    onChanged: (v) => setState(() => _swipe = v),
                  ),
                ],
              ),
            ),
            if (!_swipe)
              Expanded(
                child: listings.isEmpty
                    ? empty
                    : ListView.separated(
                        key: const Key('search-list'),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                        itemCount: listings.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 14),
                        itemBuilder: (context, i) =>
                            KitListingCard(listing: listings[i]),
                      ),
              )
            else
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

  /// Swipe mode: one home fills the screen, edge to edge, with no buttons.
  /// The city, the count and the List / Swipe switch float on top.
  Widget _fullScreenDeck(
    BuildContext context,
    List<Listing> listings,
    Widget empty,
  ) {
    final city = ref.watch(feedCityProvider).trim();
    return Scaffold(
      key: const Key('search-deck-screen'),
      backgroundColor: HomiziColors.ink,
      body: HomiziErrorBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            FlatsSwipeDeck(
              listings: listings,
              returnPath: RoutePaths.explore,
              padding: EdgeInsets.zero,
              showHint: false,
              fullScreen: true,
              empty: empty,
              cardKey: const Key('search-deck-card'),
              surfaceKey: const Key('search-deck-surface'),
              hintKey: const Key('search-deck-hint'),
            ),
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 140,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x8C172033), Color(0x00172033)],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 14, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            homiziText(
                              context,
                              city.isEmpty ? 'Homes for you' : 'Homes in $city',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: HomiziColors.white,
                            ),
                          ),
                          Text(
                            homiziText(
                              context,
                              '${listings.length} homes for you',
                            ),
                            key: const Key('search-count'),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xD9FFFFFF),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _ModeSwitch(
                      swipe: _swipe,
                      dark: true,
                      onChanged: (v) => setState(() => _swipe = v),
                    ),
                  ],
                ),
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

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({
    required this.swipe,
    required this.onChanged,
    this.dark = false,
  });

  final bool swipe;
  final ValueChanged<bool> onChanged;

  /// Dark glass, for use over a photo.
  final bool dark;

  @override
  Widget build(BuildContext context) {
    Widget item(String label, bool value, Key key) {
      final on = swipe == value;
      return Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          key: key,
          onTap: () => onChanged(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? HomiziColors.white : null,
              borderRadius: BorderRadius.circular(9),
              boxShadow: on
                  ? const [
                      BoxShadow(
                        color: HomiziColors.glassShadowSoft,
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              homiziText(context, label),
              style: TextStyle(
                fontSize: 13,
                fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                color: on
                    ? HomiziColors.ink
                    : (dark ? HomiziColors.white : HomiziColors.muted),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: dark ? const Color(0x8C172033) : HomiziColors.field,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          item('List', false, const Key('search-mode-list')),
          item('Swipe', true, const Key('search-mode-swipe')),
        ],
      ),
    );
  }
}
