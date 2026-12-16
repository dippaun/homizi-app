import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Rows for the Matches page.
///
/// A row is a mutual like from the server `matches` table. Sample cards and
/// catalog roomies are not matches.
List<MatchSummary> mutualMatchRows({
  required DiscoveryState discovery,
  required bool demoMode,
  required Set<String> roomieLikedIds,
}) {
  final live = <MatchSummary>[];
  final seen = <String>{};
  for (final match in discovery.matches) {
    if (!isUuid(match.matchId) || match.sample) {
      continue;
    }
    if (seen.add(match.matchId)) {
      live.add(match);
    }
  }
  return live;
}

/// Subscribes to `matches` and `interests` when a project is connected.
/// A missing table or a signed-out client leaves the feed on its last load.
final matchRealtimeProvider = Provider<void>((ref) {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  if (!config.connectsToSupabase || forceDemo) {
    return;
  }
  final client = Supabase.instance.client;
  if (client.auth.currentUser == null) {
    return;
  }
  final channel = client.channel('homizi-mutual-matches');
  void refresh() {
    // Quiet and shared with other changes, so Saved and Matches never flip
    // to a loading screen because of your own like.
    ref.read(discoveryProvider.notifier).refreshQuietly();
  }

  channel
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'matches',
        callback: (_) => refresh(),
      )
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'interests',
        callback: (_) => refresh(),
      )
      .subscribe();
  ref.onDispose(() {
    unawaited(client.removeChannel(channel));
  });
});

/// "Matched today" or "Matched 2 Nov".
String matchedOnLabel(DateTime when, DateTime now) {
  final day = DateTime(when.year, when.month, when.day);
  final today = DateTime(now.year, now.month, now.day);
  if (day == today) {
    return 'Matched today';
  }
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
  final month = months[when.month - 1];
  if (when.year == now.year) {
    return 'Matched ${when.day} $month';
  }
  return 'Matched ${when.day} $month ${when.year}';
}
