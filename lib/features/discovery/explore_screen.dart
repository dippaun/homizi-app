import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/network/offline_failure.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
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
import 'package:homizi/features/discovery/listing_card.dart';
import 'package:homizi/features/discovery/poster_kind_filter.dart';
import 'package:homizi/features/explore/explore_gateway.dart';
import 'package:homizi/features/explore/explore_providers.dart';
import 'package:homizi/features/explore/saved_search.dart';
import 'package:homizi/features/explore/tool_routes.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/maps/explore_map_view.dart';
import 'package:homizi/features/matching/homizi_ai_loader.dart';
import 'package:homizi/features/ranking/deck_rank.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/ui/kit/kit.dart';

enum _ExplorePane { homes, tools }

enum _ExploreView { list, map }

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _search = SearchController();
  final _recentRevision = ValueNotifier<int>(0);
  var _sort = ListingSort.bestMatch;
  final _grouped = false;
  var _pane = _ExplorePane.homes;
  var _view = _ExploreView.list;
  var _shown = explorePageSize;
  String? _windowKey;

  @override
  void initState() {
    super.initState();
    _search.addListener(_publishQuery);
  }

  @override
  void dispose() {
    _search.removeListener(_publishQuery);
    _search.dispose();
    _recentRevision.dispose();
    super.dispose();
  }

  void _publishQuery() {
    ref.read(listingFilterProvider.notifier).setQuery(_search.text);
  }

  void _openSortSheet() {
    final signedIn = ref.read(signedInProvider);
    showHomiziSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OptionGrid(
                    children: [
                      if (signedIn)
                        OptionTile(
                          label: homiziText(context, 'Best match'),
                          icon: Icons.verified_outlined,
                          selected: _sort == ListingSort.bestMatch,
                          onTap: () {
                            setState(() => _sort = ListingSort.bestMatch);
                            Navigator.pop(sheetContext);
                          },
                        ),
                      OptionTile(
                        label: homiziText(context, 'Newest'),
                        icon: Icons.schedule_outlined,
                        selected: _sort == ListingSort.newest,
                        onTap: () {
                          setState(() => _sort = ListingSort.newest);
                          Navigator.pop(sheetContext);
                        },
                      ),
                      OptionTile(
                        label: homiziText(context, 'Rent, low to high'),
                        icon: RealLifeIcons.wallet,
                        selected: _sort == ListingSort.rentLow,
                        onTap: () {
                          setState(() => _sort = ListingSort.rentLow);
                          Navigator.pop(sheetContext);
                        },
                      ),
                      OptionTile(
                        label: homiziText(context, 'Rent, high to low'),
                        icon: RealLifeIcons.wallet,
                        selected: _sort == ListingSort.rentHigh,
                        onTap: () {
                          setState(() => _sort = ListingSort.rentHigh);
                          Navigator.pop(sheetContext);
                        },
                      ),
                      OptionTile(
                        label: homiziText(context, 'Move-in, earliest'),
                        icon: RealLifeIcons.calendar,
                        selected: _sort == ListingSort.moveIn,
                        onTap: () {
                          setState(() => _sort = ListingSort.moveIn);
                          Navigator.pop(sheetContext);
                        },
                      ),
                      OptionTile(
                        label: homiziText(context, 'Most viewed'),
                        icon: Icons.visibility_outlined,
                        selected: _sort == ListingSort.mostViewed,
                        onTap: () {
                          setState(() => _sort = ListingSort.mostViewed);
                          Navigator.pop(sheetContext);
                        },
                      ),
                    ],
                  ),
                  const Divider(),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      homiziText(context, 'Posted by'),
                      style: const TextStyle(
                        color: HomiziColors.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Consumer(
                    builder: (context, ref, _) {
                      final current = ref.watch(listingFilterProvider);
                      return PosterKindFilter(
                        selected: current.posterKinds,
                        onChanged: (kinds) {
                          ref
                              .read(listingFilterProvider.notifier)
                              .replace(current.copyWith(posterKinds: kinds));
                        },
                      );
                    },
                  ),
                  if (signedIn) ...[
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.tune),
                      title: Text(homiziText(context, 'All filters')),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        context.push(RoutePaths.searchStart);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _chooseLocality(Locality locality) async {
    _search.text = locality.name;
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

  void _openBrowse({String? chip, String? propertyType}) {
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
    context.push(RoutePaths.searchStart);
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
    final windowKey = '${filters.signature}|$sort|$_grouped';
    final shown = _windowKey == windowKey ? _shown : explorePageSize;
    final window = windowFeed(ordered, shown: shown);
    final listings = window.visible;
    final searching = filters.query.trim().isNotEmpty;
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
    ref.watch(recentSearchesProvider);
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
    );

    final exploreTitle = cityName.isEmpty ? 'Explore' : 'Explore $cityName';
    return HandoffScaffold(
      bar: HandoffBar(
        title: homiziText(context, exploreTitle),
        titleSize: 20,
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(RoutePaths.explore);
          }
        },
        trailing: HandoffPill(
          label: homiziText(context, 'Change city'),
          icon: Icons.place_outlined,
          onTap: () => context.push(RoutePaths.searchStart),
        ),
      ),
      body: HomiziAiMatchGate(
        loading: status == ViewStatus.loading,
        kind: HomiziAiKind.homes,
        child: CustomScrollView(
          slivers: [
            if (featured != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: _SavedSearchCard(
                    search: featured,
                    onTap: () {
                      ref
                          .read(listingFilterProvider.notifier)
                          .replace(featured.filters);
                    },
                  ),
                ),
              ),
            HomiziPinnedBar(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    TextButton.icon(
                      key: const Key('explore-set-priorities'),
                      onPressed: () => context.push(RoutePaths.priorities),
                      icon: const Icon(Icons.tune, color: HomiziColors.ink),
                      label: Text(homiziText(context, 'Filters')),
                    ),
                    TextButton.icon(
                      onPressed: _openSortSheet,
                      icon: const Icon(Icons.sort, color: HomiziColors.ink),
                      label: Text(homiziText(context, 'Sort')),
                    ),
                    TextButton.icon(
                      key: const Key('open-saved-searches'),
                      onPressed: () => context.push(RoutePaths.savedSearches),
                      icon: Badge(
                        isLabelVisible: newSaved > 0,
                        label: Text('$newSaved'),
                        child: const Icon(
                          Icons.bookmark_outline,
                          color: HomiziColors.ink,
                        ),
                      ),
                      label: Text(homiziText(context, 'Saved')),
                    ),
                  ],
                ),
              ),
            ),
            if (showOwners)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Card(
                    key: const Key('for-owners-home'),
                    color: HomiziColors.accentWash,
                    child: ListTile(
                      leading: const Icon(Icons.home_work_outlined),
                      title: Text(homiziText(context, 'List your home free')),
                      subtitle: Text(
                        homiziText(
                          context,
                          'For owners. Zero brokerage, from list to visit.',
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(RoutePaths.forOwners),
                    ),
                  ),
                ),
              ),
            if (tools.isNotEmpty && status == ViewStatus.ready)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: SegmentedButton<_ExplorePane>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: _ExplorePane.homes,
                        label: Text(homiziText(context, 'Find a home')),
                      ),
                      ButtonSegment(
                        value: _ExplorePane.tools,
                        label: Text(homiziText(context, 'Tools')),
                      ),
                    ],
                    selected: {_pane},
                    onSelectionChanged: (next) =>
                        setState(() => _pane = next.first),
                  ),
                ),
              ),
            if (tools.isNotEmpty && _pane == _ExplorePane.tools)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.4,
                  ),
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final tool = tools[index];
                    return Card(
                      child: InkWell(
                        key: Key('tool-link-${tool.path}'),
                        onTap: () => context.push(tool.path),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(tool.icon),
                            const SizedBox(height: 8),
                            Text(
                              homiziText(context, tool.label),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    );
                  }, childCount: tools.length),
                ),
              )
            else ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: SearchAnchor.bar(
                    searchController: _search,
                    barHintText: homiziText(context, 'Search locality or home'),
                    barLeading: const Icon(Icons.search),
                    onChanged: ref
                        .read(listingFilterProvider.notifier)
                        .setQuery,
                    suggestionsBuilder: (context, controller) {
                      final typed = controller.text.trim().toLowerCase();
                      final places = typed.isEmpty
                          ? suggestions.take(8)
                          : filterLocalities(
                              localities,
                              city: filters.city,
                              query: controller.text,
                            ).take(8);
                      return [
                        if (typed.isEmpty)
                          ValueListenableBuilder<int>(
                            valueListenable: _recentRevision,
                            builder: (context, _, _) {
                              final current =
                                  ref.read(recentSearchesProvider).value ??
                                  const [];
                              if (current.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ListTile(
                                    title: Text(
                                      homiziText(context, 'Recent searches'),
                                    ),
                                    trailing: TextButton(
                                      key: const Key('clear-recent-searches'),
                                      onPressed: () async {
                                        await ref
                                            .read(exploreGatewayProvider)
                                            .clearRecentSearches();
                                        ref.invalidate(recentSearchesProvider);
                                        await ref.read(
                                          recentSearchesProvider.future,
                                        );
                                        if (mounted) {
                                          _recentRevision.value++;
                                        }
                                      },
                                      child: Text(
                                        homiziText(context, 'Clear all'),
                                      ),
                                    ),
                                  ),
                                  for (final search in current)
                                    ListTile(
                                      key: Key('recent-search-${search.id}'),
                                      leading: const Icon(Icons.history),
                                      title: Text(
                                        homiziText(context, search.label),
                                      ),
                                      subtitle: search.city == null
                                          ? null
                                          : Text(
                                              homiziText(context, search.city!),
                                            ),
                                      onTap: () {
                                        final label =
                                            search.locality ?? search.query;
                                        controller.closeView(label);
                                        ref
                                            .read(
                                              listingFilterProvider.notifier,
                                            )
                                            .replace(
                                              ListingFilters(
                                                city: search.city,
                                                locality: search.locality,
                                                query: search.query,
                                              ),
                                            );
                                        _search.text = label;
                                      },
                                    ),
                                ],
                              );
                            },
                          ),
                        for (final place in places)
                          ListTile(
                            key: Key('locality-suggestion-${place.slug}'),
                            title: Text(homiziText(context, place.name)),
                            subtitle: Text(homiziText(context, place.city)),
                            onTap: () {
                              controller.closeView(place.name);
                              unawaited(_chooseLocality(place));
                            },
                          ),
                      ];
                    },
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          key: const Key('explore-view-toggle'),
                          label: Text(
                            homiziText(
                              context,
                              _view == _ExploreView.list ? 'Map' : 'List',
                            ),
                          ),
                          selected: _view == _ExploreView.map,
                          onSelected: (_) {
                            setState(() {
                              _view = _view == _ExploreView.list
                                  ? _ExploreView.map
                                  : _ExploreView.list;
                            });
                          },
                        ),
                      ),
                      for (final chip in quickChips)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            key: Key('quick-chip-$chip'),
                            label: Text(
                              homiziText(context, quickChipLabel(chip)),
                            ),
                            selected: filters.quickChip == chip,
                            onSelected: (selected) {
                              ref
                                  .read(listingFilterProvider.notifier)
                                  .replace(
                                    selected
                                        ? filters.copyWith(quickChip: chip)
                                        : filters.copyWith(
                                            clearQuickChip: true,
                                          ),
                                  );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: _ExploreBrowse(
                    cityName: cityName,
                    areas: areas,
                    homeCount: (place) => source
                        .where(
                          (listing) =>
                              samePlaceCity(listing.city, place.city) &&
                              listing.locality.trim().toLowerCase() ==
                                  place.name.trim().toLowerCase(),
                        )
                        .length,
                    photoFor: (place) {
                      for (final listing in source) {
                        final same =
                            samePlaceCity(listing.city, place.city) &&
                            listing.locality.trim().toLowerCase() ==
                                place.name.trim().toLowerCase();
                        if (same && listing.photoAssets.isNotEmpty) {
                          return listing.photoAssets.first;
                        }
                      }
                      return null;
                    },
                    onArea: (place) => unawaited(_chooseLocality(place)),
                    onHomes: () => _openBrowse(chip: 'full_house'),
                    onRooms: () => _openBrowse(propertyType: 'private_room'),
                    onPgs: () => _openBrowse(chip: 'pg'),
                    onFlatmates: () => context.push(RoutePaths.roommate),
                  ),
                ),
              ),
              if (status == ViewStatus.ready && window.hasMore && !_grouped)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        Text(
                          homiziText(
                            context,
                            'Showing ${window.visible.length} of ${window.total}',
                          ),
                        ),
                        if (!filters.isDefault)
                          TextButton(
                            key: const Key('save-this-search'),
                            onPressed: () => unawaited(_saveSearch(filters)),
                            child: Text(
                              homiziText(context, 'Save this search'),
                            ),
                          ),
                        TextButton(
                          key: const Key('show-more-homes'),
                          onPressed: () {
                            setState(() {
                              _windowKey = windowKey;
                              _shown = shown + explorePageSize;
                            });
                          },
                          child: Text(homiziText(context, 'Show more homes')),
                        ),
                      ],
                    ),
                  ),
                ),
              if (offline) const SliverToBoxAdapter(child: OfflineNote()),
              if (ref.watch(showStatePreviewProvider))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: StatePreviewBar(
                      status: preview,
                      onChanged: ref
                          .read(viewPreviewProvider('explore').notifier)
                          .setStatus,
                    ),
                  ),
                ),
              if (_grouped && status == ViewStatus.ready)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text(
                      homiziText(
                        context,
                        'Grouped by locality. A map needs a maps provider, so homes are listed by area.',
                      ),
                    ),
                  ),
                ),
              if (_view == _ExploreView.map && status == ViewStatus.ready)
                SliverFillRemaining(
                  child: ExploreMapView(
                    listings: ordered,
                    tileUrl: ref.watch(appConfigProvider).osmTileUrl,
                    userAgent: ref.watch(appConfigProvider).osmUserAgent,
                    onOpenListing: (id) => context.push(RoutePaths.listing(id)),
                  ),
                )
              else if (status == ViewStatus.empty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _ExploreEmpty(
                    onChangeCity: () => context.push(RoutePaths.searchStart),
                  ),
                )
              else if (status != ViewStatus.ready)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: AsyncStateBody(
                    status: status,
                    loadingMessage: 'Looking for published homes…',
                    skeleton: const ListingListSkeleton(),
                    emptyTitle: 'No homes match',
                    emptyAnimation: HomiziAnim.emptyListings,
                    emptyMessage: filters.isDefault && !searching
                        ? 'Published listings will show up here.'
                        : 'Try a wider budget or clear the filters.',
                    emptyActionLabel: filters.isDefault && !searching
                        ? null
                        : 'Clear filters',
                    onEmptyAction: filters.isDefault && !searching
                        ? null
                        : () {
                            _search.clear();
                            ref.read(listingFilterProvider.notifier).reset();
                          },
                    errorTitle: 'Could not load homes',
                    errorMessage:
                        discovery.error ??
                        'The demo feed failed on purpose. Retry returns to the sample listings.',
                    onRetry: () {
                      ref
                          .read(viewPreviewProvider('explore').notifier)
                          .setStatus(ViewStatus.ready);
                      if (ref.read(discoveryProvider).error != null) {
                        unawaited(
                          ref.read(discoveryProvider.notifier).refresh(),
                        );
                      }
                    },
                    child: const SizedBox.shrink(),
                  ),
                )
              else if (_grouped)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  sliver: SliverList.list(
                    children: [
                      for (final entry in groupListingsByLocality(
                        ordered,
                      ).entries)
                        ExpansionTile(
                          key: Key('locality-group-${entry.key}'),
                          initiallyExpanded: ordered.length <= explorePageSize,
                          title: Text(homiziText(context, entry.key)),
                          subtitle: Text(
                            homiziText(context, '${entry.value.length} homes'),
                          ),
                          children: [
                            for (final listing in entry.value) ...[
                              ListingCard(listing: listing),
                              const SizedBox(height: 16),
                            ],
                          ],
                        ),
                    ],
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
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
            ],
          ],
        ),
      ),
    );
  }
}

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
    children.add(ListingCard(listing: listing));
    children.add(const SizedBox(height: 16));
  }
  return children;
}

