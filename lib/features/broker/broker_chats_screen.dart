import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/discovery/demo_discovery_gateway.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Chats for the signed-in broker.
///
/// Real mutual matches come first. Demo mode falls back to the same seeded
/// match summaries the matches inbox uses when the server list is empty.
class BrokerChatsScreen extends ConsumerStatefulWidget {
  const BrokerChatsScreen({super.key});

  @override
  ConsumerState<BrokerChatsScreen> createState() => _BrokerChatsScreenState();
}

class _BrokerChatsScreenState extends ConsumerState<BrokerChatsScreen> {
  var _tab = 0;

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final discovery = ref.watch(discoveryProvider);
    final offlineDemo = !config.connectsToSupabase || config.demoSkipLogin;
    final threads = discovery.matches.isNotEmpty
        ? discovery.matches
        : offlineDemo
        ? demoSeedMatchSummaries()
        : const <MatchSummary>[];
    final shown = _tab == 0 ? threads : const <MatchSummary>[];
    return HandoffScaffold(
      scaffoldKey: const Key('broker-chats-screen'),
      bar: HandoffBar(title: 'Chats', onBack: () => handoffLeave(context)),
      body: threads.isEmpty
          ? EmptyState(
              key: const Key('broker-chats-empty'),
              title: 'No chats yet',
              message:
                  'No matches yet. A chat opens after you and a seeker both agree.',
              actionLabel: 'Mutual matches',
              onAction: () => context.go(RoutePaths.matches),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                HandoffTabs(
                  labels: [
                    threads.isEmpty ? 'Tenants' : 'Tenants · ${threads.length}',
                    'Owners',
                  ],
                  index: _tab,
                  onChanged: (index) => setState(() => _tab = index),
                ),
                const SizedBox(height: 12),
                if (shown.isEmpty)
                  Text(
                    homiziText(context, 'No owner chats yet.'),
                    style: handoffLabel,
                  )
                else
                  HandoffRowGroup(
                    children: [
                      for (var i = 0; i < shown.length; i++)
                        HandoffRow(
                          rowKey: Key('broker-chat-card-${shown[i].matchId}'),
                          title: shown[i].otherDisplayName,
                          subtitle: shown[i].listingTitle,
                          divider: i != shown.length - 1,
                          leading: const IconTile(
                            icon: Icons.chat_bubble_outline,
                            meaning: IconTileMeaning.chat,
                            label: 'Chat',
                          ),
                          onTap: () => unawaited(
                            openProfileChat(
                              context,
                              ref,
                              otherUserId: shown[i].otherUserId,
                              name: shown[i].otherDisplayName,
                              avatarUrl: shown[i].avatarUrl,
                              listingId: shown[i].listingId,
                              listingTitle: shown[i].listingTitle,
                            ),
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 12),
                const HandoffBanner(
                  text:
                      'Phone numbers appear only after both sides agree to share.',
                  tone: HandoffTone.roommate,
                  icon: Icons.lock_outline,
                ),
                const SizedBox(height: 12),
                HandoffSecondaryCta(
                  buttonKey: const Key('broker-chats-matches'),
                  label: 'Mutual matches',
                  onPressed: () => context.go(RoutePaths.matches),
                ),
              ],
            ),
    );
  }
}
