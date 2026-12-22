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
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/chat/request_visit_action.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/likes/liked_you.dart';
import 'package:homizi/features/likes/seen_match_banner.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/matches/mutual_matches.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/roles/flatmate_mode.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

enum TenantLikeSegment { liked, likedYou, matches }

/// Likes, rebuilt from the canvas: a row of ringed stories, three tabs with
/// an orange line (Liked, Liked you, Matches) and photo rows. All data is the
/// live likes graph from Supabase.
class TenantLikesScreen extends ConsumerStatefulWidget {
  const TenantLikesScreen({super.key});

  @override
  ConsumerState<TenantLikesScreen> createState() => _TenantLikesScreenState();
}

class _TenantLikesScreenState extends ConsumerState<TenantLikesScreen> {
  var _segment = TenantLikeSegment.liked;

  /// Match ids painted in the banner on this visit. Cleared once the person
  /// taps the banner or opens Matches, and saved when Likes is closed.
  List<String> _bannerIds = const [];
  String _bannerUserId = '';

  @override
  void dispose() {
    final userId = _bannerUserId;
    final ids = _bannerIds;
    if (userId.isNotEmpty && ids.isNotEmpty) {
      SeenMatchBannerStore.remember(userId, ids);
      unawaited(SeenMatchBannerStore.persist(userId));
    }
    super.dispose();
  }

  void _dismissMutualBanner(Iterable<String> matchIds) {
    _bannerIds = const [];
    ref.read(seenMatchBannerProvider.notifier).mark(matchIds);
  }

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
    ref.watch(seenMatchBannerProvider);
    final userId =
        ref.watch(sessionProvider.select((session) => session.userId)) ?? '';
    if (userId != _bannerUserId) {
      // The screen can stay mounted across an account change. Save the
      // banner the previous person already saw, under their own id.
      if (_bannerUserId.isNotEmpty && _bannerIds.isNotEmpty) {
        SeenMatchBannerStore.remember(_bannerUserId, _bannerIds);
        unawaited(SeenMatchBannerStore.persist(_bannerUserId));
      }
      _bannerIds = const [];
      _bannerUserId = userId;
    }
    final seen = SeenMatchBannerStore.peek(userId);
    final ready = userId.isEmpty || seen != null;
    final matchIds = _mutualMatchIds(ref);
    final seenIds = seen ?? const <String>{};
    final unseen = !ready
        ? const <String>[]
        : [
            for (final id in matchIds)
              if (!seenIds.contains(id)) id,
          ];
    if (_segment != TenantLikeSegment.liked) {
      _bannerIds = const [];
    } else if (!_graphLoading(ref) && ready) {
      _bannerIds = List<String>.of(unseen);
    }
    final liked = _likedCount(ref);
    final matched = _matchCount(ref);
    final likedYou = ref.watch(likedYouAllProvider).asData?.value.length ?? 0;
    void select(TenantLikeSegment next) {
      if (next == TenantLikeSegment.matches &&
          _segment != TenantLikeSegment.matches) {
        _dismissMutualBanner(matchIds);
      }
      setState(() => _segment = next);
    }

