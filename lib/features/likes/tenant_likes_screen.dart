import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/compartment_bar.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/split_section.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/chat/request_visit_action.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/features/likes/liked_you.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/matches/mutual_matches.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/roles/flatmate_mode.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

enum TenantLikeSegment { likedYou, liked, matches }

/// Tenant tab that replaces Chat: likes, mutual matches, and the inbox.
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
    final matched = _matchCount(ref);
    final likedYou = ref.watch(likedYouAllProvider).asData?.value.length ?? 0;
    return MinTouchScope(
      child: HandoffScaffold(
        scaffoldKey: const Key('tenant-likes-screen'),
        bar: HandoffBar(
          title: homiziText(context, 'Likes'),
          titleSize: 28,
          leading: _showBack(context)
              ? const HomiziBackButton()
              : const SizedBox(width: 4),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: CompartmentBar(
                key: const Key('tenant-likes-segments'),
                // Chats lives in the footer, so the top bar keeps Liked,
                // Matches and Liked you.
                selected: switch (_segment) {
                  TenantLikeSegment.liked => 0,
                  TenantLikeSegment.matches => 1,
                  TenantLikeSegment.likedYou => 2,
                },
                onSelected: (index) {
                  setState(() {
                    _segment = switch (index) {
                      1 => TenantLikeSegment.matches,
                      2 => TenantLikeSegment.likedYou,
                      _ => TenantLikeSegment.liked,
                    };
                  });
                },
                items: [
                  CompartmentSpec(
                    tileKey: const Key('likes-tab-liked'),
                    icon: Icons.favorite_border,
                    label: 'Liked',
                    count: liked,
                  ),
                  CompartmentSpec(
                    tileKey: const Key('likes-tab-matches'),
                    icon: Icons.auto_awesome,
                    label: 'Matches',
                    count: matched,
                  ),
                  CompartmentSpec(
                    tileKey: const Key('likes-tab-liked-you'),
                    icon: Icons.favorite,
                    label: 'Liked you',
                    count: likedYou,
                  ),
                ],
              ),
            ),
            Expanded(
              child: switch (_segment) {
                TenantLikeSegment.liked => _LikedPane(
                  onOpenMatches: () =>
                      setState(() => _segment = TenantLikeSegment.matches),
                ),
                TenantLikeSegment.matches => const _MatchesPane(),
                TenantLikeSegment.likedYou => const LikedYouPane(),
              },
            ),
          ],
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
  final graph = _liveGraph(ref);
  if (graph != null) {
    return graph.activeMatches(ref.watch(feedCityProvider)).length;
  }
  return _realMatches(ref).length + _matchedPeople(ref).length;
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

class _LikedPane extends ConsumerWidget {
  const _LikedPane({required this.onOpenMatches});

  final VoidCallback onOpenMatches;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (_graphLoading(ref)) {
      return const RowListSkeleton();
    }
    final graph = _liveGraph(ref);
    if (graph != null) {
      return _LiveLikedPane(
        graph: graph,
        city: ref.watch(feedCityProvider),
        onOpenMatches: onOpenMatches,
      );
    }
    final homes = _likedHomes(ref);
    final people = _likedPeople(ref);
    final matched = _matchCount(ref);
    var popped = false;
    Widget card(Widget child) {
      if (popped) {
        return child;
      }
      popped = true;
      return HandoffPop(child: child);
    }

    return ListView(
      key: const Key('tenant-liked-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (matched > 0) ...[
          GestureDetector(
            onTap: onOpenMatches,
            child: HandoffBanner(
              text: homiziText(
                context,
                '$matched of them liked you back. Start chatting.',
              ),
              tone: HandoffTone.caution,
              icon: Icons.favorite_border,
            ),
          ),
          const SizedBox(height: 12),
        ],
        SplitSection(
          sectionKey: const Key('likes-section-roommates'),
          icon: Icons.groups_outlined,
          title: 'Roommates',
          count: people.length,
          tint: HomiziColors.field,
          accent: HomiziColors.homiziPurple,
          emptyLine:
              'No roommate likes yet. People you mark Interested show up here.',
          children: [
            if (people.isNotEmpty)
              _PhotoGrid(
                children: [
                  for (final person in people)
                    card(
                      HandoffPhotoCard(
                        title: person.name,
                        subtitle: [
                          person.field.trim(),
                          person.seeker.localityLabel.trim(),
                        ].where((part) => part.isNotEmpty).join(' · '),
                        image:
                            _fillPhoto(person.seeker.photoRef) ??
                            _initialTile(person.name),
                        badge: FlatmateFitBadge(userId: person.id),
                        onTap: () =>
                            context.push(RoutePaths.roommatePerson(person.id)),
                      ),
                    ),
                ],
              ),
          ],
        ),
        SplitSection(
          sectionKey: const Key('likes-section-flats'),
          icon: Icons.apartment_outlined,
          title: 'Flats',
          count: homes.length,
          tint: HomiziColors.accentWash,
          accent: HomiziColors.logoOrange,
          emptyLine: 'No flat likes yet. Homes you swipe right show up here.',
          children: [
            if (homes.isNotEmpty)
              _PhotoGrid(
                children: [
                  for (final home in homes)
                    card(
                      HandoffPhotoCard(
                        title: home.title,
                        subtitle:
                            '${home.locality}, ${home.city} · ${formatInr(home.rentInr)}',
                        image: _fillPhoto(
                          home.photoAssets.isEmpty
                              ? home.hostAvatarUrl
                              : home.photoAssets.first,
                        ),
                        badge: ListingFitBadge(listingId: home.id),
                        onTap: () => context.push('/listing/${home.id}'),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _MatchesPane extends ConsumerWidget {
  const _MatchesPane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (_graphLoading(ref)) {
      return const RowListSkeleton();
    }
    final graph = _liveGraph(ref);
    if (graph != null) {
      return _LiveMatchesPane(graph: graph, city: ref.watch(feedCityProvider));
    }
    final homes = _realMatches(ref);
    final people = _matchedPeople(ref);
    var popped = false;
    Widget card(Widget child) {
      if (popped) {
        return child;
      }
      popped = true;
      return HandoffPop(child: child);
    }

    return ListView(
      key: const Key('tenant-match-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        SplitSection(
          sectionKey: const Key('match-section-roommates'),
          icon: Icons.groups_outlined,
          title: 'Roommates',
          count: people.length,
          tint: HomiziColors.field,
          accent: HomiziColors.homiziPurple,
          emptyLine:
              'No roommate matches yet. A match appears when you are both interested.',
          children: [
            if (people.isNotEmpty)
              _PhotoGrid(
                children: [
                  for (final person in people)
                    card(
                      HandoffPhotoCard(
                        title: person.name,
                        subtitle: [
                          person.field.trim(),
                          person.seeker.localityLabel.trim(),
                        ].where((part) => part.isNotEmpty).join(' · '),
                        image:
                            _fillPhoto(person.seeker.photoRef) ??
                            _initialTile(person.name),
                        badge: FlatmateFitBadge(userId: person.id),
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
                    ),
                ],
              ),
          ],
        ),
        SplitSection(
          sectionKey: const Key('match-section-flats'),
          icon: Icons.apartment_outlined,
          title: 'Flats',
          count: homes.length,
          tint: HomiziColors.accentWash,
          accent: HomiziColors.logoOrange,
          emptyLine:
              'No flat matches yet. A match appears when you and the host are both interested.',
          children: [
            if (homes.isNotEmpty)
              _PhotoGrid(
                children: [
                  for (final match in homes)
                    card(
                      HandoffPhotoCard(
                        title: match.otherDisplayName,
                        subtitle: match.listingTitle ?? 'Mutual match',
                        image:
                            _fillPhoto(match.avatarUrl) ??
                            _initialTile(match.otherDisplayName),
                        badge: match.listingId == null
                            ? FlatmateFitBadge(userId: match.otherUserId)
                            : ListingFitBadge(listingId: match.listingId!),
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
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _LiveLikedPane extends ConsumerWidget {
  const _LiveLikedPane({
    required this.graph,
    required this.city,
    required this.onOpenMatches,
  });

  final SocialSnapshot graph;
  final String city;
  final VoidCallback onOpenMatches;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = graph.outgoingPeople(city);
    final incoming = graph.incomingPeople(city);
    final homes = graph.outgoingHomes(city);
    final matched = graph.activeMatches(city).length;
    // A home owner, PG owner or broker likes tenants, not flatmates.
    final role = ref.watch(currentRoleProvider);
    final flatmateMode = ref.watch(flatmateModeProvider);
    final asLister =
        role == HomiziRole.host ||
        role == HomiziRole.broker ||
        pgOwnerActive(ref.watch(pgOwnerModeProvider));
    return ListView(
      key: const Key('tenant-liked-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (matched > 0) ...[
          GestureDetector(
            onTap: onOpenMatches,
            child: HandoffBanner(
              text: homiziText(
                context,
                '$matched of them liked you back. Start chatting.',
              ),
              tone: HandoffTone.caution,
              icon: Icons.favorite_border,
            ),
          ),
          const SizedBox(height: 12),
        ],
        SplitSection(
          sectionKey: const Key('likes-section-incoming'),
          icon: Icons.favorite_border,
          title: 'Liked you',
          count: incoming.length,
          tint: HomiziColors.accentWash,
          accent: HomiziColors.logoOrange,
          emptyLine: 'No one in your city has liked you yet.',
          children: [
            if (incoming.isNotEmpty)
              _PhotoGrid(
                children: [
                  for (final person in incoming)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        HandoffPhotoCard(
                          title: person.name,
                          subtitle: person.city,
                          image:
                              _fillPhoto(person.photoRef) ??
                              _initialTile(person.name),
                          onTap: () => context.push(
                            RoutePaths.roommatePerson(person.id),
                          ),
                        ),
                        // Already a match: open the chat instead of a like.
                        if (graph.activeMatchIds.containsKey(person.id))
                          TextButton(
                            key: Key('message-${person.id}'),
                            onPressed: () => openProfileChat(
                              context,
                              ref,
                              otherUserId: person.id,
                              name: person.name,
                              avatarUrl: person.photoRef,
                            ),
                            child: Text(homiziText(context, 'Message')),
                          )
                        else
                          TextButton(
                            key: Key('like-back-${person.id}'),
                            onPressed: () async {
                              final error = await ref
                                  .read(socialGraphProvider.notifier)
                                  .likePerson(person.id);
                              if (!context.mounted) {
                                return;
                              }
                              if (error != null) {
                                ScaffoldMessenger.of(
                                  context,
                                ).showSnackBar(SnackBar(content: Text(error)));
                                return;
                              }
                              await openProfileChat(
                                context,
                                ref,
                                otherUserId: person.id,
                                name: person.name,
                              );
                            },
                            child: Text(homiziText(context, 'Like back')),
                          ),
                      ],
                    ),
                ],
              ),
          ],
        ),
        SplitSection(
          sectionKey: Key(
            asLister ? 'likes-section-seekers' : 'likes-section-roommates',
          ),
          icon: asLister ? Icons.person_search_outlined : Icons.groups_outlined,
          title: asLister ? 'Tenants' : 'Roommates',
          count: people.length,
          tint: HomiziColors.field,
          accent: HomiziColors.homiziPurple,
          emptyLine: asLister
              ? 'No tenant likes yet. Tenants you like show up here.'
              : 'No roommate likes yet. People you mark Interested show up here.',
          children: [
            if (people.isNotEmpty)
              _PhotoGrid(
                children: [
                  for (final person in people)
                    HandoffPhotoCard(
                      title: person.name,
                      subtitle: person.city,
                      image:
                          _fillPhoto(person.photoRef) ??
                          _initialTile(person.name),
                      onTap: () =>
                          context.push(RoutePaths.roommatePerson(person.id)),
                    ),
                ],
              ),
          ],
        ),
        if (!flatmateMode)
          SplitSection(
            sectionKey: const Key('likes-section-flats'),
            icon: Icons.apartment_outlined,
            title: 'Flats',
            count: homes.length,
            tint: HomiziColors.accentWash,
            accent: HomiziColors.logoOrange,
            emptyLine: 'No flat likes yet. Homes you swipe right show up here.',
            children: [
              if (homes.isNotEmpty)
                _PhotoGrid(
                  children: [
                    for (final home in homes)
                      HandoffPhotoCard(
                        title: home.title,
                        subtitle: [
                          home.place,
                          if (home.rentInr != null) formatInr(home.rentInr!),
                        ].where((part) => part.isNotEmpty).join(' · '),
                        onTap: () => context.push(RoutePaths.listing(home.id)),
                      ),
                  ],
                ),
            ],
          ),
      ],
    );
  }
}

class _LiveMatchesPane extends ConsumerWidget {
  const _LiveMatchesPane({required this.graph, required this.city});

  final SocialSnapshot graph;
  final String city;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pairs = graph.activeMatches(city);
    final people = [
      for (final pair in pairs)
        if (pair.roommateMatch) pair,
    ];
    final homes = [
      for (final pair in pairs)
        if (!pair.roommateMatch) pair,
    ];
    return ListView(
      key: const Key('tenant-match-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        SplitSection(
          sectionKey: const Key('match-section-roommates'),
          icon: Icons.groups_outlined,
          title: 'Roommates',
          count: people.length,
          tint: HomiziColors.field,
          accent: HomiziColors.homiziPurple,
          emptyLine:
              'No roommate matches yet. A match appears when you are both interested.',
          children: [
            if (people.isNotEmpty)
              _PhotoGrid(
                children: [
                  for (final pair in people)
                    HandoffPhotoCard(
                      title: pair.name,
                      subtitle: pair.city,
                      image:
                          _fillPhoto(pair.photoRef) ?? _initialTile(pair.name),
                      onTap: () => unawaited(
                        openProfileChat(
                          context,
                          ref,
                          otherUserId: pair.otherUserId,
                          name: pair.name,
                          avatarUrl: pair.photoRef,
                          profilePath: RoutePaths.roommatePerson(
                            pair.otherUserId,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
        if (!ref.watch(flatmateModeProvider))
          SplitSection(
            sectionKey: const Key('match-section-flats'),
            icon: Icons.apartment_outlined,
            title: 'Flats',
            count: homes.length,
            tint: HomiziColors.accentWash,
            accent: HomiziColors.logoOrange,
            emptyLine:
                'No flat matches yet. A match appears when you and the host are both interested.',
            children: [
              if (homes.isNotEmpty)
                _PhotoGrid(
                  children: [
                    for (final pair in homes)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          HandoffPhotoCard(
                            title: pair.name,
                            subtitle: pair.home?.title ?? pair.city,
                            image:
                                _fillPhoto(pair.photoRef) ??
                                _initialTile(pair.name),
                            onTap: () => unawaited(
                              openProfileChat(
                                context,
                                ref,
                                otherUserId: pair.otherUserId,
                                name: pair.name,
                                avatarUrl: pair.photoRef,
                                listingId: pair.home?.id,
                                listingTitle: pair.home?.title,
                              ),
                            ),
                          ),
                          // Only when this person owns the home you liked.
                          if (pair.home != null &&
                              pair.home!.hostUserId == pair.otherUserId)
                            TextButton(
                              key: Key('request-visit-${pair.otherUserId}'),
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
                              child: Text(
                                homiziText(context, 'Request a visit'),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
            ],
          ),
      ],
    );
  }
}

class _PhotoGrid extends StatelessWidget {
  const _PhotoGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      children: [
        for (var i = 0; i < children.length; i += 2)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: children[i]),
                const SizedBox(width: 10),
                Expanded(
                  child: i + 1 < children.length
                      ? children[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A person with no photo: their initial on a brand surface, never a stock face.
Widget _initialTile(String name) {
  final trimmed = name.trim();
  return ColoredBox(
    color: HomiziColors.accentWash,
    child: Center(
      child: Text(
        trimmed.isEmpty ? '?' : trimmed.substring(0, 1).toUpperCase(),
        style: const TextStyle(
          color: HomiziColors.accent,
          fontSize: 38,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

Widget? _fillPhoto(String? ref) {
  final value = ref?.trim() ?? '';
  if (value.isEmpty) {
    return null;
  }
  final Image image;
  if (value.startsWith('http')) {
    image = Image.network(
      value,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
    );
  } else if (value.startsWith('assets/')) {
    image = Image.asset(
      value,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
    );
  } else {
    return null;
  }
  return SizedBox.expand(child: image);
}
