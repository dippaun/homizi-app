import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/layout/homizi_frame.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/chat/chat_fit.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/discovery/contact_gate_panel.dart';
import 'package:homizi/features/discovery/data/demo_catalog.dart';
import 'package:homizi/features/discovery/demo_discovery_gateway.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/discovery/feed_controller.dart';
import 'package:homizi/features/discovery/listing_match_providers.dart';
import 'package:homizi/features/discovery/match_breakdown_sheet.dart';
import 'package:homizi/features/discovery/own_contact_share.dart';
import 'package:homizi/features/fit/seeker_host_fit.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/matches/mutual_matches.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/features/trust/trust_badge_row.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart';
import 'package:homizi/ui/kit/homizi_animation.dart';
import 'package:homizi/ui/kit/homizi_refresh_indicator.dart';
import 'package:homizi/ui/kit/homizi_reveal.dart';

class MatchesScreen extends ConsumerWidget {
  const MatchesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final preview = ref.watch(viewPreviewProvider('matches'));
    final discovery = ref.watch(discoveryProvider);
    ref.watch(matchRealtimeProvider);
    final onDeviceOnly = !config.connectsToSupabase;
    final demoMode =
        !config.connectsToSupabase ||
        ref.watch(forceDemoModeProvider) ||
        config.demoSkipLogin;
    final flatmate =
        config.demoSkipLogin &&
        ref.watch(currentRoleProvider) == HomiziRole.roommate;
    final signedIn = ref.watch(signedInProvider);
    // The on-device scorer is only for demo homes. Signed-in live matches
    // show the server fit (flat_fit / flatmate_fit), the same as the chat.
    final scoreListing = signedIn && demoMode
        ? ref.watch(listingScorerProvider)
        : null;
    final roomieLiked = ref.watch(roomieProvider).interested;
    final matches = flatmate && discovery.matches.isEmpty && roomieLiked.isEmpty
        ? [
            for (final chat in demoFlatmateChats())
              MatchSummary(
                matchId: chat.matchId,
                otherUserId: chat.otherUserId,
                otherDisplayName: chat.otherDisplayName,
                contact: chat.contact,
                listingTitle: chat.listingTitle,
                ownShare: chat.ownShare,
                trust: chat.trust,
                avatarUrl: chat.avatarUrl,
                sample: true,
                matchedAt: DateTime.utc(2026, 11, 2),
              ),
          ]
        : _sameCityMatches(
            mutualMatchRows(
              discovery: discovery,
              demoMode: demoMode,
              roomieLikedIds: roomieLiked,
            ),
            ref.watch(socialGraphProvider).asData?.value,
            ref.watch(feedCityProvider),
          );
    final status = preview != ViewStatus.ready
        ? preview
        : discovery.loading && matches.isEmpty
        ? ViewStatus.loading
        : !demoMode && discovery.error != null && matches.isEmpty
        ? ViewStatus.error
        : matches.isEmpty
        ? ViewStatus.empty
        : ViewStatus.ready;

