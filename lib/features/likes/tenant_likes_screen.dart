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
import 'package:homizi/features/chat/chat_inbox_screen.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/chat/thread_providers.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/discovery/listing_match_providers.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/matches/mutual_matches.dart';
import 'package:homizi/features/matching/match_ai.dart';
import 'package:homizi/features/matching/match_ai_facts.dart';
import 'package:homizi/features/matching/match_ai_store.dart';
import 'package:homizi/features/matching/match_ai_widgets.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart';

enum TenantLikeSegment { liked, matches, chats }

final _chatCountProvider = FutureProvider<int>((ref) async {
  final rows = await ref.watch(threadGatewayProvider).listConversations();
  return [
    for (final row in rows)
      if (isUuid(row.matchId) ||
          (row.matchId.startsWith('direct:') && isUuid(row.otherUserId ?? '')))
        row,
  ].length;
});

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
      if (ref.read(finderProvider).people.isEmpty) {
        unawaited(ref.read(finderProvider.notifier).load());
      }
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
    final chats = ref.watch(_chatCountProvider).value ?? 0;
    return MinTouchScope(
      child: HandoffScaffold(
        scaffoldKey: const Key('tenant-likes-screen'),
        bar: HandoffBar(
          title: homiziText(context, 'Things you liked'),
          titleSize: 20,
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
                selected: switch (_segment) {
                  TenantLikeSegment.liked => 0,
                  TenantLikeSegment.chats => 1,
                  TenantLikeSegment.matches => 2,
                },
                onSelected: (index) {
                  setState(() {
                    _segment = switch (index) {
                      1 => TenantLikeSegment.chats,
                      2 => TenantLikeSegment.matches,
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
                    tileKey: const Key('likes-tab-chats'),
                    icon: Icons.chat_bubble_outline,
                    label: 'Chats',
                    count: chats,
                  ),
                  CompartmentSpec(
                    tileKey: const Key('likes-tab-matches'),
                    icon: Icons.auto_awesome,
                    label: 'Matches',
                    count: matched,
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
                TenantLikeSegment.chats => const ChatInboxScreen(
                  embedded: true,
                ),
                TenantLikeSegment.matches => const _MatchesPane(),
              },
            ),
          ],
        ),
      ),
    );
  }
}

SocialSnapshot? _liveGraph(WidgetRef ref) {
  final graph = ref.watch(socialGraphProvider).asData?.value;
  if (graph == null || !graph.live) {
    return null;
  }
  return graph;
}

int _likedCount(WidgetRef ref) {
  final graph = _liveGraph(ref);
  if (graph != null) {
    final city = ref.watch(feedCityProvider);
    return graph.outgoingPeople(city).length +
        graph.outgoingHomes(city).length +
        graph.incomingPeople(city).length;
  }
  return _likedHomes(ref).length + _likedPeople(ref).length;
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
  final scoreOf = ref.watch(signedInProvider)
      ? ref.watch(listingScorerProvider)
      : null;
  return orderListingsByCity(
    homes,
    ref.watch(feedCityProvider),
    matchScores: {
      if (scoreOf != null)
        for (final home in homes) home.id: scoreOf(home).score,
    },
    tieBreaks: listingTieMap(ref.watch(matchAiProfileProvider), homes),
  );
}

