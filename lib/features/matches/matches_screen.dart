import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/layout/homizi_frame.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/notifications_button.dart';
import 'package:homizi/core/widgets/settings_button.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/browse/browse_place.dart';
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
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/matches/mutual_matches.dart';
import 'package:homizi/features/matching/match_ai.dart';
import 'package:homizi/features/matching/match_ai_facts.dart';
import 'package:homizi/features/matching/match_ai_store.dart';
import 'package:homizi/features/matching/match_ai_widgets.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/features/trust/trust_badge_row.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart';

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
    final scoreListing = signedIn ? ref.watch(listingScorerProvider) : null;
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

    final ranked = _rankMatches(
      matches,
      discovery.listings,
      scoreListing,
      ref.watch(matchAiProfileProvider),
    );
    final fresh = [
      for (final match in matches)
        if (match.matchedAt != null &&
            _isToday(match.matchedAt!, DateTime.now()))
          match,
    ];
    return MinTouchScope(
      child: HandoffScaffold(
        bar: HandoffBar(
          title: homiziText(context, flatmate ? 'Chats' : 'Your matches'),
          titleSize: 20,
          leading: const HomiziBackButton(),
          trailing: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [NotificationsButton(), SettingsButton()],
          ),
        ),
        body: HomiziFrame(
          child: Column(
            children: [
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
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const Key('open-chat-inbox'),
                        onPressed: () => context.push(RoutePaths.chats),
                        icon: const Icon(Icons.forum_outlined),
                        label: Text(homiziText(context, 'Conversations')),
                      ),
                    ),
                    Expanded(
                      child: AsyncStateBody(
                        status: status,
                        loadingMessage: 'Checking mutual interest…',
                        emptyTitle: 'No mutual matches yet',
                        emptyMessage:
                            'A match is created only when both sides like each other. Like the Koramangala demo home to see a sample card. Passing later does not remove it. Contact appears only when the server says it is visible.',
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
                        child: RefreshIndicator(
                          onRefresh: () =>
                              ref.read(discoveryProvider.notifier).refresh(),
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                            children: [
                              if (fresh.isNotEmpty) ...[
                                Text(
                                  homiziText(
                                    context,
                                    'New matches: say hello first',
                                  ),
                                  style: handoffBody.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  height: 92,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: fresh.length,
                                    separatorBuilder: (context, index) =>
                                        const SizedBox(width: 14),
                                    itemBuilder: (context, index) {
                                      final match = fresh[index];
                                      return Column(
                                        children: [
                                          HostAvatar(
                                            name: match.otherDisplayName,
                                            photoRef: match.avatarUrl,
                                            radius: 32,
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            homiziText(
                                              context,
                                              match.otherDisplayName,
                                            ),
                                            style: handoffLabel.copyWith(
                                              fontWeight: FontWeight.w600,
                                              color: HomiziColors.ink,
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                              const MatchAiPromptStrip(),
                              Text(
                                homiziText(context, 'All matches'),
                                style: handoffLabel.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              for (var i = 0; i < ranked.length; i++) ...[
                                _MatchCard(
                                  match: ranked[i],
                                  pop: i == 0,
                                  listing: _listingFor(
                                    ranked[i],
                                    discovery.listings,
                                  ),
                                  scoreListing: scoreListing,
                                  onDeviceOnly: onDeviceOnly,
                                  onChat: () => unawaited(
                                    openProfileChat(
                                      context,
                                      ref,
                                      otherUserId: matches[i].otherUserId,
                                      name: matches[i].otherDisplayName,
                                      avatarUrl: matches[i].avatarUrl,
                                      listingId: matches[i].listingId,
                                      listingTitle: matches[i].listingTitle,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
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
        ),
      ),
    );
  }
}

bool _isToday(DateTime when, DateTime now) {
  return when.year == now.year &&
      when.month == now.month &&
      when.day == now.day;
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({
    required this.match,
    required this.pop,
    required this.listing,
    required this.scoreListing,
    required this.onDeviceOnly,
    required this.onChat,
  });

  final MatchSummary match;
  final bool pop;
  final Listing? listing;
  final ListingMatch Function(Listing)? scoreListing;
  final bool onDeviceOnly;
  final VoidCallback onChat;

  @override
  Widget build(BuildContext context) {
    final home = listing;
    ListingMatch? scored;
    if (home != null && scoreListing != null) {
      final value = scoreListing!(home);
      if (value.showBadge) {
        scored = value;
      }
    }
    final card = HandoffSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HostAvatar(
                name: match.otherDisplayName,
                photoRef: match.avatarUrl,
                radius: 26,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, match.otherDisplayName),
                      style: handoffBody.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if ((match.listingTitle ?? '').trim().isNotEmpty)
                      Text(
                        homiziText(context, match.listingTitle!),
                        style: handoffLabel,
                      ),
                    if (match.matchedAt != null)
                      Text(
                        homiziText(
                          context,
                          matchedOnLabel(match.matchedAt!, DateTime.now()),
                        ),
                        key: Key('match-when-${match.matchId}'),
                        style: handoffLabel.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              if (match.sample)
                HandoffPill(
                  pillKey: Key('match-sample-${match.matchId}'),
                  label: homiziText(context, 'Sample'),
                  tone: HandoffTone.success,
                )
              else if (scored != null)
                HandoffPill(
                  label: homiziText(context, '${scored.score}% Fit'),
                  tone: HandoffTone.caution,
                ),
            ],
          ),
          if (match.trust.any) ...[
            const SizedBox(height: 8),
            TrustBadgeRow(badges: match.trust),
          ],
          if (scored != null) ...[
            const SizedBox(height: 8),
            _MatchScoreButton(
              match: match,
              listing: home,
              scoreListing: scoreListing!,
            ),
          ],
          const SizedBox(height: 12),
          ContactGatePanel(gate: match.contact, matchId: match.matchId),
          const SizedBox(height: 12),
          OwnContactShare(match: match, onDeviceOnly: onDeviceOnly),
          const SizedBox(height: 8),
          HandoffSecondaryCta(
            buttonKey: Key('open-chat-${match.matchId}'),
            label: homiziText(context, 'Chat'),
            onPressed: onChat,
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

Listing? _listingFor(MatchSummary match, List<Listing> listings) {
  final id = match.listingId;
  if (id != null) {
    for (final listing in listings) {
      if (listing.id == id) {
        return listing;
      }
    }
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
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        key: Key('match-score-${match.matchId}'),
        style: TextButton.styleFrom(
          backgroundColor: HomiziColors.success,
          foregroundColor: HomiziColors.onSuccess,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
        onPressed: () => showMatchBreakdown(context, match: scored),
        child: Text(homiziText(context, scored.label)),
      ),
    );
  }
}

List<MatchSummary> _rankMatches(
  List<MatchSummary> matches,
  List<Listing> listings,
  ListingMatch Function(Listing)? scoreListing,
  MatchAiProfile? profile,
) {
  final indexOf = <MatchSummary, int>{
    for (var i = 0; i < matches.length; i++) matches[i]: i,
  };
  final copy = [...matches];
  copy.sort((a, b) {
    int scoreOf(MatchSummary match) {
      final listing = _listingFor(match, listings);
      if (listing == null || scoreListing == null) {
        return 0;
      }
      final scored = scoreListing(listing);
      return scored.showBadge ? scored.score : 0;
    }

    int tieOf(MatchSummary match) {
      final listing = _listingFor(match, listings);
      if (listing == null) {
        return 0;
      }
      return listingTie(profile, listing);
    }

    return compareScoreThenAi(
      scoreA: scoreOf(a),
      scoreB: scoreOf(b),
      tieA: tieOf(a),
      tieB: tieOf(b),
      fallback: () => (indexOf[a] ?? 0).compareTo(indexOf[b] ?? 0),
    );
  });
  return copy;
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