    final recent = DateTime.now().subtract(const Duration(days: 7));
    final fresh = [
      for (final match in matches)
        if (match.matchedAt != null && match.matchedAt!.isAfter(recent)) match,
    ];
    void chat(MatchSummary match) => unawaited(
      openProfileChat(
        context,
        ref,
        otherUserId: match.otherUserId,
        name: match.otherDisplayName,
        avatarUrl: match.avatarUrl,
        listingId: match.listingId,
        listingTitle: match.listingTitle,
      ),
    );
    final canPop = Navigator.of(context).canPop();
    return MinTouchScope(
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: HomiziFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
                  child: Row(
                    children: [
                      if (canPop) ...[
                        HzBackButton(onPressed: () => handoffLeave(context)),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              homiziText(
                                context,
                                flatmate ? 'Chats' : 'Your matches',
                              ),
                              style: Hz.display.copyWith(fontSize: 22),
                            ),
                            if (status == ViewStatus.ready)
                              Text(
                                homiziText(
                                  context,
                                  'A match is when both sides like each other',
                                ),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Hz.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: const Key('open-chat-inbox'),
                        tooltip: homiziText(context, 'Conversations'),
                        onPressed: () => context.push(RoutePaths.chats),
                        icon: const Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: Hz.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                if (ref.watch(showStatePreviewProvider))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: StatePreviewBar(
                      status: preview,
                      onChanged: ref
                          .read(viewPreviewProvider('matches').notifier)
                          .setStatus,
                    ),
                  ),
                Expanded(
                  child: status == ViewStatus.empty
                      ? ListView(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
                          children: [
                            HzEmptyPage(
                              art: 'home_flat',
                              badge: 'Matches update daily',
                              title: 'No matches',
                              italic: 'yet',
                              body:
                                  'Matches are homes and flatmates that fit '
                                  'your must-haves. Rank your priorities and '
                                  "we'll start matching you.",
                              steps: const [
                                (
                                  'step_rules',
                                  'Set priorities',
                                  'What matters',
                                ),
                                (
                                  'step_areas',
                                  'Pick areas',
                                  "Where you'd live",
                                ),
                                ('glass_2bhk', 'Get matched', 'Every day'),
                              ],
                              cta: 'Rank my priorities',
                              ctaKey: const Key('matches-empty-priorities'),
                              onCta: () => context.push(RoutePaths.priorities),
                              footnote:
                                  'Your match score comes from what you tell us',
                            ),
                          ],
                        )
                      : AsyncStateBody(
                          status: status,
                          loadingMessage: 'Checking mutual interest…',
                          emptyTitle: 'No mutual matches yet',
                          emptyAnimation: HomiziAnim.emptyMatches,
                          emptyMessage: '',
                          errorTitle: 'Matches did not load',
                          errorMessage:
                              discovery.error ??
                              'Retry to read matches from the server.',
                          onRetry: () {
                            ref
                                .read(viewPreviewProvider('matches').notifier)
                                .setStatus(ViewStatus.ready);
                            if (ref.read(discoveryProvider).error != null) {
                              unawaited(
                                ref.read(discoveryProvider.notifier).refresh(),
                              );
                            }
                          },
                          child: HomiziRefreshIndicator(
                            onRefresh: () =>
                                ref.read(discoveryProvider.notifier).refresh(),
                            child: _MatchesList(
                              matches: matches,
                              fresh: fresh,
                              listings: discovery.listings,
                              scoreListing: scoreListing,
                              demo: demoMode,
                              onDeviceOnly: onDeviceOnly,
                              onChat: chat,
                            ),
                          ),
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

bool _flatmateMatch(MatchSummary match) =>
    (match.listingId ?? '').trim().isEmpty;

/// The canvas list: a carousel of new matches, then every match under
/// All / Homes / Flatmates tabs.
class _MatchesList extends ConsumerStatefulWidget {
  const _MatchesList({
    required this.matches,
    required this.fresh,
    required this.listings,
    required this.scoreListing,
    required this.demo,
    required this.onDeviceOnly,
    required this.onChat,
  });

  final List<MatchSummary> matches;
  final List<MatchSummary> fresh;
  final List<Listing> listings;
  final ListingMatch Function(Listing)? scoreListing;

  /// Demo homes may fill a match's picture; never on a live account.
  final bool demo;
  final bool onDeviceOnly;
  final ValueChanged<MatchSummary> onChat;

  @override
  ConsumerState<_MatchesList> createState() => _MatchesListState();
}

class _MatchesListState extends ConsumerState<_MatchesList> {
  var _tab = 0;
  String? _open;

  @override
  Widget build(BuildContext context) {
    final all = widget.matches;
    final homes = [
      for (final match in all)
        if (!_flatmateMatch(match)) match,
    ];
    final mates = [
      for (final match in all)
        if (_flatmateMatch(match)) match,
    ];
    final shown = switch (_tab) {
      1 => homes,
      2 => mates,
      _ => all,
    };
    // The newest match opens by itself, so its contact panel is in view.
    final open = _open ?? (all.isEmpty ? null : all.first.matchId);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 110),
      children: [
        if (widget.fresh.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '${homiziText(context, 'New matches:')} '),
                      TextSpan(
                        text: homiziText(context, 'say hello first'),
                        style: Hz.serif.copyWith(fontSize: 19),
                      ),
                    ],
                  ),
                  style: Hz.display.copyWith(fontSize: 18),
                ),
              ),
              Text(
                '${widget.fresh.length} ${homiziText(context, 'new')}',
                style: const TextStyle(fontSize: 12.5, color: Hz.muted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 270,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: widget.fresh.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final match = widget.fresh[index];
                return _NewMatchCard(
                  match: match,
                  listing: _listingFor(
                    match,
                    widget.listings,
                    demo: widget.demo,
                  ),
                  onHello: () => widget.onChat(match),
                );
              },
            ),
          ),
          const SizedBox(height: 22),
        ],
        Text(
          homiziText(context, 'All matches'),
          style: Hz.display.copyWith(fontSize: 18),
        ),
        const SizedBox(height: 12),
        _Segments(
          labels: const ['All', 'Homes', 'Flatmates'],
          counts: [all.length, homes.length, mates.length],
          selected: _tab,
          onSelected: (value) => setState(() => _tab = value),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < shown.length; i++) ...[
          _MatchCard(
            match: shown[i],
            pop: i == 0,
            open: open == shown[i].matchId,
            onToggle: () => setState(
              () => _open = open == shown[i].matchId ? '' : shown[i].matchId,
            ),
            listing: _listingFor(shown[i], widget.listings, demo: widget.demo),
            scoreListing: widget.scoreListing,
            onDeviceOnly: widget.onDeviceOnly,
            onChat: () => widget.onChat(shown[i]),
          ),
          const SizedBox(height: 12),
        ],
        if (shown.isEmpty)
          HzEmptyLine(
            _tab == 1
                ? 'No home matches yet. Like homes that fit you.'
                : 'No flatmate matches yet. Mark people Interested.',
          ),
      ],
    );
  }
}