List<FinderPerson> _likedPeople(WidgetRef ref) {
  final finder = ref.watch(finderProvider);
  if (finder.sample) {
    return const [];
  }
  final city = ref.watch(feedCityProvider);
  final people = [
    for (final person in finder.people)
      if (isUuid(person.id) &&
          finder.interested.contains(person.id) &&
          _sameCity(person.traits.city, city))
        person,
  ];
  final profile = ref.watch(matchAiProfileProvider);
  people.sort((a, b) {
    return compareScoreThenAi(
      scoreA: a.seeker.score,
      scoreB: b.seeker.score,
      tieA: personTie(profile, a),
      tieB: personTie(profile, b),
      fallback: () => a.name.compareTo(b.name),
    );
  });
  return people;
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
    final signedIn = ref.watch(signedInProvider);
    final scoreOf = signedIn ? ref.watch(listingScorerProvider) : null;
    final finder = ref.watch(finderProvider);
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
        const MatchAiPromptStrip(),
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
          tint: HomiziColors.homiziLavender,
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
                        subtitle:
                            '${person.field} · ${person.seeker.localityLabel}',
                        image: _fillPhoto(person.seeker.photoRef),
                        badge: _fitPill(_personMatchLabel(person, finder)),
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
                        badge: _fitPill(_homeFit(home, scoreOf)),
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
    final graph = _liveGraph(ref);
    if (graph != null) {
      return _LiveMatchesPane(graph: graph, city: ref.watch(feedCityProvider));
    }
    final discovery = ref.watch(discoveryProvider);
    final finder = ref.watch(finderProvider);
    final homes = _realMatches(ref);
    final people = _matchedPeople(ref);
    final signedIn = ref.watch(signedInProvider);
    final scoreOf = signedIn ? ref.watch(listingScorerProvider) : null;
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
          tint: HomiziColors.homiziLavender,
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
                        subtitle:
                            '${person.field} · ${person.seeker.localityLabel}',
                        image: _fillPhoto(person.seeker.photoRef),
                        badge: _fitPill(_personMatchLabel(person, finder)),
                        onTap: () => unawaited(
                          openProfileChat(
                            context,
                            ref,
                            otherUserId: person.id,
                            name: person.name,
                            avatarUrl: person.seeker.photoRef,
                            listingTitle: person.field,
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
                        image: _fillPhoto(match.avatarUrl),
                        badge: _fitPill(
                          _homeMatchLabel(match, discovery, scoreOf),
                        ),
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

class _LiveLikedPane extends StatelessWidget {
  const _LiveLikedPane({
    required this.graph,
    required this.city,
    required this.onOpenMatches,
  });

  final SocialSnapshot graph;
  final String city;
  final VoidCallback onOpenMatches;

  @override
  Widget build(BuildContext context) {
    final people = graph.outgoingPeople(city);
    final incoming = graph.incomingPeople(city);
    final homes = graph.outgoingHomes(city);
    final matched = graph.activeMatches(city).length;
    return ListView(
      key: const Key('tenant-liked-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        const MatchAiPromptStrip(),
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
                    HandoffPhotoCard(
                      title: person.name,
                      subtitle: person.city,
                      image: _fillPhoto(person.photoRef),
                      onTap: () =>
                          context.push(RoutePaths.roommatePerson(person.id)),
                    ),
                ],
              ),
          ],
        ),
        SplitSection(
          sectionKey: const Key('likes-section-roommates'),
          icon: Icons.groups_outlined,
          title: 'Roommates',
          count: people.length,
          tint: HomiziColors.homiziLavender,
          accent: HomiziColors.homiziPurple,
          emptyLine:
              'No roommate likes yet. People you mark Interested show up here.',
          children: [
            if (people.isNotEmpty)
              _PhotoGrid(
                children: [
                  for (final person in people)
                    HandoffPhotoCard(
                      title: person.name,
                      subtitle: person.city,
                      image: _fillPhoto(person.photoRef),
                      onTap: () =>
                          context.push(RoutePaths.roommatePerson(person.id)),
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
        if (pair.home == null) pair,
    ];
    final homes = [
      for (final pair in pairs)
        if (pair.home != null) pair,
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
          tint: HomiziColors.homiziLavender,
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
                      image: _fillPhoto(pair.photoRef),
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
                    HandoffPhotoCard(
                      title: pair.name,
                      subtitle: pair.home?.title ?? pair.city,
                      image: _fillPhoto(pair.photoRef),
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

Widget? _fitPill(String? label) {
  final text = label?.trim() ?? '';
  if (text.isEmpty) {
    return null;
  }
  final shown = text.contains('Fit') ? text : '$text Fit';
  return HandoffPill(label: shown, tone: HandoffTone.caution);
}

String? _homeFit(Listing home, ListingMatch Function(Listing)? scoreOf) {
  if (scoreOf == null) {
    return null;
  }
  final scored = scoreOf(home);
  if (!scored.showBadge || scored.score <= 0) {
    return null;
  }
  return '${scored.score}%';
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

String? _homeMatchLabel(
  MatchSummary match,
  DiscoveryState discovery,
  ListingMatch Function(Listing)? scoreOf,
) {
  if (scoreOf == null) {
    return null;
  }
  final id = match.listingId;
  if (id == null) {
    return null;
  }
  final listing = discovery.byId(id);
  if (listing == null) {
    return null;
  }
  final scored = scoreOf(listing);
  if (!scored.showBadge || scored.score <= 0) {
    return null;
  }
  return '${scored.score}%';
}

String? _personMatchLabel(FinderPerson person, FinderSnapshot finder) {
  final percent = scoreFinderPerson(
    finder.requirements,
    person,
    ask: finder.ask,
    saved: finder.requirementsSaved,
  ).percent;
  if (percent == null) {
    return null;
  }
  return '$percent%';
}
