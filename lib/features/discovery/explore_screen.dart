import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/network/offline_failure.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/discovery/data/locality_seed.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/feed_page.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_filters.dart';
import 'package:homizi/features/discovery/domain/listing_sort.dart';
import 'package:homizi/features/discovery/domain/locality.dart';
import 'package:homizi/features/discovery/feed_controller.dart';
import 'package:homizi/features/discovery/results_list_card.dart';
import 'package:homizi/features/explore/explore_gateway.dart';
import 'package:homizi/features/explore/explore_providers.dart';
import 'package:homizi/features/explore/saved_search.dart';
import 'package:homizi/features/explore/tool_routes.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';
import 'package:homizi/features/maps/explore_map_view.dart';
import 'package:homizi/features/ranking/deck_rank.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

enum _ExplorePane { homes, tools }

enum _ExploreView { list, map }

const _sortLabels = <ListingSort, String>{
  ListingSort.bestMatch: 'Best match',
  ListingSort.newest: 'Newest',
  ListingSort.rentLow: 'Rent, low to high',
  ListingSort.rentHigh: 'Rent, high to low',
  ListingSort.moveIn: 'Move-in, earliest',
  ListingSort.mostViewed: 'Most viewed',
};

/// Search by area or home at `/search/deep`, in the canvas Results look
/// (Results.dc.html): the round back button, the place in italic serif,
/// a search field, the filter chips, then area cards and the canvas home
/// cards. Sort opens a canvas sheet; Map shows the same homes as price
/// pins. Filters opens the canvas Filters page.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _search = TextEditingController();
  final _focus = FocusNode();
  var _sort = ListingSort.bestMatch;
  var _pane = _ExplorePane.homes;
  var _view = _ExploreView.list;
  var _shown = explorePageSize;
  String? _windowKey;

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(listingFilterProvider).query;
    _focus.addListener(_refresh);
  }

  @override
  void dispose() {
    _focus.removeListener(_refresh);
    _focus.dispose();
    _search.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  void _typed(String text) {
    ref.read(listingFilterProvider.notifier).setQuery(text);
    setState(() {});
  }

  void _clearQuery() {
    _search.clear();
    _typed('');
  }

  void _pickRecent(RecentSearch search) {
    final label = search.locality ?? search.query;
    _search.text = label;
    _focus.unfocus();
    ref
        .read(listingFilterProvider.notifier)
        .replace(
          ListingFilters(
            city: search.city,
            locality: search.locality,
            query: search.query,
          ),
        );
  }

  Future<void> _chooseLocality(Locality locality) async {
    _search.text = locality.name;
    _focus.unfocus();
    ref
        .read(listingFilterProvider.notifier)
        .replace(
          ref
              .read(listingFilterProvider)
              .copyWith(
                city: locality.city,
                locality: locality.name,
                query: locality.name,
              ),
        );
    await ref
        .read(exploreGatewayProvider)
        .rememberSearch(
          city: locality.city,
          locality: locality.name,
          query: locality.name,
        );
    ref.invalidate(recentSearchesProvider);
  }

  Future<void> _clearRecent() async {
    await ref.read(exploreGatewayProvider).clearRecentSearches();
    ref.invalidate(recentSearchesProvider);
  }

  Future<void> _saveSearch(ListingFilters filters) async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Request sent',
        detail: 'This search is saved for the demo.',
      );
      return;
    }
    final label = filters.locality?.trim().isNotEmpty == true
        ? filters.locality!.trim()
        : (filters.query.trim().isNotEmpty
              ? filters.query.trim()
              : (filters.city ?? 'Homes'));
    try {
      await ref
          .read(exploreGatewayProvider)
          .saveSearch(label: label, filters: filters);
      ref.invalidate(savedSearchesProvider);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(homiziText(context, 'Search saved.'))),
      );
    } on ExploreFailure catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(homiziText(context, error.message))),
      );
    }
  }

  /// Browse by type narrows the homes on this page.
  void _browse({String? chip, String? propertyType}) {
    final current = ref.read(listingFilterProvider);
    ref
        .read(listingFilterProvider.notifier)
        .replace(
          current.copyWith(
            quickChip: chip,
            clearQuickChip: chip == null,
            propertyType: propertyType,
            clearPropertyType: propertyType == null,
          ),
        );
  }

  void _openSortSheet() {
    final signedIn = ref.read(signedInProvider);
    showHomiziSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _SortSheet(
        sort: _sort,
        signedIn: signedIn,
        onSort: (sort) {
          setState(() => _sort = sort);
          Navigator.pop(sheetContext);
        },
        onAllFilters: () {
          Navigator.pop(sheetContext);
          context.push(RoutePaths.filters);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final preview = ref.watch(viewPreviewProvider('explore'));
    final filters = ref.watch(listingFilterProvider);
    final discovery = ref.watch(discoveryProvider);
    final config = ref.watch(appConfigProvider);
    final remote = config.connectsToSupabase
        ? ref.watch(remoteSearchProvider).value
        : null;
    final List<Listing> source;
    if (remote == null) {
      source = ref.watch(locatedListingsProvider);
    } else {
      source = remote;
    }
    final views = ref.watch(listingViewCountsProvider).value ?? const {};
    final signedIn = ref.watch(signedInProvider);
    final sort = !signedIn && _sort == ListingSort.bestMatch
        ? ListingSort.newest
        : _sort;
    final query = filters.query.trim();
    final filtered = query.isEmpty
        ? source
        : applyFilters(source, ListingFilters(query: query));
    final scores = watchListingOrder(ref, [
      for (final listing in filtered) listing.id,
    ]);
    final fits = <String, FitResult?>{
      for (final listing in filtered)
        listing.id: watchListingFit(ref, listing.id),
    };
    final cityName = ref.watch(feedCityProvider).trim();
    final ordered = orderListingsByCity(
      sortListings(filtered, sort, viewsToday: views, matchScores: scores),
      cityName,
      matchScores: sort == ListingSort.bestMatch ? scores : const {},
    );
    final windowKey = '${filters.signature}|$sort';
    final shown = _windowKey == windowKey ? _shown : explorePageSize;
    final window = windowFeed(ordered, shown: shown);
    final listings = window.visible;
    final role = ref.watch(sessionProvider).role;
    final showOwners = role == AccountRole.host || role == AccountRole.both;
    final offline = keepHomesWhileOffline(
      error: discovery.error,
      hasHomes: discovery.listings.isNotEmpty,
    );
    final status = _status(
      preview: preview,
      loading: discovery.loading && listings.isEmpty,
      error: offline ? null : discovery.error,
      isEmpty: listings.isEmpty,
    );
    final router = GoRouter.maybeOf(context);
    final tools = router == null ? const <ToolLink>[] : toolLinksIn(router);
    final localities = ref.watch(localityCatalogProvider).value ?? localitySeed;
    final recent = ref.watch(recentSearchesProvider).value ?? const [];
    final saved = ref.watch(savedSearchesProvider).value ?? const [];
    final newSaved = saved.fold<int>(0, (sum, item) => sum + item.newCount);
    final featured = _featuredSaved(saved);
    final areaCity = (filters.city ?? cityName).trim();
    final areas = _areasWithHomes(
      localities: localities,
      city: areaCity,
      homes: source,
    );
    final suggestions = filterLocalities(
      localities,
      city: filters.city,
      query: _search.text,
    ).take(8).toList();
    final place = (filters.locality ?? '').trim().isNotEmpty
        ? filters.locality!.trim()
        : cityName;
    final typing = _focus.hasFocus;
    final homesPane = tools.isEmpty || _pane == _ExplorePane.homes;

    return Scaffold(
      key: const Key('explore-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _Header(
                place: place,
                newSaved: newSaved,
                onBack: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(RoutePaths.explore);
                  }
                },
                onSaved: () => context.push(RoutePaths.savedSearches),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: _SearchField(
                  controller: _search,
                  focus: _focus,
                  onChanged: _typed,
                  onClear: _clearQuery,
                ),
              ),
            ),
            if (typing)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                  child: _Suggestions(
                    recent: _search.text.trim().isEmpty
                        ? recent
                        : const <RecentSearch>[],
                    places: suggestions,
                    onRecent: _pickRecent,
                    onClearRecent: () => unawaited(_clearRecent()),
                    onPlace: (place) => unawaited(_chooseLocality(place)),
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Row(
                  children: [
                    _Chip(
                      chipKey: const Key('explore-filters'),
                      label: 'Filters',
                      icon: Icons.tune_rounded,
                      onTap: () => context.push(RoutePaths.filters),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: homiziText(context, 'Sort'),
                      child: _Chip(
                        chipKey: const Key('explore-sort'),
                        label: _sortLabels[sort] ?? 'Sort',
                        icon: Icons.swap_vert_rounded,
                        onTap: _openSortSheet,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _Chip(
                      chipKey: const Key('explore-view-toggle'),
                      label: _view == _ExploreView.list ? 'Map' : 'List',
                      icon: _view == _ExploreView.list
                          ? Icons.map_outlined
                          : Icons.format_list_bulleted,
                      on: _view == _ExploreView.map,
                      onTap: () => setState(() {
                        _view = _view == _ExploreView.list
                            ? _ExploreView.map
                            : _ExploreView.list;
                      }),
                    ),
                    for (final chip in quickChips) ...[
                      const SizedBox(width: 8),
                      _Chip(
                        chipKey: Key('quick-chip-$chip'),
                        label: quickChipLabel(chip),
                        on: filters.quickChip == chip,
                        onTap: () => ref
                            .read(listingFilterProvider.notifier)
                            .replace(
                              filters.quickChip == chip
                                  ? filters.copyWith(clearQuickChip: true)
                                  : filters.copyWith(quickChip: chip),
                            ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (featured != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: _SavedSearchCard(
                    search: featured,
                    onTap: () => ref
                        .read(listingFilterProvider.notifier)
                        .replace(featured.filters),
                  ),
                ),
              ),
            if (showOwners)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: _RowCard(
                    cardKey: const Key('for-owners-home'),
                    art: 'role_owner',
                    title: 'List your home free',
                    detail: 'For owners. Zero brokerage, from list to visit.',
                    onTap: () => context.push(RoutePaths.forOwners),
                  ),
                ),
              ),
            if (tools.isNotEmpty && status == ViewStatus.ready)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: HzSegments(
                    labels: const ['Find a home', 'Tools'],
                    selected: _pane == _ExplorePane.homes ? 0 : 1,
                    keyPrefix: 'explore-pane',
                    onSelected: (i) => setState(
                      () => _pane = i == 0
                          ? _ExplorePane.homes
                          : _ExplorePane.tools,
                    ),
                  ),
                ),
              ),
            if (!homesPane)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.4,
                  ),
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final tool = tools[index];
                    return _ToolCard(
                      tool: tool,
                      onTap: () => context.push(tool.path),
                    );
                  }, childCount: tools.length),
                ),
              )
            else ...[
              if (offline) const SliverToBoxAdapter(child: OfflineNote()),
              if (ref.watch(showStatePreviewProvider))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: StatePreviewBar(
                      status: preview,
                      onChanged: ref
                          .read(viewPreviewProvider('explore').notifier)
                          .setStatus,
                    ),
                  ),
                ),
              if (_view == _ExploreView.map && status == ViewStatus.ready)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
                    child: Container(
                      height: 520,
                      clipBehavior: Clip.antiAlias,
                      decoration: Hz.card(),
                      child: ExploreMapView(
                        listings: ordered,
                        tileUrl: config.osmTileUrl,
                        userAgent: config.osmUserAgent,
                        onOpenListing: (id) =>
                            context.push(RoutePaths.listing(id)),
                      ),
                    ),
                  ),
                )
              else ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: _Browse(
                      cityName: cityName,
                      areas: areas,
                      homeCount: (place) => _homesIn(source, place).length,
                      photoFor: (place) {
                        for (final listing in _homesIn(source, place)) {
                          if (listing.photoAssets.isNotEmpty) {
                            return listing.photoAssets.first;
                          }
                        }
                        return null;
                      },
                      onArea: (place) => unawaited(_chooseLocality(place)),
                      onHomes: () => _browse(chip: 'full_house'),
                      onRooms: () => _browse(propertyType: 'private_room'),
                      onPgs: () => _browse(chip: 'pg'),
                      onFlatmates: () => context.push(RoutePaths.roommate),
                    ),
                  ),
                ),
                if (status == ViewStatus.loading)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                      child: ListingListSkeleton(),
                    ),
                  )
                else if (status == ViewStatus.empty)
                  SliverToBoxAdapter(
                    child: _Empty(
                      key: const Key('explore-empty'),
                      title: filters.isDefault && query.isEmpty
                          ? 'No homes in this city yet'
                          : 'No homes match',
                      body: filters.isDefault && query.isEmpty
                          ? 'New homes usually arrive within a few days. '
                                'Try another area meanwhile.'
                          : 'Try a wider budget or clear the filters.',
                      cta: filters.isDefault && query.isEmpty
                          ? 'Search another area'
                          : 'Clear filters',
                      onCta: filters.isDefault && query.isEmpty
                          ? _focus.requestFocus
                          : () {
                              _search.clear();
                              ref.read(listingFilterProvider.notifier).reset();
                            },
                    ),
                  )
                else if (status == ViewStatus.error)
                  SliverToBoxAdapter(
                    child: _Empty(
                      key: const Key('explore-error'),
                      title: 'Could not load homes',
                      body:
                          discovery.error ??
                          'Homes did not load. Check your connection and '
                              'try again.',
                      cta: 'Try again',
                      onCta: () {
                        ref
                            .read(viewPreviewProvider('explore').notifier)
                            .setStatus(ViewStatus.ready);
                        if (ref.read(discoveryProvider).error != null) {
                          unawaited(
                            ref.read(discoveryProvider.notifier).refresh(),
                          );
                        }
                      },
                    ),
                  )
                else ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: homiziText(
                                context,
                                window.total == 1
                                    ? '1 home'
                                    : '${window.total} homes',
                              ),
                              style: Hz.display.copyWith(fontSize: 16),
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
                        key: const Key('explore-count'),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverList.list(
                      children: _feedChildren(
                        context,
                        listings: listings,
                        sort: sort,
                        best: {
                          for (final listing in listings)
                            listing.id: fits[listing.id]?.band == 'great',
                        },
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
                      child: Column(
                        children: [
                          if (window.hasMore) ...[
                            Text(
                              homiziText(
                                context,
                                'Showing ${window.visible.length} of '
                                '${window.total}',
                              ),
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Hz.muted,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _OutlineButton(
                              buttonKey: const Key('show-more-homes'),
                              label: 'Show more homes',
                              onTap: () => setState(() {
                                _windowKey = windowKey;
                                _shown = shown + explorePageSize;
                              }),
                            ),
                          ],
                          if (!filters.isDefault) ...[
                            const SizedBox(height: 6),
                            TextButton(
                              key: const Key('save-this-search'),
                              onPressed: () => unawaited(_saveSearch(filters)),
                              child: Text(
                                homiziText(context, 'Save this search'),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Hz.ink,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }
}

List<Listing> _homesIn(List<Listing> homes, Locality place) => [
  for (final listing in homes)
    if (samePlaceCity(listing.city, place.city) &&
        listing.locality.trim().toLowerCase() ==
            place.name.trim().toLowerCase())
      listing,
];

List<Widget> _feedChildren(
  BuildContext context, {
  required List<Listing> listings,
  required ListingSort sort,
  required Map<String, bool> best,
}) {
  final children = <Widget>[];
  var showedBest = false;
  var showedRest = false;
  for (final listing in listings) {
    final great = sort == ListingSort.bestMatch && (best[listing.id] ?? false);
    if (great && !showedBest) {
      children.add(
        const _FeedHeading(
          title: 'Best matches for you',
          headingKey: Key('best-matches-section'),
        ),
      );
      showedBest = true;
    }
    if (!great && showedBest && !showedRest) {
      children.add(
        const _FeedHeading(
          title: 'More homes',
          headingKey: Key('more-homes-section'),
        ),
      );
      showedRest = true;
    }
    children.add(ResultsListCard(listing: listing));
    children.add(const SizedBox(height: 12));
  }
  return children;
}

/// `.lbl` above a group of homes.
class _FeedHeading extends StatelessWidget {
  const _FeedHeading({required this.title, required this.headingKey});

  final String title;
  final Key headingKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 10),
      child: Text(
        homiziText(context, title).toUpperCase(),
        key: headingKey,
        style: Hz.label,
      ),
    );
  }
}

SavedSearch? _featuredSaved(List<SavedSearch> saved) {
  if (saved.isEmpty) {
    return null;
  }
  var best = saved.first;
  for (final search in saved.skip(1)) {
    if (search.newCount > best.newCount) {
      best = search;
    }
  }
  return best;
}

String _savedLine(SavedSearch search) {
  final label = search.label.trim();
  final place = <String>[
    if ((search.locality ?? '').trim().isNotEmpty &&
        search.locality!.trim() != label)
      search.locality!.trim(),
    if ((search.city ?? '').trim().isNotEmpty && search.city!.trim() != label)
      search.city!.trim(),
  ];
  return [if (label.isNotEmpty) label, ...place].join(' · ');
}

/// Localities in the saved city that already have a home. An empty city,
/// or a city with no homes, hides the area grid so seed places from other
/// cities never appear as "0 homes".
List<Locality> _areasWithHomes({
  required List<Locality> localities,
  required String city,
  required List<Listing> homes,
}) {
  final place = city.trim();
  if (place.isEmpty) {
    return const [];
  }
  final rows = <Locality>[];
  for (final locality in filterLocalities(localities, city: place)) {
    if (_homesIn(homes, locality).isEmpty) {
      continue;
    }
    rows.add(locality);
    if (rows.length == 4) {
      break;
    }
  }
  return rows;
}

ViewStatus _status({
  required ViewStatus preview,
  required bool loading,
  required String? error,
  required bool isEmpty,
}) {
  if (preview != ViewStatus.ready) {
    return preview;
  }
  if (loading) {
    return ViewStatus.loading;
  }
  if (error != null) {
    return ViewStatus.error;
  }
  if (isEmpty) {
    return ViewStatus.empty;
  }
  return ViewStatus.ready;
}

/// Canvas Results header: the bordered back button, the areas picture,
/// the place in italic serif with a line under it, and Saved searches.
class _Header extends StatelessWidget {
  const _Header({
    required this.place,
    required this.newSaved,
    required this.onBack,
    required this.onSaved,
  });

  final String place;
  final int newSaved;
  final VoidCallback onBack;
  final VoidCallback onSaved;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: homiziText(context, 'Back'),
            excludeSemantics: true,
            child: GestureDetector(
              key: const Key('explore-back'),
              onTap: onBack,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFECE6E0)),
                ),
                child: const Icon(
                  Icons.chevron_left_rounded,
                  color: Hz.ink,
                  size: 24,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          const HzArt('step_areas', size: 34),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  place.isEmpty
                      ? homiziText(context, 'Search homes')
                      : homiziText(context, place),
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
                const SizedBox(height: 2),
                Text(
                  homiziText(context, 'Search any area or home'),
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
          Stack(
            clipBehavior: Clip.none,
            children: [
              HzIconButton(
                buttonKey: const Key('open-saved-searches'),
                icon: Icons.bookmark_border_rounded,
                label: 'Saved searches',
                onPressed: onSaved,
              ),
              if (newSaved > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Hz.accent,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Text(
                      '$newSaved',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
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

/// A 52px white field with a thin line, the search mark and a clear cross.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focus,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final on = focus.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 52,
      padding: const EdgeInsets.only(left: 14, right: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: on ? Hz.ink : Hz.line, width: on ? 1.5 : 1),
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, size: 20, color: Hz.muted),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              key: const Key('explore-search-field'),
              controller: controller,
              focusNode: focus,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => focus.unfocus(),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Hz.ink,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                hintText: homiziText(context, 'Search locality or home'),
                hintStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: Hz.muted,
                ),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            IconButton(
              key: const Key('explore-search-clear'),
              tooltip: homiziText(context, 'Clear'),
              onPressed: onClear,
              icon: const Icon(Icons.close_rounded, size: 18, color: Hz.ink),
            ),
        ],
      ),
    );
  }
}

/// The open search: recent searches, then areas that fit what is typed.
class _Suggestions extends StatelessWidget {
  const _Suggestions({
    required this.recent,
    required this.places,
    required this.onRecent,
    required this.onClearRecent,
    required this.onPlace,
  });

  final List<RecentSearch> recent;
  final List<Locality> places;
  final ValueChanged<RecentSearch> onRecent;
  final VoidCallback onClearRecent;
  final ValueChanged<Locality> onPlace;

  @override
  Widget build(BuildContext context) {
    if (recent.isEmpty && places.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      key: const Key('explore-suggestions'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: Hz.card(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (recent.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      homiziText(context, 'Recent searches').toUpperCase(),
                      style: Hz.label,
                    ),
                  ),
                  TextButton(
                    key: const Key('clear-recent-searches'),
                    onPressed: onClearRecent,
                    child: Text(
                      homiziText(context, 'Clear all'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Hz.ink,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            for (final search in recent)
              _SuggestionRow(
                rowKey: Key('recent-search-${search.id}'),
                icon: Icons.history_rounded,
                title: search.label,
                detail: search.city,
                onTap: () => onRecent(search),
              ),
          ],
          if (places.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Text(
                homiziText(context, 'Areas').toUpperCase(),
                style: Hz.label,
              ),
            ),
            for (final place in places)
              _SuggestionRow(
                rowKey: Key('locality-suggestion-${place.slug}'),
                art: 'step_areas',
                title: place.name,
                detail: place.city,
                onTap: () => onPlace(place),
              ),
          ],
        ],
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({
    required this.rowKey,
    required this.title,
    required this.onTap,
    this.detail,
    this.icon,
    this.art,
  });

  final Key rowKey;
  final String title;
  final String? detail;
  final IconData? icon;
  final String? art;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        key: rowKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              if (art != null)
                HzArt(art!, size: 34)
              else
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF0EA),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, size: 18, color: Hz.accent),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, title),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Hz.ink,
                      ),
                    ),
                    if ((detail ?? '').isNotEmpty)
                      Text(
                        homiziText(context, detail!),
                        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.north_west_rounded, size: 16, color: Hz.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.chip`: a 36px white pill with a thin line, ink when [on].
class _Chip extends StatelessWidget {
  const _Chip({
    required this.chipKey,
    required this.label,
    required this.onTap,
    this.icon,
    this.on = false,
  });

  final Key chipKey;
  final String label;
  final IconData? icon;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = on ? Colors.white : Hz.ink;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        key: chipKey,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: on ? Hz.ink : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: on ? Hz.ink : Hz.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                homiziText(context, label),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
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

/// A canvas card row: a picture, a bold line, a muted line, a chevron.
class _RowCard extends StatelessWidget {
  const _RowCard({
    required this.cardKey,
    required this.art,
    required this.title,
    required this.detail,
    required this.onTap,
    this.trailing,
  });

  final Key cardKey;
  final String art;
  final String title;
  final String detail;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        key: cardKey,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          decoration: Hz.card(radius: 18),
          child: Row(
            children: [
              HzArt(art),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, title),
                      style: Hz.display.copyWith(fontSize: 15),
                    ),
                    if (detail.isNotEmpty)
                      Text(
                        homiziText(context, detail),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing ??
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Hz.muted,
                    size: 22,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavedSearchCard extends StatelessWidget {
  const _SavedSearchCard({required this.search, required this.onTap});

  final SavedSearch search;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _RowCard(
      cardKey: const Key('explore-saved-search'),
      art: 'scene_verified',
      title: 'Your saved search',
      detail: _savedLine(search),
      onTap: onTap,
      trailing: search.newCount > 0
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Hz.accent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                homiziText(context, '${search.newCount} new'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            )
          : null,
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({required this.tool, required this.onTap});

  final ToolLink tool;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        key: Key('tool-link-${tool.path}'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: Hz.card(radius: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0EA),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(tool.icon, size: 20, color: Hz.accent),
              ),
              Text(
                homiziText(context, tool.label),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Hz.display.copyWith(fontSize: 14),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Areas with homes as photo cards, then the home types as pictures.
class _Browse extends StatelessWidget {
  const _Browse({
    required this.cityName,
    required this.areas,
    required this.homeCount,
    required this.photoFor,
    required this.onArea,
    required this.onHomes,
    required this.onRooms,
    required this.onPgs,
    required this.onFlatmates,
  });

  final String cityName;
  final List<Locality> areas;
  final int Function(Locality place) homeCount;
  final String? Function(Locality place) photoFor;
  final ValueChanged<Locality> onArea;
  final VoidCallback onHomes;
  final VoidCallback onRooms;
  final VoidCallback onPgs;
  final VoidCallback onFlatmates;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (areas.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  homiziText(
                    context,
                    cityName.isEmpty ? 'Areas' : 'Areas near your office',
                  ),
                  style: Hz.display.copyWith(fontSize: 16),
                ),
              ),
              Text(
                homiziText(context, 'with homes'),
                style: const TextStyle(fontSize: 12.5, color: Hz.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < areas.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _area(context, areas[i])),
                const SizedBox(width: 10),
                Expanded(
                  child: i + 1 < areas.length
                      ? _area(context, areas[i + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ],
          const SizedBox(height: 18),
        ],
        Text(
          homiziText(context, 'Browse by type'),
          style: Hz.display.copyWith(fontSize: 16),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final (art, label, tap) in [
              ('home_flat', 'Homes', onHomes),
              ('home_room', 'Rooms', onRooms),
              ('home_pg', 'PGs', onPgs),
              ('home_flatmate', 'Flatmates', onFlatmates),
            ])
              Expanded(
                child: Semantics(
                  button: true,
                  label: homiziText(context, label),
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: Key('explore-type-$art'),
                    behavior: HitTestBehavior.opaque,
                    onTap: tap,
                    child: Column(
                      children: [
                        HzArt(art, size: 50),
                        const SizedBox(height: 6),
                        Text(
                          homiziText(context, label),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Hz.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _area(BuildContext context, Locality place) {
    final count = homeCount(place);
    final photo = photoFor(place);
    return Semantics(
      button: true,
      child: GestureDetector(
        key: Key('explore-area-${place.slug}'),
        onTap: () => onArea(place),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: Hz.card(radius: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 86,
                  width: double.infinity,
                  child: photo == null
                      ? const ColoredBox(
                          color: Color(0xFFFFF6F1),
                          child: Center(child: HzArt('step_areas', size: 52)),
                        )
                      : ListingPhoto(asset: photo, semanticLabel: place.name),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  homiziText(context, place.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Hz.display.copyWith(fontSize: 14),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 2),
                child: Text(
                  homiziText(context, count == 1 ? '1 home' : '$count homes'),
                  style: const TextStyle(fontSize: 12, color: Hz.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The canvas empty and error block: a picture, a title, a line and the
/// main button.
class _Empty extends StatelessWidget {
  const _Empty({
    required this.title,
    required this.body,
    required this.cta,
    required this.onCta,
    super.key,
  });

  final String title;
  final String body;
  final String cta;
  final VoidCallback onCta;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 120),
      child: Column(
        children: [
          HzEmptyLine(body, art: 'glass_1bhk', title: title),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: HzCta(
              buttonKey: const Key('explore-empty-cta'),
              label: cta,
              onPressed: onCta,
            ),
          ),
        ],
      ),
    );
  }
}

/// `.btn.sec`: white with a thin line, ink text.
class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.buttonKey,
    required this.label,
    required this.onTap,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        key: buttonKey,
        onTap: onTap,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Hz.line, width: 1.5),
          ),
          child: Text(
            homiziText(context, label),
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Hz.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Sort and who posted, as a canvas sheet: a title with an italic word,
/// rows with a round tick, then the poster chips.
class _SortSheet extends ConsumerWidget {
  const _SortSheet({
    required this.sort,
    required this.signedIn,
    required this.onSort,
    required this.onAllFilters,
  });

  final ListingSort sort;
  final bool signedIn;
  final ValueChanged<ListingSort> onSort;
  final VoidCallback onAllFilters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(listingFilterProvider);
    final kinds = current.posterKinds;
    return SafeArea(
      child: SingleChildScrollView(
        key: const Key('explore-sort-sheet'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${homiziText(context, 'Sort')} ',
                    style: Hz.display.copyWith(fontSize: 21),
                  ),
                  TextSpan(
                    text: homiziText(context, 'homes'),
                    style: Hz.serif.copyWith(fontSize: 21),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (final entry in _sortLabels.entries)
              if (signedIn || entry.key != ListingSort.bestMatch)
                _TickRow(
                  rowKey: Key('explore-sort-${entry.key.name}'),
                  label: entry.value,
                  on: sort == entry.key,
                  onTap: () => onSort(entry.key),
                ),
            const SizedBox(height: 14),
            Text(
              homiziText(context, 'Posted by').toUpperCase(),
              style: Hz.label,
            ),
            const SizedBox(height: 10),
            Wrap(
              key: const Key('poster-kind-filter'),
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final kind in posterKindOrder)
                  HzChip(
                    chipKey: Key('poster-filter-$kind'),
                    label: posterKindLabel(kind),
                    selected: posterKindAllowed(kind, kinds),
                    onTap: () => ref
                        .read(listingFilterProvider.notifier)
                        .replace(
                          current.copyWith(
                            posterKinds: _togglePoster(kinds, kind),
                          ),
                        ),
                  ),
              ],
            ),
            if (signedIn) ...[
              const SizedBox(height: 18),
              _OutlineButton(
                buttonKey: const Key('explore-all-filters'),
                label: 'All filters',
                onTap: onAllFilters,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Every kind is on when none is picked. Turning the last one off, or all
/// of them on, goes back to every kind.
List<String> _togglePoster(List<String> selected, String kind) {
  final all = selected.isEmpty || selected.length >= posterKindOrder.length;
  final next = all
      ? List<String>.of(posterKindOrder)
      : List<String>.of(selected);
  if (!next.remove(kind)) {
    next.add(kind);
  }
  if (next.isEmpty || next.length >= posterKindOrder.length) {
    return const [];
  }
  return next;
}

class _TickRow extends StatelessWidget {
  const _TickRow({
    required this.rowKey,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final Key rowKey;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        key: rowKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 50,
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFEEE9E4))),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  homiziText(context, label),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                    color: on ? const Color(0xFFCC3015) : Hz.ink,
                  ),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? Hz.orange : Colors.white,
                  border: Border.all(
                    color: on ? Hz.orange : const Color(0xFFD8D1CA),
                    width: 2,
                  ),
                ),
                child: on
                    ? const Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: Colors.white,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