class _FeedHeading extends StatelessWidget {
  const _FeedHeading({required this.title, required this.headingKey});

  final String title;
  final Key headingKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        homiziText(context, title),
        key: headingKey,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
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

class _SavedSearchCard extends StatelessWidget {
  const _SavedSearchCard({required this.search, required this.onTap});

  final SavedSearch search;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final line = _savedLine(search);
    return HandoffSection(
      onTap: onTap,
      child: Row(
        children: [
          const IconTile(
            icon: Icons.notifications_none,
            meaning: IconTileMeaning.alerts,
            label: 'Saved search',
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, 'Your saved search'),
                  style: handoffBody.copyWith(fontWeight: FontWeight.w700),
                ),
                if (line.isNotEmpty)
                  Text(homiziText(context, line), style: handoffLabel),
              ],
            ),
          ),
          if (search.newCount > 0) ...[
            const SizedBox(width: 8),
            const HandoffPulseDot(),
            const SizedBox(width: 6),
            DecoratedBox(
              decoration: const BoxDecoration(
                color: HomiziColors.primary,
                borderRadius: BorderRadius.all(Radius.circular(999)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Text(
                  homiziText(context, '${search.newCount} new'),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: HomiziColors.onPrimary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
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

class _ExploreBrowse extends StatelessWidget {
  const _ExploreBrowse({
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
      crossAxisAlignment: CrossAxisAlignment.start,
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
                  style: handoffSectionTitle,
                ),
              ),
              Text(
                homiziText(context, 'with homes'),
                style: handoffLabel.copyWith(fontSize: 12.5),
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
                      : const SizedBox(height: 130),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
        ],
        Text(homiziText(context, 'Browse by type'), style: handoffSectionTitle),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: HandoffTypeTile(
                label: homiziText(context, 'Homes'),
                icon: Icons.home_outlined,
                onTap: onHomes,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: HandoffTypeTile(
                label: homiziText(context, 'Rooms'),
                icon: Icons.meeting_room_outlined,
                onTap: onRooms,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: HandoffTypeTile(
                label: homiziText(context, 'PGs'),
                icon: Icons.apartment_outlined,
                onTap: onPgs,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: HandoffTypeTile(
                label: homiziText(context, 'Flatmates'),
                icon: Icons.groups_outlined,
                color: HomiziColors.roommate,
                onTap: onFlatmates,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _area(BuildContext context, Locality place) {
    final count = homeCount(place);
    final detail = count == 1 ? '1 home' : '$count homes';
    final photo = photoFor(place);
    return HandoffAreaCard(
      name: homiziText(context, place.name),
      detail: homiziText(context, detail),
      photo: photo == null
          ? null
          : ListingPhoto(asset: photo, semanticLabel: place.name),
      onTap: () => onArea(place),
    );
  }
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
    final count = homes
        .where(
          (listing) =>
              samePlaceCity(listing.city, locality.city) &&
              listing.locality.trim().toLowerCase() ==
                  locality.name.trim().toLowerCase(),
        )
        .length;
    if (count == 0) {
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

class _ExploreEmpty extends StatelessWidget {
  const _ExploreEmpty({required this.onChangeCity});

  final VoidCallback onChangeCity;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                'assets/photos/living_04.webp',
                height: 160,
                width: 240,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              homiziText(context, 'No homes in this city yet'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontWeight: FontWeight.w800,
                fontSize: 20,
                color: HomiziColors.ink,
              ),
            ),
            const SizedBox(height: 16),
            HandoffCta(
              label: homiziText(context, 'Change city'),
              onPressed: onChangeCity,
            ),
          ],
        ),
      ),
    );
  }
}
