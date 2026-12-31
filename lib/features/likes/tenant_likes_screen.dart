import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/format/feed_time.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/layout/homizi_frame.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/likes/liked_you.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/matches/mutual_matches.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/profile/domain/profile_activity.dart';
import 'package:homizi/features/profile/profile_hub_providers.dart';
import 'package:homizi/features/roles/flatmate_mode.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_tenant.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

enum TenantLikeSegment { liked, likedYou, visits }

/// The viewer's visits for the Visits tab, newest day first. Empty when the
/// activity read fails, so the tab never shows made-up rows.
final likesVisitsProvider = FutureProvider.autoDispose<List<ActivityVisit>>((
  ref,
) async {
  try {
    final activity = await ref.watch(profileHubGatewayProvider).loadActivity();
    final visits = [...activity.visits]
      ..sort((a, b) => b.dayIso.compareTo(a.dayIso));
    return visits;
  } on Object {
    return const <ActivityVisit>[];
  }
});

/// Likes, rebuilt from the canvas (Likes and LikesEmpty): a row of ringed
/// stories, three tabs with an orange line (Liked, Liked you, Visits) and
/// photo rows. All data is the live likes graph and visits from Supabase.
class TenantLikesScreen extends ConsumerStatefulWidget {
  const TenantLikesScreen({super.key});

  @override
  ConsumerState<TenantLikesScreen> createState() => _TenantLikesScreenState();
}

