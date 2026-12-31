import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_error_boundary.dart';
import 'package:homizi/features/admin/official_posts.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_filters.dart';
import 'package:homizi/features/discovery/feed_controller.dart';
import 'package:homizi/features/discovery/flats_swipe_deck.dart';
import 'package:homizi/features/discovery/results_list_card.dart';
import 'package:homizi/features/home/feed_rank.dart';
import 'package:homizi/features/home/home_listing_deck.dart';
import 'package:homizi/features/ranking/deck_rank.dart';
import 'package:homizi/features/search_properties/search_draft.dart';
import 'package:homizi/features/search_properties/search_store.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_final_everyone1.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// Search tab (canvas Results, ResultsEmpty and ResultsSwipe). Results open
/// on the full-screen swipe deck; the List / Swipe switch shows the list of
/// canvas cards under the place, the applied filters and the count.
class SearchDeckScreen extends ConsumerStatefulWidget {
  const SearchDeckScreen({super.key});

  @override
  ConsumerState<SearchDeckScreen> createState() => _SearchDeckScreenState();
}

class _SearchDeckScreenState extends ConsumerState<SearchDeckScreen> {
  // Results open on the full-screen swipe deck (Deep, 19 Dec 2026). The
  // List / Swipe switch on top changes to the list.
  bool _swipe = true;
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final filtered = searchFilteredListings(
      ref,
      ref.watch(locatedListingsProvider),
    );
    // Homes deck_rank hides (failed the quality check) stay off the deck.
    final hidden = watchHiddenListings(ref, [
      for (final row in filtered) row.id,
    ]);
    final located = [
      for (final row in filtered)
        if (!hidden.contains(row.id)) row,
    ];
    final order = watchListingOrder(ref, [for (final row in located) row.id]);
    // Swipe: every home with photos that fits the filters, in the server's
    // order. List: every home that fits, in the same order. The count on top
    // is the number of homes in the mode on screen, never a capped sample.
    final deck = homeSwipeListings(
      located,
      limit: located.length,
      scores: order,
    );
    final ranked = applyDeckOrder(located, (row) => row.id, order);
    final listings = _swipe ? deck : ranked;
    // Liked, saved or skipped same-city homes leave the deck; other cities
    // are never included.
    final seenAll = orderListingsByCity(
      ref.watch(discoveryProvider).listings,
      ref.watch(feedCityProvider),
    ).isNotEmpty;
    final city = ref.watch(feedCityProvider).trim();
    final where = city.isEmpty ? 'your city' : city;
    final empty = seenAll
        ? HzSeenAllPage(
            key: const Key('search-deck-seen-all'),
            title: "You've seen every home here",
            body:
                'New homes in $where usually arrive within a few days. '
                "We'll tell you the moment one fits.",
            cta: 'Look in nearby areas',
            onCta: () => context.push(RoutePaths.searchStart),
            secondary: 'Widen my filters',
            onSecondary: () => context.push(RoutePaths.filters),
            onBrief: () => context.push(RoutePaths.requirement),
          )
        : _swipe
        ? HzEmptyPage(
            key: const Key('search-deck-empty-city'),
            art: 'glass_1bhk',
            badge: '0 homes for these filters',
            title: 'Nothing matches',
            italic: 'these filters',
            body:
                'No home fits every filter you set right now. Loosen one or '
                'two and swipe again.',
            steps: const [
              ('paid_tenant', 'Raise budget', 'Small steps help'),
              ('step_areas', 'Add areas', 'Nearby localities'),
              ('step_rules', 'Post a brief', 'Owners reach you'),
            ],
            cta: 'Edit filters',
            ctaKey: const Key('search-empty-edit-filters'),
            onCta: () => context.push(RoutePaths.searchStart),
            footnote: 'Your filters are saved, so nothing is lost',
          )
        : HzSeenAllPage(
            key: const Key('search-deck-empty-city'),
            title: 'No homes here yet',
            body:
                "Nothing fits these filters today. We'll tell you the moment "
                'one fits.',
            cta: 'Look in nearby areas',
            ctaKey: const Key('search-empty-edit-filters'),
            onCta: () => context.push(RoutePaths.searchStart),
            secondary: 'Widen my filters',
            onSecondary: () => context.push(RoutePaths.filters),
            onBrief: () => context.push(RoutePaths.requirement),
          );
    if (_swipe && listings.isNotEmpty) {
      return _fullScreenDeck(context, listings, empty);
    }
    if (listings.isEmpty) {
      return Scaffold(
        key: const Key('search-deck-screen'),
        backgroundColor: HomiziColors.white,
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 120),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      homiziText(
                        context,
                        city.isEmpty ? 'Homes near you' : 'Homes in $city',
                      ),
                      key: const Key('search-count'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: Hz.ink,
                      ),
                    ),
                  ),
                  HzIconButton(
                    icon: Icons.tune_rounded,
                    label: 'Filters',
                    onPressed: () => context.push(RoutePaths.filters),
                  ),
                ],
              ),
              empty,
            ],
          ),
        ),
      );
    }
    return Scaffold(
      key: const Key('search-deck-screen'),
      backgroundColor: HomiziColors.white,
      body: HomiziErrorBoundary(
        child: SafeArea(
          bottom: false,
          child: CustomScrollView(
            key: const Key('search-list'),
            slivers: [
              const SliverToBoxAdapter(child: _ResultsHeader()),
              const SliverToBoxAdapter(
                child: OfficialPostsStrip(
                  padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
                  max: 1,
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: homiziText(
                                  context,
                                  '${listings.length} homes',
                                ),
                                style: const TextStyle(
                                  fontFamily: 'PlusJakartaSans',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: Hz.ink,
                                ),
                              ),
                              TextSpan(
                                text: ' ${homiziText(context, 'fit you')}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Hz.muted,
                                ),
                              ),
                            ],
                          ),
                          key: const Key('search-count'),
                        ),
                      ),
                      _ModeSwitch(
                        swipe: _swipe,
                        onChanged: (v) => setState(() => _swipe = v),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                sliver: SliverList.separated(
                  itemCount: listings.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) =>
                      ResultsListCard(listing: listings[i]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Swipe mode: one home fills the screen, edge to edge, with no buttons.
  /// The place, the count and the List / Swipe switch float on top.
  Widget _fullScreenDeck(
    BuildContext context,
    List<Listing> listings,
    Widget empty,
  ) {
    final place = _placeLine(ref);
    final at = (_index + 1).clamp(1, listings.length);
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
              empty: ColoredBox(
                color: HomiziColors.white,
                child: SafeArea(
                  bottom: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 70, 20, 120),
                    child: empty,
                  ),
                ),
              ),
              cardKey: const Key('search-deck-card'),
              surfaceKey: const Key('search-deck-surface'),
              hintKey: const Key('search-deck-hint'),
              onIndexChanged: (i) => setState(() => _index = i),
            ),
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 150,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x99172033), Color(0x00172033)],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 22, 14, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            place.isEmpty
                                ? homiziText(context, 'Homes for you')
                                : place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: HomiziColors.white,
                            ),
                          ),
                          Text(
                            homiziText(
                              context,
                              '${listings.length} homes fit you · $at of ${listings.length}',
                            ),
                            key: const Key('search-count'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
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

/// The filters the results use: the ones set on this screen, else the
/// search saved by Find My Best Matches or the Filters page.
ListingFilters activeSearchFilters(WidgetRef ref) {
  final typed = ref.watch(listingFilterProvider);
  if (!typed.isDefault) {
    return typed;
  }
  final saved =
      ref.watch(shownPropertySearchProvider) ??
      ref.watch(savedPropertySearchProvider).asData?.value;
  return saved?.toListingFilters() ?? typed;
}

/// The homes that pass the applied filters, so the chips, the count, the
/// list and the swipe deck all agree.
List<Listing> searchFilteredListings(WidgetRef ref, List<Listing> homes) {
  final typed = ref.watch(listingFilterProvider);
  if (!typed.isDefault) {
    return applyFilters(homes, typed);
  }
  final saved =
      ref.watch(shownPropertySearchProvider) ??
      ref.watch(savedPropertySearchProvider).asData?.value;
  if (saved == null) {
    return homes;
  }
  return [
    for (final home in homes)
      if (homeMatchesSearch(home, saved)) home,
  ];
}

/// The place the person searches: the area from the filters, else the
/// city Home uses.
String _placeLine(WidgetRef ref) {
  final filters = activeSearchFilters(ref);
  final locality = filters.locality?.trim() ?? '';
  if (locality.isNotEmpty) {
    return locality;
  }
  return ref.watch(feedCityProvider).trim();
}

/// Canvas Results header: back button, areas picture, the place in serif
/// italic, the filters in one line, and the filter chips below.
class _ResultsHeader extends ConsumerWidget {
  const _ResultsHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = _placeLine(ref);
    final chips = appliedFilterChips(activeSearchFilters(ref));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
          child: Row(
            children: [
              HzBackButton(onPressed: () => context.go(RoutePaths.home)),
              const SizedBox(width: 10),
              const HzArt('step_areas', size: 34),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.isEmpty
                          ? homiziText(context, 'Homes for you')
                          : place,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Fraunces',
                        fontSize: 18,
                        height: 1.2,
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w700,
                        color: Hz.ink,
                      ),
                    ),
                    if (chips.isNotEmpty)
                      Text(
                        chips
                            .take(3)
                            .map((c) => homiziText(context, c))
                            .join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: Hz.muted,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                key: const Key('deep-search'),
                tooltip: homiziText(context, 'Deep search'),
                onPressed: () => context.push(RoutePaths.deepSearch),
                icon: const Icon(Icons.search, size: 21, color: Hz.ink),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              _FilterChip(
                key: const Key('search-filters'),
                label: chips.isEmpty
                    ? homiziText(context, 'Filters')
                    : '${homiziText(context, 'Filters')} · ${chips.length}',
                icon: Icons.tune,
                onTap: () => context.push(RoutePaths.searchStart),
              ),
              for (final chip in chips) ...[
                const SizedBox(width: 8),
                _FilterChip(
                  label: homiziText(context, chip),
                  on: true,
                  onTap: () => context.push(RoutePaths.searchStart),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// `.chip`: a white pill with a thin line, or dark ink when [on].
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.onTap,
    this.icon,
    this.on = false,
    super.key,
  });

  final String label;
  final IconData? icon;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = on ? HomiziColors.white : Hz.ink;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: on ? Hz.ink : HomiziColors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: on ? Hz.ink : Hz.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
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
    Widget item(String label, IconData icon, bool value, Key key) {
      final on = swipe == value;
      final fg = on ? Hz.ink : (dark ? HomiziColors.white : Hz.muted);
      return Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          key: key,
          onTap: () => onChanged(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: on ? HomiziColors.white : null,
              borderRadius: BorderRadius.circular(9),
              boxShadow: on
                  ? const [
                      BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 3,
                        offset: Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: 5),
                Text(
                  homiziText(context, label),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w600,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: dark ? const Color(0x8C172033) : const Color(0xFFF1ECE7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          item(
            'List',
            Icons.format_list_bulleted,
            false,
            const Key('search-mode-list'),
          ),
          const SizedBox(width: 2),
          item(
            'Swipe',
            Icons.copy_outlined,
            true,
            const Key('search-mode-swipe'),
          ),
        ],
      ),
    );
  }
}