    return MinTouchScope(
      child: Scaffold(
        key: const Key('tenant-likes-screen'),
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: HomiziFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
                  child: Row(
                    children: [
                      if (_showBack(context)) ...[
                        HzBackButton(onPressed: () => handoffLeave(context)),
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
                        onPressed: () => context.push(RoutePaths.deepSearch),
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
                  onSelected: (index) =>
                      select(TenantLikeSegment.values[index]),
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
                      key: const Key('likes-tab-matches'),
                      icon: Icons.auto_awesome_outlined,
                      label: 'Matches · $matched',
                    ),
                  ],
                ),
                Expanded(
                  // No cross-fade: a dismissed banner must leave at once.
                  child: KeyedSubtree(
                    child: switch (_segment) {
                      TenantLikeSegment.liked => _LikedPane(
                        key: const ValueKey('liked'),
                        unseenMatchIds: unseen,
                        onOpenMatches: () {
                          _dismissMutualBanner(unseen);
                          setState(() => _segment = TenantLikeSegment.matches);
                        },
                      ),
                      TenantLikeSegment.likedYou => ListView(
                        key: const Key('tenant-liked-you-list'),
                        padding: const EdgeInsets.only(top: 6, bottom: 110),
                        children: const [LikedYouPane(embedded: true)],
                      ),
                      TenantLikeSegment.matches => const _MatchesPane(
                        key: ValueKey('matches'),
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

int _matchCount(WidgetRef ref) {
  return _mutualMatchIds(ref).length;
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
              if (watchListingFit(ref, home.id)?.score case final score?)
                '$score% match'
              else
                home.place,
              if (home.rentInr != null) formatInr(home.rentInr!),
              ?_likedDay(context, graph, home.id),
            ].where((part) => part.isNotEmpty).join(' · '),
            photo: ref.watch(discoveryProvider).byId(home.id) == null
                ? ''
                : _homePhoto(ref.watch(discoveryProvider).byId(home.id)!),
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
  const _LikedPane({
    required this.onOpenMatches,
    required this.unseenMatchIds,
    super.key,
  });

  final VoidCallback onOpenMatches;
  final List<String> unseenMatchIds;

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
        if (unseenMatchIds.isNotEmpty)
          _MatchBackBanner(count: unseenMatchIds.length, onTap: onOpenMatches),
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
        if (items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: HzSectionLabel('$title · ${items.length}'),
          ),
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

class _MatchesPane extends ConsumerWidget {
  const _MatchesPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (_graphLoading(ref)) {
      return const RowListSkeleton();
    }
    final graph = _liveGraph(ref);
    final people = <_Item>[];
    final homes = <_Item>[];
    if (graph != null) {
      for (final pair in graph.activeMatches(ref.watch(feedCityProvider))) {
        void chat() => unawaited(
          openProfileChat(
            context,
            ref,
            otherUserId: pair.otherUserId,
            name: pair.name,
            avatarUrl: pair.photoRef,
            listingId: pair.roommateMatch ? null : pair.home?.id,
            listingTitle: pair.roommateMatch ? null : pair.home?.title,
            profilePath: pair.roommateMatch
                ? RoutePaths.roommatePerson(pair.otherUserId)
                : null,
          ),
        );
        final owner =
            pair.home != null && pair.home!.hostUserId == pair.otherUserId;
        final item = _Item(
          id: pair.otherUserId,
          title: pair.name,
          subtitle: pair.roommateMatch
              ? homiziText(context, 'You both said yes. Say hi')
              : (pair.home?.title ?? pair.city),
          photo: pair.photoRef ?? '',
          fresh: true,
          onTap: chat,
          trailing: !pair.roommateMatch && owner
              ? HzPillButton(
                  key: Key('request-visit-${pair.otherUserId}'),
                  label: 'Visit',
                  icon: Icons.calendar_today_rounded,
                  onPressed: () => unawaited(
                    requestVisitFromMatch(
                      context,
                      ref,
                      matchId: pair.id,
                      name: pair.name,
                      title: pair.home?.title,
                      otherUserId: pair.otherUserId,
                      avatar: pair.photoRef,
                    ),
                  ),
                )
              : null,
        );
        (pair.roommateMatch ? people : homes).add(item);
      }
    } else {
      for (final person in _matchedPeople(ref)) {
        people.add(
          _Item(
            id: person.id,
            title: person.name,
            subtitle: homiziText(context, 'You both said yes. Say hi'),
            photo: person.seeker.photoRef ?? '',
            fresh: true,
            onTap: () => unawaited(
              openProfileChat(
                context,
                ref,
                otherUserId: person.id,
                name: person.name,
                avatarUrl: person.seeker.photoRef,
                profilePath: RoutePaths.roommatePerson(person.id),
              ),
            ),
          ),
        );
      }
      for (final match in _realMatches(ref)) {
        homes.add(
          _Item(
            id: match.matchId,
            title: match.otherDisplayName,
            subtitle: match.listingTitle ?? homiziText(context, 'Mutual match'),
            photo: match.avatarUrl ?? '',
            fresh: true,
            onTap: () => unawaited(
              openProfileChat(
                context,
                ref,
                otherUserId: match.otherUserId,
                name: match.otherDisplayName,
                avatarUrl: match.avatarUrl,
                listingId: match.listingId,
                listingTitle: match.listingTitle,
              ),
            ),
          ),
        );
      }
    }
    return ListView(
      key: const Key('tenant-match-list'),
      padding: const EdgeInsets.only(top: 6, bottom: 110),
      children: [
        if (people.isEmpty && homes.isEmpty)
          const HzEmptyLine(
            'No matches yet. A match appears when you both say yes.',
            art: 'scene_chat',
          ),
        _Section(
          sectionKey: const Key('match-section-roommates'),
          title: 'Roommates',
          items: people,
        ),
        if (!ref.watch(flatmateModeProvider))
          _Section(
            sectionKey: const Key('match-section-flats'),
            title: 'Flats',
            items: homes,
          ),
      ],
    );
  }
}

class _MatchBackBanner extends StatelessWidget {
  const _MatchBackBanner({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: GestureDetector(
        key: const Key('likes-match-banner'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: Hz.wash,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const HzArt('scene_chat', size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  homiziText(
                    context,
                    '$count of them liked you back. Start chatting.',
                  ),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: Hz.ink,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Hz.accent),
            ],
          ),
        ),
      ),
    );
  }
}