class _TenantLikesScreenState extends ConsumerState<TenantLikesScreen> {
  var _segment = TenantLikeSegment.liked;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) {
        return;
      }
      unawaited(ref.read(finderProvider.notifier).ensureLoaded());
    });
  }

  bool _showBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      return true;
    }
    return !homiziPathIsRootHome(
      router.routeInformationProvider.value.uri.path,
    );
  }

  @override
  Widget build(BuildContext context) {
    final liked = _likedCount(ref);
    final likedYouAsync = ref.watch(likedYouAllProvider);
    final likedYou = likedYouAsync.asData?.value.length ?? 0;
    final visitsAsync = ref.watch(likesVisitsProvider);
    final visits = visitsAsync.asData?.value ?? const <ActivityVisit>[];
    final settled =
        !_graphLoading(ref) &&
        !likedYouAsync.isLoading &&
        !visitsAsync.isLoading;
    // Canvas LikesEmpty: nothing liked, nobody liked you and no visits.
    final empty = settled && liked == 0 && likedYou == 0 && visits.isEmpty;

    return MinTouchScope(
      child: Scaffold(
        key: const Key('tenant-likes-screen'),
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: HomiziFrame(
            child: empty
                ? ListView(
                    key: const Key('likes-empty'),
                    padding: const EdgeInsets.only(bottom: 110),
                    children: [
                      const HzPlainTitleBar(title: 'Likes'),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                        child: HzEmptyPage(
                          art: 'home_master_room',
                          badge: 'Your likes show here',
                          title: 'No liked homes',
                          italic: 'yet',
                          body:
                              'Tap the heart on a home you like. Owners see '
                              'it and can reply, and the home stays here for '
                              'you.',
                          steps: const [
                            ('glass_2bhk', 'Swipe homes', 'Matched to you'),
                            ('scene_chat', 'Tap the heart', 'Owner gets told'),
                            ('visit_yes', 'Book a visit', 'See it in person'),
                          ],
                          cta: 'Start swiping',
                          ctaKey: const Key('likes-empty-swipe'),
                          onCta: () => context.go(RoutePaths.explore),
                          footnote:
                              'Likes are private between you and the owner',
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
                        child: Row(
                          children: [
                            if (_showBack(context)) ...[
                              HzBackButton(
                                onPressed: () => handoffLeave(context),
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: Text(
                                homiziText(context, 'Likes'),
                                style: Hz.display.copyWith(fontSize: 28),
                              ),
                            ),
                            IconButton(
                              key: const Key('likes-search'),
                              tooltip: homiziText(context, 'Search homes'),
                              onPressed: () =>
                                  context.push(RoutePaths.deepSearch),
                              icon: const Icon(
                                Icons.search_rounded,
                                color: Hz.ink,
                                size: 23,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const _LikeStories(),
                      HzTabs(
                        key: const Key('tenant-likes-segments'),
                        selected: _segment.index,
                        onSelected: (index) => setState(
                          () => _segment = TenantLikeSegment.values[index],
                        ),
                        tabs: [
                          HzTab(
                            key: const Key('likes-tab-liked'),
                            icon: Icons.favorite_border,
                            label: 'Liked · $liked',
                          ),
                          HzTab(
                            key: const Key('likes-tab-liked-you'),
                            live: likedYou > 0,
                            icon: Icons.favorite_rounded,
                            label: 'Liked you · $likedYou',
                          ),
                          HzTab(
                            key: const Key('likes-tab-visits'),
                            icon: Icons.calendar_today_outlined,
                            label: 'Visits · ${visits.length}',
                          ),
                        ],
                      ),
                      Expanded(
                        child: KeyedSubtree(
                          child: switch (_segment) {
                            TenantLikeSegment.liked => const _LikedPane(
                              key: ValueKey('liked'),
                            ),
                            TenantLikeSegment.likedYou => ListView(
                              key: const Key('tenant-liked-you-list'),
                              padding: const EdgeInsets.only(
                                top: 6,
                                bottom: 110,
                              ),
                              children: const [LikedYouPane(embedded: true)],
                            ),
                            TenantLikeSegment.visits => _VisitsPane(
                              key: const ValueKey('visits'),
                              visits: visits,
                            ),
                          },
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// First read of the live likes graph, before any answer has arrived.
bool _graphLoading(WidgetRef ref) {
  final graph = ref.watch(socialGraphProvider);
  return graph.isLoading && !graph.hasValue;
}

SocialSnapshot? _liveGraph(WidgetRef ref) {
  final graph = ref.watch(socialGraphProvider).asData?.value;
  if (graph == null || !graph.live) {
    return null;
  }
  return graph;
}

int _likedCount(WidgetRef ref) {
  // The tab never shows fewer than the Liked list below it. The live graph
  // missed homes liked from the listing page, so the tab read 0 over two
  // liked homes.
  final shown = _likedHomes(ref).length + _likedPeople(ref).length;
  final graph = _liveGraph(ref);
  if (graph != null) {
    final city = ref.watch(feedCityProvider);
    return graph.outgoingPeople(city).length + graph.outgoingHomes(city).length;
  }
  return shown;
}

/// Ids of mutual matches the banner is about. The same ids the Matches tab
/// lists, so dismissing one set cannot hide a different set.
List<String> _mutualMatchIds(WidgetRef ref) {
  final graph = _liveGraph(ref);
  if (graph != null) {
    return [
      for (final pair in graph.activeMatches(ref.watch(feedCityProvider)))
        pair.id,
    ];
  }
  return [
    for (final match in _realMatches(ref)) match.matchId,
    for (final person in _matchedPeople(ref)) person.id,
  ];
}

List<Listing> _likedHomes(WidgetRef ref) {
  final discovery = ref.watch(discoveryProvider);
  final homes = <Listing>[
    for (final id in discovery.likedIds)
      if (isUuid(id)) ?discovery.byId(id),
  ];
  return orderListingsByCity(homes, ref.watch(feedCityProvider));
}

List<FinderPerson> _likedPeople(WidgetRef ref) {
  final finder = ref.watch(finderProvider);
  if (finder.sample) {
    return const [];
  }
  final city = ref.watch(feedCityProvider);
  return [
    for (final person in finder.people)
      if (isUuid(person.id) &&
          finder.interested.contains(person.id) &&
          _sameCity(person.traits.city, city))
        person,
  ];
}

List<FinderPerson> _matchedPeople(WidgetRef ref) {
  return [
    for (final person in _likedPeople(ref))
      if (person.seeker.likesYou) person,
  ];
}

List<MatchSummary> _realMatches(WidgetRef ref) {
  final config = ref.watch(appConfigProvider);
  final discovery = ref.watch(discoveryProvider);
  final demoMode =
      !config.connectsToSupabase ||
      ref.watch(forceDemoModeProvider) ||
      config.demoSkipLogin;
  final city = ref.watch(feedCityProvider);
  return [
    for (final match in mutualMatchRows(
      discovery: discovery,
      demoMode: demoMode,
      roomieLikedIds: ref.watch(roomieProvider).interested,
    ))
      if (_matchInCity(match, discovery, city)) match,
  ];
}

bool _sameCity(String itemCity, String viewerCity) {
  final city = viewerCity.trim();
  if (city.isEmpty || itemCity.trim().isEmpty) {
    return true;
  }
  return samePlaceCity(itemCity, city);
}

bool _matchInCity(
  MatchSummary match,
  DiscoveryState discovery,
  String viewerCity,
) {
  final id = match.listingId;
  if (id == null) {
    return true;
  }
  final listing = discovery.byId(id);
  if (listing == null) {
    return true;
  }
  return _sameCity(listing.city, viewerCity);
}

/// One thing in the Liked or Matches list, from either data source.
class _Item {
  const _Item({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.photo,
    required this.onTap,
    this.fresh = false,
    this.unread = false,
    this.trailing,
    this.story = '',
  });

  final String id;
  final String title;
  final String subtitle;
  final String photo;
  final VoidCallback onTap;
  final bool fresh;
  final bool unread;
  final Widget? trailing;

  /// The short name under the story ring.
  final String story;
}

String _homePhoto(Listing home) => home.photoAssets.isEmpty
    ? (home.hostAvatarUrl ?? '')
    : home.photoAssets.first;

String _short(String place) {
  final words = place.trim().split(RegExp(r'\s+'));
  if (words.length < 2) {
    return place.trim();
  }
  return '${words.first} ${words[1].characters.first}.';
}

/// When the viewer liked [homeId]: Today, Yesterday, a weekday this week,
/// else "12 Dec". Null when the graph has no like row for it.
String? _likedDay(BuildContext context, SocialSnapshot graph, String homeId) {
  DateTime? at;
  for (final like in graph.likes) {
    if (like.actorId == graph.selfId && like.targetId == homeId) {
      if (at == null || like.createdAt.isAfter(at)) {
        at = like.createdAt;
      }
    }
  }
  if (at == null) {
    return null;
  }
  return homiziText(context, dayLabel(at.toLocal(), DateTime.now()));
}

List<_Item> _likedItems(BuildContext context, WidgetRef ref) {
  final graph = _liveGraph(ref);
  final flatmateMode = ref.watch(flatmateModeProvider);
  final matched = _mutualMatchIds(ref).toSet();
  if (graph != null) {
    final city = ref.watch(feedCityProvider);
    final matchedPeople = {
      for (final pair in graph.activeMatches(city)) pair.otherUserId,
    };
    final matchedHomes = {
      for (final pair in graph.activeMatches(city))
        if (!pair.roommateMatch && pair.home != null) pair.home!.id,
    };
    return [
      for (final person in graph.outgoingPeople(city))
        _Item(
          id: person.id,
          title: person.name,
          subtitle: [
            if (matchedPeople.contains(person.id))
              homiziText(context, 'Liked you back. Say hi')
            else
              homiziText(context, 'You liked them'),
            if (person.city.isNotEmpty) person.city,
          ].join(' · '),
          photo: person.photoRef ?? '',
          fresh: matchedPeople.contains(person.id),
          unread: matchedPeople.contains(person.id),
          story: person.name.split(' ').first,
          onTap: () => context.push(RoutePaths.roommatePerson(person.id)),
        ),
      if (!flatmateMode)
        for (final home in graph.outgoingHomes(city))
          _Item(
            id: home.id,
            title: home.title,
            // Canvas: "84% match · ₹23,000 · Tue". The % is the one
            // flat_fit score; the day is when the like was saved.
            subtitle: [
              if (matchedHomes.contains(home.id))
                homiziText(context, 'Owner liked you back. Say hi')
              else if (watchListingFit(ref, home.id)?.score case final score?)
                '$score% match'
              else
                home.place,
              if (home.rentInr != null) formatInr(home.rentInr!),
              ?_likedDay(context, graph, home.id),
            ].where((part) => part.isNotEmpty).join(' · '),
            photo: ref.watch(discoveryProvider).byId(home.id) == null
                ? ''
                : _homePhoto(ref.watch(discoveryProvider).byId(home.id)!),
            fresh: matchedHomes.contains(home.id),
            unread: matchedHomes.contains(home.id),
            story: _short(home.locality.isEmpty ? home.title : home.locality),
            onTap: () => context.push(RoutePaths.listing(home.id)),
          ),
    ];
  }
  return [
    for (final person in _likedPeople(ref))
      _Item(
        id: person.id,
        title: person.name,
        subtitle: [
          person.field.trim(),
          person.seeker.localityLabel.trim(),
        ].where((part) => part.isNotEmpty).join(' · '),
        photo: person.seeker.photoRef ?? '',
        fresh: matched.contains(person.id),
        unread: matched.contains(person.id),
        story: person.name.split(' ').first,
        onTap: () => context.push(RoutePaths.roommatePerson(person.id)),
      ),
    if (!flatmateMode)
      for (final home in _likedHomes(ref))
        _Item(
          id: home.id,
          title: home.title,
          subtitle: [
            if (watchListingFit(ref, home.id)?.score case final score?)
              '$score% match',
            '${home.locality}, ${home.city}',
            formatInr(home.rentInr),
          ].join(' · '),
          photo: _homePhoto(home),
          story: _short(home.locality),
          onTap: () => context.push('/listing/${home.id}'),
        ),
  ];
}

/// The ringed stories under the title: matches first (orange ring), then
/// everything else you liked (grey ring).
class _LikeStories extends ConsumerWidget {
  const _LikeStories();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = _likedItems(context, ref)
      ..sort((a, b) => (b.fresh ? 1 : 0) - (a.fresh ? 1 : 0));
    if (items.isEmpty) {
      return const SizedBox(height: 8);
    }
    return SizedBox(
      key: const Key('likes-stories'),
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
        children: [
          for (final item in items.take(12))
            HzStory(
              photo: item.photo,
              label: item.story.isEmpty ? item.title : item.story,
              fresh: item.fresh,
              onTap: item.onTap,
            ),
        ],
      ),
    );
  }
}

class _LikedPane extends ConsumerWidget {
  const _LikedPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (_graphLoading(ref)) {
      return const RowListSkeleton();
    }
    final items = _likedItems(context, ref);
    final graph = _liveGraph(ref);
    final role = ref.watch(currentRoleProvider);
    final asLister =
        graph != null &&
        (role == HomiziRole.host ||
            role == HomiziRole.broker ||
            pgOwnerActive(ref.watch(pgOwnerModeProvider)));
    final city = ref.watch(feedCityProvider);
    final peopleIds = graph != null
        ? {for (final person in graph.outgoingPeople(city)) person.id}
        : {for (final person in _likedPeople(ref)) person.id};
    final people = [
      for (final item in items)
        if (peopleIds.contains(item.id)) item,
    ];
    final homes = [
      for (final item in items)
        if (!peopleIds.contains(item.id)) item,
    ];
    return ListView(
      key: const Key('tenant-liked-list'),
      padding: const EdgeInsets.only(top: 6, bottom: 110),
      children: [
        if (items.isEmpty)
          const HzEmptyLine(
            'Nothing liked yet. Homes you swipe right and people you mark '
            'Interested show up here.',
          ),
        _Section(
          sectionKey: Key(
            asLister ? 'likes-section-seekers' : 'likes-section-roommates',
          ),
          title: asLister ? 'Tenants' : 'Roommates',
          items: people,
        ),
        if (!ref.watch(flatmateModeProvider))
          _Section(
            sectionKey: const Key('likes-section-flats'),
            title: 'Flats',
            items: homes,
          ),
      ],
    );
  }
}

/// A capital label over rows. Keeps its key even when empty, so the tabs
/// read the same for every role.
class _Section extends StatelessWidget {
  const _Section({
    required this.sectionKey,
    required this.title,
    required this.items,
  });

  final Key sectionKey;
  final String title;
  final List<_Item> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: sectionKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in items)
          HzPersonRow(
            rowKey: Key('like-row-${item.id}'),
            photo: item.photo,
            title: item.title,
            subtitle: item.subtitle,
            fresh: item.fresh,
            unread: item.unread,
            trailing: item.trailing,
            onTap: item.onTap,
          ),
      ],
    );
  }
}

/// Canvas Visits tab: each visit as a photo row, "Mon, 21 Dec · visit
/// booked", opening My visits.
class _VisitsPane extends ConsumerWidget {
  const _VisitsPane({required this.visits, super.key});

  final List<ActivityVisit> visits;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final discovery = ref.watch(discoveryProvider);
    return ListView(
      key: const Key('tenant-visits-list'),
      padding: const EdgeInsets.only(top: 6, bottom: 110),
      children: [
        if (visits.isEmpty)
          const HzEmptyLine(
            'No visits yet. Visits you book show up here.',
            art: 'visit_yes',
          ),
        for (final (index, visit) in visits.indexed)
          HzPersonRow(
            rowKey: Key('likes-visit-$index'),
            photo: switch (visit.listingId) {
              final id? when discovery.byId(id) != null => _homePhoto(
                discovery.byId(id)!,
              ),
              _ => '',
            },
            title: visit.listingTitle ?? homiziText(context, 'Home visit'),
            subtitle: [
              _visitDay(visit),
              homiziText(context, _visitState(visit.status)),
            ].where((part) => part.isNotEmpty).join(' · '),
            onTap: () => context.push(RoutePaths.tenantVisits),
          ),
      ],
    );
  }
}

/// "Mon, 21 Dec" from the visit's day.
String _visitDay(ActivityVisit visit) {
  final day = DateTime.tryParse(visit.dayIso);
  if (day == null) {
    return '';
  }
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${weekdays[day.weekday - 1]}, ${day.day} ${months[day.month - 1]}';
}

String _visitState(String status) => switch (status) {
  'accepted' || 'agreed' || 'confirmed' => 'visit booked',
  'completed' => 'visit done',
  'cancelled' => 'visit cancelled',
  'declined' => 'visit declined',
  _ => 'visit asked',
};