/// A white segmented bar with grey counts, as in the canvas.
class _Segments extends StatelessWidget {
  const _Segments({
    required this.labels,
    required this.counts,
    required this.selected,
    required this.onSelected,
  });

  final List<String> labels;
  final List<int> counts;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F3F0),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                key: Key('matches-tab-$i'),
                onTap: () => onSelected(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 38,
                  decoration: BoxDecoration(
                    color: i == selected ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: i == selected
                        ? const [
                            BoxShadow(
                              color: Color(0x14172033),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        homiziText(context, labels[i]),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: i == selected
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: i == selected ? Hz.ink : Hz.muted,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: i == selected
                              ? Hz.wash
                              : const Color(0xFFEAE6E1),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${counts[i]}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: i == selected ? Hz.accent : Hz.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The same server fit as this match's chat row and thread header.
int? _fitPercent(WidgetRef ref, MatchSummary match) {
  final fit = watchChatFit(
    ref,
    otherUserId: match.otherUserId,
    listingId: match.listingId,
  );
  if (fit == null || !fit.hasScore) {
    return null;
  }
  return fit.score;
}

String _photoFor(MatchSummary match, Listing? listing) {
  if (listing != null && listing.photoAssets.isNotEmpty) {
    return listing.photoAssets.first;
  }
  return match.avatarUrl ?? '';
}

/// A tall dark photo card in the "say hello first" carousel.
class _NewMatchCard extends ConsumerWidget {
  const _NewMatchCard({
    required this.match,
    required this.listing,
    required this.onHello,
  });

  final MatchSummary match;
  final Listing? listing;
  final VoidCallback onHello;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final percent = _fitPercent(ref, match);
    final mate = _flatmateMatch(match);
    final photo = _photoFor(match, listing);
    final line = [
      homiziText(context, mate ? 'Flatmate' : 'Owner'),
      if ((match.listingTitle ?? '').trim().isNotEmpty) match.listingTitle!,
    ].join(' · ');
    return Container(
      key: Key('new-match-${match.matchId}'),
      width: 170,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Hz.ink,
        boxShadow: const [
          BoxShadow(
            color: Color(0x26172033),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (photo.startsWith('http'))
            Image.network(
              photo,
              frameBuilder: homiziPhotoFade,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            )
          else if (photo.startsWith('assets/'))
            Image.asset(photo, fit: BoxFit.cover)
          else
            Center(
              child: HzArt(mate ? 'glass_flatmates' : 'glass_2bhk', size: 140),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x10172033), Color(0xE6172033)],
                stops: [0.25, 1],
              ),
            ),
          ),
          Positioned(
            left: 10,
            top: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Hz.orange,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    homiziText(context, 'New'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Hz.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (percent != null)
            Positioned(
              right: 8,
              top: 8,
              child: HomiziWaterScore(percent: percent, size: 44),
            ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, match.otherDisplayName),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Hz.display.copyWith(fontSize: 17, color: Colors.white),
                ),
                Text(
                  homiziText(context, line),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xD9FFFFFF),
                  ),
                ),
                const SizedBox(height: 10),
                Material(
                  color: Hz.accent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    key: Key('say-hello-${match.matchId}'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: onHello,
                    child: SizedBox(
                      height: 38,
                      child: Row(
                        children: [
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              homiziText(context, 'Say hello'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 17,
                          ),
                          const SizedBox(width: 10),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchCard extends ConsumerWidget {
  const _MatchCard({
    required this.match,
    required this.pop,
    required this.open,
    required this.onToggle,
    required this.listing,
    required this.scoreListing,
    required this.onDeviceOnly,
    required this.onChat,
  });

  final MatchSummary match;
  final bool pop;
  final bool open;
  final VoidCallback onToggle;
  final Listing? listing;
  final ListingMatch Function(Listing)? scoreListing;
  final bool onDeviceOnly;
  final VoidCallback onChat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = listing;
    ListingMatch? scored;
    if (home != null && scoreListing != null) {
      final value = scoreListing!(home);
      if (value.showBadge) {
        scored = value;
      }
    }
    final percent = _fitPercent(ref, match);
    final mate = _flatmateMatch(match);
    final photo = _photoFor(match, home);
    final title = (match.listingTitle ?? '').trim();
    final when = match.matchedAt == null
        ? ''
        : matchedOnLabel(match.matchedAt!, DateTime.now());
    final card = Container(
      decoration: Hz.card(radius: 18),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: Key('match-row-${match.matchId}'),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: photo.startsWith('http')
                          ? Image.network(
                              photo,
                              frameBuilder: homiziPhotoFade,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => HzRing(
                                photo: '',
                                name: match.otherDisplayName,
                              ),
                            )
                          : photo.startsWith('assets/')
                          ? Image.asset(photo, fit: BoxFit.cover)
                          : ColoredBox(
                              color: Hz.wash,
                              child: Center(
                                child: HzArt(
                                  mate ? 'glass_flatmates' : 'glass_2bhk',
                                  size: 46,
                                ),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                [
                                  homiziText(context, match.otherDisplayName),
                                  if (title.isNotEmpty)
                                    homiziText(context, title),
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Hz.ink,
                                ),
                              ),
                            ),
                            if (percent != null)
                              Text(
                                '$percent%',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Hz.ink,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                [
                                  homiziText(
                                    context,
                                    mate ? 'Flatmate' : 'Owner',
                                  ),
                                  if (when.isNotEmpty)
                                    homiziText(context, when),
                                ].join(' · '),
                                key: match.matchedAt == null
                                    ? null
                                    : Key('match-when-${match.matchId}'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Hz.muted,
                                ),
                              ),
                            ),
                            if (match.sample) ...[
                              const SizedBox(width: 6),
                              Container(
                                key: Key('match-sample-${match.matchId}'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE6F4EC),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  homiziText(context, 'Sample'),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF16794A),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (percent != null) ...[
                          const SizedBox(height: 7),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: percent.clamp(0, 100) / 100,
                              minHeight: 4,
                              backgroundColor: const Color(0xFFF1EDE9),
                              color: Hz.orange,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Semantics(
                    button: true,
                    label: homiziText(context, 'Chat'),
                    child: Material(
                      color: Colors.white,
                      shape: const CircleBorder(
                        side: BorderSide(color: Hz.line),
                      ),
                      child: InkWell(
                        key: Key('open-chat-${match.matchId}'),
                        customBorder: const CircleBorder(),
                        onTap: onChat,
                        child: const SizedBox(
                          width: 44,
                          height: 44,
                          child: Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 19,
                            color: Hz.accent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !open
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(height: 1, color: Color(0xFFF0EBE6)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            if (match.otherUserId.isNotEmpty ||
                                (match.listingId ?? '').isNotEmpty)
                              ChatFitBadge(
                                otherUserId: match.otherUserId,
                                listingId: match.listingId,
                              ),
                            if (scored != null) ...[
                              const SizedBox(width: 8),
                              _MatchScoreButton(
                                match: match,
                                listing: home,
                                scoreListing: scoreListing!,
                              ),
                            ],
                          ],
                        ),
                        if (match.trust.any) ...[
                          const SizedBox(height: 8),
                          TrustBadgeRow(badges: match.trust),
                        ],
                        const SizedBox(height: 10),
                        ContactGatePanel(
                          gate: match.contact,
                          matchId: match.matchId,
                        ),
                        const SizedBox(height: 10),
                        OwnContactShare(
                          match: match,
                          onDeviceOnly: onDeviceOnly,
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
    if (!pop) {
      return card;
    }
    return HandoffPop(child: card);
  }
}

Listing? _listingFor(
  MatchSummary match,
  List<Listing> listings, {
  required bool demo,
}) {
  final id = match.listingId;
  if (id != null) {
    for (final listing in listings) {
      if (listing.id == id) {
        return listing;
      }
    }
  }
  if (!demo) {
    return null;
  }
  for (final listing in DemoCatalog.listings) {
    if (listing.id == match.listingId ||
        listing.hostUserId == match.otherUserId &&
            listing.title == match.listingTitle) {
      return listing;
    }
  }
  return null;
}

class _MatchScoreButton extends StatelessWidget {
  const _MatchScoreButton({
    required this.match,
    required this.listing,
    required this.scoreListing,
  });

  final MatchSummary match;
  final Listing? listing;
  final ListingMatch Function(Listing) scoreListing;

  @override
  Widget build(BuildContext context) {
    final home = listing;
    if (home == null) {
      return const SizedBox.shrink();
    }
    final scored = scoreListing(home);
    if (!scored.showBadge) {
      return const SizedBox.shrink();
    }
    return TextButton(
      key: Key('match-score-${match.matchId}'),
      style: TextButton.styleFrom(
        backgroundColor: Hz.wash,
        foregroundColor: Hz.accent,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      onPressed: () => showMatchBreakdown(context, match: scored),
      child: Text(
        homiziText(context, scored.label),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}

List<MatchSummary> _sameCityMatches(
  List<MatchSummary> matches,
  SocialSnapshot? graph,
  String viewerCity,
) {
  if (graph == null || !graph.live) {
    return matches;
  }
  return [
    for (final match in matches)
      if (graph.showsUser(match.otherUserId, viewerCity)) match,
  ];
}
